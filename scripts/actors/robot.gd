class_name Robot
extends CharacterBody2D

enum State { IDLE, MOVING_TO_TABLE, WORKING, RETURNING_TABLET, RETURNING_HOME }

const BASE_SPEED := 70.0
const SPEED_PER_LEVEL := 4.0
const CLEAN_DURATION := 2.0
const PICKUP_DURATION := 0.5
const ARRIVAL_DIST := 14.0
const TABLET_FRAMES := preload("res://resources/robot_tablet_frames.tres")

@onready var anim: AnimatedSprite2D = $Anim
@onready var nav_agent: NavigationAgent2D = $NavAgent

var _base_frames: SpriteFrames = null

var task_board: Node = null
var home_position: Vector2 = Vector2(960, 290)
var state: State = State.IDLE
var target_table: Table = null
var current_task_type: int = -1
var _rak_tujuan: TabletRack = null
var _work_timer: float = 0.0
var _dir_name: String = "front"
var _stuck_timer: float = 0.0
var speed: float = BASE_SPEED


func _ready() -> void:
	_hitung_kecepatan()
	if not Events.upgrade_dibeli.is_connected(_on_upgrade_dibeli):
		Events.upgrade_dibeli.connect(_on_upgrade_dibeli)
	_base_frames = anim.sprite_frames
	if not Events.tablet_siap_diambil.is_connected(_on_tugas_baru):
		Events.tablet_siap_diambil.connect(_on_tugas_baru)
	if not Events.meja_siap_bayar.is_connected(_on_tugas_baru):
		Events.meja_siap_bayar.connect(_on_tugas_baru)
	if not Events.meja_kotor.is_connected(_on_tugas_baru):
		Events.meja_kotor.connect(_on_tugas_baru)
	_play_anim("idle")
	call_deferred("_cek_tugas_berikutnya")


func setup(board: Node, home_pos: Vector2) -> void:
	task_board = board
	home_position = home_pos
	global_position = home_pos


## Kembali ke titik home (dipanggil tiap awal hari). Lepas tugas yang diklaim
## lalu cari tugas baru bila ada.
func kembali_ke_home() -> void:
	if task_board and task_board.has_method("release_task"):
		task_board.release_task(self)
	target_table = null
	current_task_type = -1
	_stuck_timer = 0.0
	velocity = Vector2.ZERO
	global_position = home_position
	state = State.IDLE
	_pakai_skin_tablet(false)
	_play_anim("idle")
	_cek_tugas_berikutnya()


func _hitung_kecepatan() -> void:
	speed = BASE_SPEED + SPEED_PER_LEVEL * float(GameManager.get_level_upgrade(&"robot_speed"))


func _on_upgrade_dibeli(_upgrade: Upgrade) -> void:
	_hitung_kecepatan()


func _pakai_skin_tablet(aktif: bool) -> void:
	if anim == null:
		return
	var frames: SpriteFrames = (TABLET_FRAMES if aktif else _base_frames) as SpriteFrames
	if frames == null or anim.sprite_frames == frames:
		return
	anim.sprite_frames = frames
	_play_anim("walk_" + _dir_name)


func _on_tugas_baru(_table: Node) -> void:
	if state == State.IDLE or state == State.RETURNING_HOME:
		_cek_tugas_berikutnya()


func _cek_tugas_berikutnya() -> void:
	if state == State.WORKING or state == State.MOVING_TO_TABLE or state == State.RETURNING_TABLET:
		return
	if task_board == null or not task_board.has_method("claim_next_task"):
		return
	var next_task: Dictionary = task_board.claim_next_task(self)
	if not next_task.is_empty():
		target_table = next_task["table"]
		current_task_type = int(next_task["type"])
		state = State.MOVING_TO_TABLE
		_stuck_timer = 0.0
		if nav_agent:
			nav_agent.target_position = target_table.get_stand_position()
	elif global_position.distance_to(home_position) > 18.0:
		state = State.RETURNING_HOME
		_stuck_timer = 0.0
		if nav_agent:
			nav_agent.target_position = home_position
	else:
		state = State.IDLE
		_play_anim("idle")


func _is_current_task_valid() -> bool:
	if target_table == null or not is_instance_valid(target_table):
		return false
	match current_task_type:
		TaskBoard.TaskType.AMBIL_TABLET:
			return target_table.tablet_terpasang and target_table.tablet_siap_diambil
		TaskBoard.TaskType.AMBIL_UANG:
			return target_table.state == Table.State.SIAP_BAYAR
		TaskBoard.TaskType.BERSIHKAN_MEJA:
			return target_table.state == Table.State.KOTOR
	return false


func _batal_tugas() -> void:
	if task_board and task_board.has_method("release_task"):
		task_board.release_task(self)
	target_table = null
	current_task_type = -1
	state = State.IDLE


func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			_play_anim("idle")
		State.MOVING_TO_TABLE:
			if not _is_current_task_valid():
				_batal_tugas()
				_cek_tugas_berikutnya()
				return
			var dest := target_table.get_stand_position()
			if _move_toward(dest, delta):
				state = State.WORKING
				_work_timer = CLEAN_DURATION if current_task_type == TaskBoard.TaskType.BERSIHKAN_MEJA else PICKUP_DURATION
				velocity = Vector2.ZERO
				_play_anim("clean")
		State.WORKING:
			if not _is_current_task_valid():
				_batal_tugas()
				_cek_tugas_berikutnya()
				return
			velocity = Vector2.ZERO
			_play_anim("clean")
			_work_timer -= delta
			if _work_timer <= 0.0:
				_selesaikan_tugas_di_meja()
		State.RETURNING_TABLET:
			var rack: TabletRack = _rak_tujuan
			if rack == null or not is_instance_valid(rack):
				rack = TabletRack.cari_dengan_ruang(get_tree())
			if rack == null or not is_instance_valid(rack):
				_rak_tujuan = null
				_pakai_skin_tablet(false)
				state = State.IDLE
				_cek_tugas_berikutnya()
				return
			if _move_toward(rack.get_stand_position(), delta):
				rack.kembalikan_tablet()
				_rak_tujuan = null
				AudioManager.play_sfx("dish_dropoff")
				_pakai_skin_tablet(false)
				state = State.IDLE
				_cek_tugas_berikutnya()
		State.RETURNING_HOME:
			if _move_toward(home_position, delta):
				state = State.IDLE
				velocity = Vector2.ZERO
				_play_anim("idle")


func _selesaikan_tugas_di_meja() -> void:
	var tbl := target_table
	var ttype := current_task_type
	if task_board and task_board.has_method("release_task"):
		task_board.release_task(self)
	target_table = null
	current_task_type = -1

	if tbl != null and is_instance_valid(tbl):
		match ttype:
			TaskBoard.TaskType.AMBIL_TABLET:
				var asal := tbl.tablet_asal_rak
				if tbl.ambil_tablet_oleh_robot():
					var rack := TabletRack.pilih_untuk_kembali(asal, get_tree())
					_rak_tujuan = rack
					if rack:
						_pakai_skin_tablet(true)
						state = State.RETURNING_TABLET
						_stuck_timer = 0.0
						if nav_agent:
							nav_agent.target_position = rack.get_stand_position()
						return
			TaskBoard.TaskType.AMBIL_UANG:
				tbl.ambil_bayaran_oleh_robot()
			TaskBoard.TaskType.BERSIHKAN_MEJA:
				tbl.bersihkan_oleh_robot()

	state = State.IDLE
	_cek_tugas_berikutnya()


func _move_toward(dest: Vector2, delta: float) -> bool:
	if global_position.distance_to(dest) <= ARRIVAL_DIST:
		velocity = Vector2.ZERO
		return true

	var next_pos := dest
	if nav_agent and NavigationServer2D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0:
		if not nav_agent.is_navigation_finished():
			next_pos = nav_agent.get_next_path_position()

	var dir := next_pos - global_position
	if dir.length() < 2.0:
		dir = dest - global_position

	var step_speed := minf(speed, maxf(dir.length(), 1.0) / maxf(delta, 0.001))
	velocity = dir.normalized() * step_speed

	var prev := global_position
	move_and_slide()

	var expected := velocity.length() * delta
	if expected > 0.0 and global_position.distance_to(prev) < expected * 0.2:
		_stuck_timer += delta
		if _stuck_timer >= 0.4 and global_position.distance_to(dest) <= 44.0:
			velocity = Vector2.ZERO
			return true
	else:
		_stuck_timer = 0.0

	if absf(velocity.x) > absf(velocity.y):
		_dir_name = "left" if velocity.x < 0.0 else "right"
	else:
		_dir_name = "back" if velocity.y < 0.0 else "front"
	_play_anim("walk_" + _dir_name)
	return false


func _play_anim(anim_name: String) -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if anim.sprite_frames.has_animation(anim_name):
		if anim.animation != anim_name or not anim.is_playing():
			anim.play(anim_name)
	elif anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
