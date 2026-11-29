extends CharacterBody2D

const SPEED = 130.0
const SPRINT_SPEED = 220.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var held_tablet: Sprite2D = get_node_or_null("HeldTablet")

var target_position: Vector2
var is_moving := false
var dir_name := "front"

# Variabel interaksi kafe
var membawa: Variant = null # null, "tablet", atau "nasi_goreng_neon" (cloche)
var aksi_setelah_sampai: Callable = Callable()

func _ready() -> void:
	target_position = global_position
	add_to_group("player")
	if held_tablet:
		held_tablet.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos_klik: Vector2 = get_canvas_transform().affine_inverse() * event.position

		var objek := _cek_klik_objek(pos_klik)
		if objek and objek.has_method("diklik"):
			objek.diklik(self)
			get_viewport().set_input_as_handled()
		else:
			pergi_ke(pos_klik)

func _cek_klik_objek(pos_global: Vector2) -> Node:
	var space := get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos_global
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = 1 << 3 # Layer 4 (bit index 3)
	
	var hasil := space.intersect_point(query)
	if hasil.size() > 0:
		var area: Area2D = hasil[0].collider
		return area.get_parent() # Mengembalikan root node (Table, Counter, atau TabletRack)
	return null

# --- DIPANGGIL OLEH TABLE / COUNTER / TABLETRACK ---
func pergi_ke(tujuan: Vector2, aksi: Callable = Callable()) -> void:
	target_position = tujuan
	aksi_setelah_sampai = aksi
	is_moving = true

func ambil_benda(nama_benda: String) -> void:
	membawa = nama_benda
	if held_tablet:
		held_tablet.visible = (nama_benda == "tablet")

func taruh_benda() -> void:
	membawa = null
	if held_tablet:
		held_tablet.visible = false

func _physics_process(delta: float) -> void:
	if not is_moving:
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animasi(false)
		return

	var current_speed := SPRINT_SPEED if Input.is_action_pressed("Sprint") else SPEED
	var to_target := target_position - global_position
	var distance := to_target.length()

	if distance < 4.0:
		is_moving = false
		velocity = Vector2.ZERO
		_jalankan_aksi_sampai()
	else:
		var step_speed := minf(current_speed, distance / delta)
		velocity = to_target.normalized() * step_speed

	var pos_sebelum := global_position
	move_and_slide()

	# Berhenti hanya jika benar-benar tertahan rintangan (aman di FPS tinggi)
	var jarak_seharusnya := velocity.length() * delta
	if is_moving and jarak_seharusnya > 0.0 and global_position.distance_to(pos_sebelum) < jarak_seharusnya * 0.2:
		is_moving = false
		velocity = Vector2.ZERO
		aksi_setelah_sampai = Callable() # Batalkan aksi jika nyangkut di rintangan

	if is_moving and velocity != Vector2.ZERO:
		if abs(velocity.x) > abs(velocity.y):
			dir_name = "left" if velocity.x < 0 else "right"
		else:
			dir_name = "back" if velocity.y < 0 else "front"
		_update_animasi(true)
	else:
		_update_animasi(false)

func _jalankan_aksi_sampai() -> void:
	if aksi_setelah_sampai.is_valid():
		var cb := aksi_setelah_sampai
		aksi_setelah_sampai = Callable()
		cb.call()

func _update_animasi(sedang_jalan: bool) -> void:
	var bawa_makanan: bool = (membawa != null and str(membawa) != "tablet")
	var prefix := "carry_" if bawa_makanan else ""
	
	if sedang_jalan:
		var nama_anim := prefix + "walk_" + dir_name
		if anim.sprite_frames.has_animation(nama_anim):
			anim.play(nama_anim)
		else:
			anim.play("walk_" + dir_name) # Fallback kalau animasi carry belum dibuat
	else:
		var nama_idle := prefix + "idle"
		if anim.sprite_frames.has_animation(nama_idle):
			anim.play(nama_idle)
		else:
			anim.play("idle")
