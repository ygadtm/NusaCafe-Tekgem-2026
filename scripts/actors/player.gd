class_name Player
extends CharacterBody2D

signal benda_berubah(membawa: Variant)

const WALK_BASE := 140.0
const SPRINT_BASE := 220.0
const SPEED_PER_LEVEL := 5.0
const ARRIVAL_DIST := 14.0
const STUCK_TRIGGER_DIST := 44.0
const STUCK_TIMEOUT := 0.35

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var nav_agent: NavigationAgent2D = $NavAgent
@onready var held_item: Sprite2D = $HeldItem

var target_position: Vector2
var is_moving: bool = false
var dir_name: String = "front"

var membawa: Variant = null # null, "tablet", atau Order
var tablet_asal: TabletRack = null # rak asal tablet yang sedang dibawa (bila membawa "tablet")
var aksi_setelah_sampai: Callable = Callable()
var _stuck_timer: float = 0.0
var walk_speed: float = WALK_BASE
var sprint_speed: float = SPRINT_BASE


func _ready() -> void:
	target_position = global_position
	add_to_group("player")
	_hitung_kecepatan()
	if not Events.upgrade_dibeli.is_connected(_on_upgrade_dibeli):
		Events.upgrade_dibeli.connect(_on_upgrade_dibeli)
	if held_item:
		held_item.visible = false
	_update_animasi(false)


func _hitung_kecepatan() -> void:
	var bonus := SPEED_PER_LEVEL * float(GameManager.get_level_upgrade(&"player_speed"))
	walk_speed = WALK_BASE + bonus
	sprint_speed = SPRINT_BASE + bonus


func _on_upgrade_dibeli(_upgrade: Upgrade) -> void:
	_hitung_kecepatan()


func pergi_ke(tujuan: Vector2, aksi: Callable = Callable()) -> void:
	target_position = tujuan
	aksi_setelah_sampai = aksi
	_stuck_timer = 0.0
	is_moving = true
	if nav_agent:
		nav_agent.target_position = tujuan


func ambil_benda(benda: Variant) -> void:
	membawa = benda
	if held_item:
		held_item.visible = false
	_update_animasi(is_moving)
	benda_berubah.emit(membawa)


func taruh_benda() -> void:
	membawa = null
	tablet_asal = null
	if held_item:
		held_item.visible = false
	_update_animasi(is_moving)
	benda_berubah.emit(membawa)


func kembali_ke(pos: Vector2) -> void:
	global_position = pos
	target_position = pos
	velocity = Vector2.ZERO
	is_moving = false
	aksi_setelah_sampai = Callable()
	_stuck_timer = 0.0
	if nav_agent:
		nav_agent.target_position = pos
	_update_animasi(false)


func _physics_process(delta: float) -> void:
	if not is_moving:
		velocity = Vector2.ZERO
		_update_animasi(false)
		return

	var dist_to_final := global_position.distance_to(target_position)
	if dist_to_final <= ARRIVAL_DIST:
		_selesai_gerak(true)
		return

	var next_pos := target_position
	if nav_agent and NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0:
		if not nav_agent.is_navigation_finished():
			next_pos = nav_agent.get_next_path_position()
		else:
			next_pos = target_position

	var dir := next_pos - global_position
	if dir.length() < 2.0:
		dir = target_position - global_position

	var current_speed := sprint_speed if Input.is_action_pressed("Sprint") else walk_speed
	var step_speed := minf(current_speed, maxf(dir.length(), 1.0) / maxf(delta, 0.001))
	velocity = dir.normalized() * step_speed

	var pos_sebelum := global_position
	move_and_slide()

	var jarak_seharusnya := velocity.length() * delta
	var gerak_aktual := global_position.distance_to(pos_sebelum)
	if jarak_seharusnya > 0.0 and gerak_aktual < jarak_seharusnya * 0.2:
		_stuck_timer += delta
		if _stuck_timer >= STUCK_TIMEOUT:
			if global_position.distance_to(target_position) <= STUCK_TRIGGER_DIST:
				_selesai_gerak(true)
			else:
				_selesai_gerak(false)
			return
	else:
		_stuck_timer = 0.0

	if velocity.length() > 1.0:
		if absf(velocity.x) > absf(velocity.y):
			dir_name = "left" if velocity.x < 0.0 else "right"
		else:
			dir_name = "back" if velocity.y < 0.0 else "front"
		_update_animasi(true)
	else:
		_update_animasi(false)


func _selesai_gerak(jalankan_aksi: bool) -> void:
	is_moving = false
	velocity = Vector2.ZERO
	_stuck_timer = 0.0
	_update_animasi(false)
	if jalankan_aksi:
		_jalankan_aksi_sampai()
	else:
		aksi_setelah_sampai = Callable()


func _jalankan_aksi_sampai() -> void:
	if aksi_setelah_sampai.is_valid():
		var cb := aksi_setelah_sampai
		aksi_setelah_sampai = Callable()
		cb.call()


func _get_anim_prefix() -> String:
	if membawa == null:
		return ""
	if membawa is String and membawa == "tablet":
		return "tablet_"
	return "carry_"


func _update_animasi(sedang_jalan: bool) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	var prefix := _get_anim_prefix()
	if sedang_jalan:
		var nama_anim := prefix + "walk_" + dir_name
		if anim.sprite_frames.has_animation(nama_anim):
			anim.play(nama_anim)
		else:
			anim.play("walk_" + dir_name)
	else:
		var nama_idle := prefix + "idle"
		if anim.sprite_frames.has_animation(nama_idle):
			anim.play(nama_idle)
		else:
			anim.play("idle")
