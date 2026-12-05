class_name Customer
extends Node2D

signal keluar_selesai(customer: Customer)

enum State { SPAWNING, QUEUING, WALKING_TO_SEAT, SEATED, LEAVING }

const WALK_SPEED := 85.0

@onready var anim: AnimatedSprite2D = $Anim
@onready var nav_agent: NavigationAgent2D = $NavAgent
@onready var status_icon: Sprite2D = $StatusIcon
@onready var order_label: Label = $OrderLabel
@onready var give_up_icon: Sprite2D = $GiveUpIcon
@onready var timer_bar: ProgressBar = $TimerBar

var customer_type: CustomerType
var kesabaran: float = 35.0
var sisa_kesabaran: float = 35.0
var state: State = State.SPAWNING

var assigned_table: Node = null
var seat_index: int = 0
var _stand_pos: Vector2
var _seat_pos: Vector2
var _door_pos: Vector2
var _exit_pos: Vector2

var _waypoints: Array[Vector2] = []
var _use_nav: bool = false
var _leaving_seat_hop: bool = false
var _arrival_callback: Callable = Callable()
var _dir_name: String = "front"
var _sit_anim: String = "sit"


func _ready() -> void:
	z_index = 3
	_reset_ui()
	if customer_type and customer_type.skin and anim:
		anim.sprite_frames = customer_type.skin
		anim.play("idle")


func setup(tipe: CustomerType, door_pos: Vector2, exit_pos: Vector2) -> void:
	customer_type = tipe
	kesabaran = tipe.kesabaran
	sisa_kesabaran = kesabaran
	_door_pos = door_pos
	_exit_pos = exit_pos
	if anim and tipe.skin:
		anim.sprite_frames = tipe.skin
		anim.play("idle")


func _reset_ui() -> void:
	if status_icon:
		status_icon.visible = false
	if order_label:
		order_label.visible = false
	if give_up_icon:
		give_up_icon.visible = false
	if timer_bar:
		timer_bar.visible = false


func jalan_ke_antre(queue_pos: Vector2) -> void:
	state = State.SPAWNING
	_reset_ui()
	_waypoints = [_door_pos, queue_pos]
	_use_nav = true
	_mulai_nav_ke(_waypoints[0])
	_arrival_callback = func():
		state = State.QUEUING
		sisa_kesabaran = kesabaran
		if timer_bar:
			timer_bar.max_value = kesabaran
			timer_bar.value = sisa_kesabaran
			timer_bar.visible = true
		_play_anim("idle")


func jalan_ke_kursi(stand_pos: Vector2, seat_pos: Vector2, table: Node, seat_idx: int) -> void:
	assigned_table = table
	seat_index = seat_idx
	_stand_pos = stand_pos
	_seat_pos = seat_pos
	state = State.WALKING_TO_SEAT
	if timer_bar:
		timer_bar.visible = false

	_waypoints.clear()
	if global_position.distance_to(_door_pos) < 80.0 and global_position.y < _door_pos.y:
		_waypoints.append(_door_pos)
	_waypoints.append(stand_pos)
	_waypoints.append(seat_pos)
	_sit_anim = "sit_right" if seat_pos.x < _table_center_x(table, stand_pos) else "sit_left"
	_use_nav = true
	_leaving_seat_hop = false
	_mulai_nav_ke(_waypoints[0])
	_arrival_callback = func():
		state = State.SEATED
		global_position = _seat_pos
		z_index = 1
		_play_anim(_sit_anim)
		if assigned_table and assigned_table.has_method("konfirmasi_duduk"):
			assigned_table.konfirmasi_duduk(self, seat_index)


func tampilkan_pesanan(nama_menu: String) -> void:
	if order_label:
		order_label.text = nama_menu
		order_label.visible = true


func sembunyikan_pesanan() -> void:
	if order_label:
		order_label.visible = false


func tampilkan_siap_bayar(aktif: bool) -> void:
	if status_icon:
		status_icon.visible = aktif


func menyerah() -> void:
	if state == State.LEAVING:
		return
	sembunyikan_pesanan()
	tampilkan_siap_bayar(false)
	if timer_bar:
		timer_bar.visible = false
	if give_up_icon:
		give_up_icon.visible = true
	Events.pelanggan_menyerah.emit(self)
	_mulai_keluar(false)


func keluar_kafe(puas: bool = true) -> void:
	if state == State.LEAVING:
		return
	sembunyikan_pesanan()
	tampilkan_siap_bayar(false)
	if timer_bar:
		timer_bar.visible = false
	if give_up_icon:
		give_up_icon.visible = not puas
	Events.pelanggan_pergi.emit(self, puas)
	_mulai_keluar(puas)


func _table_center_x(table: Node, fallback_pos: Vector2) -> float:
	if table and table.has_method("get_stand_position"):
		return (table.get_stand_position() as Vector2).x
	return fallback_pos.x


func _mulai_keluar(_puas: bool) -> void:
	var was_seated := (state == State.SEATED or state == State.WALKING_TO_SEAT)
	state = State.LEAVING
	z_index = 3
	_waypoints.clear()
	_leaving_seat_hop = false
	if was_seated and _stand_pos != Vector2.ZERO:
		_waypoints.append(_stand_pos)
		_leaving_seat_hop = true
	_waypoints.append(_door_pos)
	_waypoints.append(_exit_pos)
	_use_nav = true
	_mulai_nav_ke(_waypoints[0])
	_arrival_callback = func():
		keluar_selesai.emit(self)
		queue_free()


func _mulai_nav_ke(pos: Vector2) -> void:
	if nav_agent:
		nav_agent.target_position = pos


func _process(delta: float) -> void:
	if state == State.QUEUING:
		sisa_kesabaran -= delta
		if timer_bar:
			timer_bar.value = maxf(sisa_kesabaran, 0.0)
		if sisa_kesabaran <= 0.0:
			assigned_table = null
			menyerah()
		return

	if _waypoints.is_empty():
		return

	var current_target := _waypoints[0]
	var next_pos := current_target
	var dist_to_target := global_position.distance_to(current_target)

	# Langkah pendek masuk/keluar kursi, keluar pintu, atau jarak sangat dekat tidak memakai NavAgent agar tidak muter
	var is_seat_final := (state == State.WALKING_TO_SEAT and _waypoints.size() == 1)
	var is_exit_final := (state == State.LEAVING and _waypoints.size() == 1)
	if _use_nav and not is_seat_final and not is_exit_final and not _leaving_seat_hop and dist_to_target > 12.0 and nav_agent:
		if NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0:
			if not nav_agent.is_navigation_finished():
				next_pos = nav_agent.get_next_path_position()

	var to_next := next_pos - global_position
	if to_next.length() < 2.0:
		to_next = current_target - global_position

	if dist_to_target <= 8.0:
		global_position = current_target
		_waypoints.remove_at(0)
		_leaving_seat_hop = false
		if _waypoints.is_empty():
			var cb := _arrival_callback
			_arrival_callback = Callable()
			if cb.is_valid():
				cb.call()
		else:
			_mulai_nav_ke(_waypoints[0])
		return

	var step := minf(WALK_SPEED * delta, dist_to_target)
	var dir := to_next.normalized()
	global_position += dir * step

	if absf(dir.x) > absf(dir.y):
		_dir_name = "left" if dir.x < 0.0 else "right"
	else:
		_dir_name = "back" if dir.y < 0.0 else "front"
	_play_anim("walk_" + _dir_name)


func _play_anim(anim_name: String) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if anim.sprite_frames.has_animation(anim_name):
		if anim.animation != anim_name or not anim.is_playing():
			anim.play(anim_name)
	elif anim.sprite_frames.has_animation("sit"):
		anim.play("sit")
	elif anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
