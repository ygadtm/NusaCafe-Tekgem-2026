class_name Robot
extends CharacterBody2D

enum State { IDLE, MOVING_TO_TABLE, CLEANING, RETURNING_HOME }

const SPEED := 70.0
const CLEAN_DURATION := 2.0
const ARRIVAL_DIST := 14.0

@onready var anim: AnimatedSprite2D = $Anim
@onready var nav_agent: NavigationAgent2D = $NavAgent
@onready var held_item: Sprite2D = $HeldItem

var task_board: Node = null
var home_position: Vector2 = Vector2(960, 290)
var state: State = State.IDLE
var target_table: Table = null
var _clean_timer: float = 0.0
var _dir_name: String = "front"
var _stuck_timer: float = 0.0


func _ready() -> void:
	if held_item:
		held_item.visible = false
	if not Events.meja_kotor.is_connected(_on_meja_kotor):
		Events.meja_kotor.connect(_on_meja_kotor)
	_play_anim("idle")
	call_deferred("_cek_tugas_berikutnya")


func setup(board: Node, home_pos: Vector2) -> void:
	task_board = board
	home_position = home_pos
	global_position = home_pos


func _on_meja_kotor(_table: Node) -> void:
	if state == State.IDLE or state == State.RETURNING_HOME:
		_cek_tugas_berikutnya()


func _cek_tugas_berikutnya() -> void:
	if state == State.CLEANING or state == State.MOVING_TO_TABLE:
		return
	if task_board == null or not task_board.has_method("claim_next_task"):
		return
	var next_table: Table = task_board.claim_next_task(self)
	if next_table:
		target_table = next_table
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


func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			velocity = Vector2.ZERO
			_play_anim("idle")
		State.MOVING_TO_TABLE:
			if target_table == null or not is_instance_valid(target_table) or target_table.state != Table.State.KOTOR:
				target_table = null
				state = State.IDLE
				_cek_tugas_berikutnya()
				return
			var dest := target_table.get_stand_position()
			if _move_toward(dest, delta):
				state = State.CLEANING
				_clean_timer = CLEAN_DURATION
				velocity = Vector2.ZERO
				_play_anim("clean")
		State.CLEANING:
			velocity = Vector2.ZERO
			_play_anim("clean")
			_clean_timer -= delta
			if _clean_timer <= 0.0:
				if target_table and is_instance_valid(target_table):
					target_table.bersihkan_oleh_robot()
				target_table = null
				state = State.IDLE
				_cek_tugas_berikutnya()
		State.RETURNING_HOME:
			if _move_toward(home_position, delta):
				state = State.IDLE
				velocity = Vector2.ZERO
				_play_anim("idle")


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

	var step_speed := minf(SPEED, maxf(dir.length(), 1.0) / maxf(delta, 0.001))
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
