class_name TaskBoard
extends Node

enum TaskType { AMBIL_TABLET, AMBIL_UANG, BERSIHKAN_MEJA }

var daftar_ambil_tablet: Array[Table] = []
var daftar_siap_bayar: Array[Table] = []
var daftar_meja_kotor: Array[Table] = []
var _klaim_robot: Dictionary = {}


func _ready() -> void:
	add_to_group("task_board")
	if not Events.tablet_siap_diambil.is_connected(_on_tablet_siap_diambil):
		Events.tablet_siap_diambil.connect(_on_tablet_siap_diambil)
	if not Events.tablet_diambil.is_connected(_on_tablet_diambil):
		Events.tablet_diambil.connect(_on_tablet_diambil)
	if not Events.meja_siap_bayar.is_connected(_on_meja_siap_bayar):
		Events.meja_siap_bayar.connect(_on_meja_siap_bayar)
	if not Events.meja_kotor.is_connected(_on_meja_kotor):
		Events.meja_kotor.connect(_on_meja_kotor)
	if not Events.meja_bersih.is_connected(_on_meja_bersih):
		Events.meja_bersih.connect(_on_meja_bersih)


func _on_tablet_siap_diambil(table: Node) -> void:
	if table is Table and not daftar_ambil_tablet.has(table):
		daftar_ambil_tablet.append(table)


func _on_tablet_diambil(table: Node) -> void:
	if table is Table:
		daftar_ambil_tablet.erase(table)


func _on_meja_siap_bayar(table: Node) -> void:
	if table is Table and not daftar_siap_bayar.has(table):
		daftar_siap_bayar.append(table)


func _on_meja_kotor(table: Node) -> void:
	if table is Table:
		daftar_siap_bayar.erase(table)
		if not daftar_meja_kotor.has(table):
			daftar_meja_kotor.append(table)


func _on_meja_bersih(table: Node) -> void:
	if table is Table:
		daftar_ambil_tablet.erase(table)
		daftar_siap_bayar.erase(table)
		daftar_meja_kotor.erase(table)


func release_task(robot: Node2D) -> void:
	var rid := robot.get_instance_id()
	if not _klaim_robot.has(rid):
		return
	var entry: Dictionary = _klaim_robot[rid]
	_klaim_robot.erase(rid)
	var tbl := entry.get("table", null) as Table
	if tbl == null or not is_instance_valid(tbl):
		return
	for other in _klaim_robot.values():
		if other.get("table", null) == tbl:
			return
	tbl.diklaim_robot = false


func _cari_meja_terdekat(daftar: Array[Table], origin: Vector2, validator: Callable) -> Table:
	var best_table: Table = null
	var min_dist := INF
	for t in daftar:
		if not is_instance_valid(t) or t.diklaim_robot:
			continue
		if not validator.call(t):
			continue
		var d := origin.distance_to(t.get_stand_position())
		if d < min_dist:
			min_dist = d
			best_table = t
	return best_table


func claim_next_task(robot: Node2D) -> Dictionary:
	release_task(robot)
	var origin := robot.global_position
	var kandidats: Array[Dictionary] = [
		{
			"type": TaskType.AMBIL_TABLET,
			"list": daftar_ambil_tablet,
			"check": func(t: Table) -> bool: return t.tablet_terpasang and t.tablet_siap_diambil,
		},
		{
			"type": TaskType.AMBIL_UANG,
			"list": daftar_siap_bayar,
			"check": func(t: Table) -> bool: return t.state == Table.State.SIAP_BAYAR,
		},
		{
			"type": TaskType.BERSIHKAN_MEJA,
			"list": daftar_meja_kotor,
			"check": func(t: Table) -> bool: return t.state == Table.State.KOTOR,
		},
	]
	for item in kandidats:
		var tbl := _cari_meja_terdekat(item["list"], origin, item["check"])
		if tbl != null:
			var ttype := int(item["type"])
			tbl.diklaim_robot = true
			_klaim_robot[robot.get_instance_id()] = {"table": tbl, "type": ttype}
			return {"table": tbl, "type": ttype}
	return {}
