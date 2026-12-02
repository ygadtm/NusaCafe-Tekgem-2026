class_name TaskBoard
extends Node

var daftar_meja_kotor: Array[Table] = []


func _ready() -> void:
	add_to_group("task_board")
	if not Events.meja_kotor.is_connected(_on_meja_kotor):
		Events.meja_kotor.connect(_on_meja_kotor)
	if not Events.meja_bersih.is_connected(_on_meja_bersih):
		Events.meja_bersih.connect(_on_meja_bersih)


func _on_meja_kotor(table: Node) -> void:
	if table is Table and not daftar_meja_kotor.has(table):
		daftar_meja_kotor.append(table)


func _on_meja_bersih(table: Node) -> void:
	if table is Table:
		daftar_meja_kotor.erase(table)


func claim_next_task(robot: Node2D) -> Table:
	var best_table: Table = null
	var min_dist := INF
	for t in daftar_meja_kotor:
		if not is_instance_valid(t):
			continue
		if t.state != Table.State.KOTOR or t.diklaim_robot:
			continue
		var d := robot.global_position.distance_to(t.get_stand_position())
		if d < min_dist:
			min_dist = d
			best_table = t
	if best_table != null:
		best_table.diklaim_robot = true
	return best_table
