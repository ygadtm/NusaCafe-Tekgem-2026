extends Node2D

const ROBOT_SCENE := preload("res://scenes/actors/Robot.tscn")
const TABLE2_SCENE := preload("res://scenes/object/table2seat.tscn")
const TABLE4_SCENE := preload("res://scenes/object/table4seat.tscn")
const TABLET_RACK_SCENE := preload("res://scenes/wordl/TabletRack.tscn")
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

# Satu meja tambahan per tipe, di kolom kiri, sebaris dengan baris meja default.
# (2) 4 2 2 4  -> meja 2 kursi upgrade di (34,313), sebaris baris atas default.
# (4) 4 2 2 4  -> meja 4 kursi upgrade di (34,445), sebaris baris bawah default.
const SLOT_MEJA2: Array[Vector2] = [Vector2(34, 313)]
const SLOT_MEJA4: Array[Vector2] = [Vector2(34, 445)]
# Rak tablet tambahan, tepat di sebelah kanan rak tablet default pada konter (ada jarak tipis).
const SLOT_RAK_TABLET: Vector2 = Vector2(530, 203)

@onready var nav_region: NavigationRegion2D = $Wordl/NavigationRegion2D
@onready var objects_container: Node2D = $Object
@onready var robot_home_point: Marker2D = $Markers/RobotHomePoint
@onready var player: Player = $Object/MC

@onready var click_manager: ClickManager = $Managers/ClickManager
@onready var task_board: TaskBoard = $Managers/TaskBoard
@onready var day_manager: DayManager = $Managers/DayManager
@onready var seating_manager: SeatingManager = $Managers/SeatingManager

@onready var daily_summary: Control = $UI/DailySummary
@onready var shop_panel: Control = $UI/Shop
@onready var game_over_panel: Control = $UI/GameOver
@onready var demo_complete_panel: Control = $UI/DemoComplete
@onready var tutorial_panel: Control = $UI/Tutorial
@onready var pause_menu: Control = $UI/PauseMenu
@onready var hud: GameHUD = $HUD

var _robot_instance: Robot = null
var _rak_tablet_extra: TabletRack = null
var _player_spawn: Vector2 = Vector2.ZERO


func _ready() -> void:
	_bake_navigation_mesh()
	_hubungkan_sinyal()
	_sembunyikan_semua_panel()
	_cek_dan_spawn_robot()
	_cek_dan_spawn_meja()
	_cek_dan_spawn_rak_tablet()
	_player_spawn = player.global_position
	AudioManager.play_bgm("gameplay")

	if not GameManager.tutorial_selesai and GameManager.hari_sekarang == 1:
		click_manager.input_blocked = true
		tutorial_panel.visible = true
	else:
		day_manager.mulai_hari()


func _bake_navigation_mesh() -> void:
	if nav_region == null:
		return
	var poly := NavigationPolygon.new()
	poly.agent_radius = 10.0

	# Batas luar lantai yang dapat dilewati + celah pintu masuk (DoorPoint ~ x=330, y=131)
	var outer := PackedVector2Array([
		Vector2(24, 174),
		Vector2(296, 174),
		Vector2(296, 120),
		Vector2(364, 120),
		Vector2(364, 174),
		Vector2(1128, 174),
		Vector2(1128, 632),
		Vector2(24, 632),
	])
	var source_geom := NavigationMeshSourceGeometryData2D.new()
	source_geom.add_traversable_outline(outer)
	source_geom.add_obstruction_outline(PackedVector2Array([
		Vector2(440, 174),
		Vector2(936, 174),
		Vector2(936, 266),
		Vector2(440, 266),
	]))

	# Lubang halangan semua Meja (memberi ruang StandPoint atas & bawah serta sisi kursi)
	for node in get_tree().get_nodes_in_group("tables"):
		if node is Table:
			var tbl := node as Table
			var p: Vector2 = tbl.global_position
			source_geom.add_obstruction_outline(PackedVector2Array([
				p + Vector2(120, 44),
				p + Vector2(200, 44),
				p + Vector2(200, 116),
				p + Vector2(120, 116),
			]))

	NavigationServer2D.bake_from_source_geometry_data(poly, source_geom)
	nav_region.navigation_polygon = poly
	get_tree().physics_frame.connect(_sync_navigation_map, CONNECT_ONE_SHOT)


func _sync_navigation_map() -> void:
	if nav_region and is_inside_tree():
		NavigationServer2D.map_force_update(nav_region.get_navigation_map())


func _hubungkan_sinyal() -> void:
	Events.hari_selesai.connect(_on_hari_selesai)
	Events.game_over.connect(_on_game_over)
	Events.demo_selesai.connect(_on_demo_selesai)
	Events.upgrade_dibeli.connect(_on_upgrade_dibeli)
	Events.hari_mulai.connect(_on_hari_mulai)

	hud.pause_pressed.connect(_on_pause_button)

	if tutorial_panel.has_signal("tutorial_selesai"):
		tutorial_panel.tutorial_selesai.connect(_on_tutorial_selesai)
	if daily_summary.has_signal("lanjut_ke_shop"):
		daily_summary.lanjut_ke_shop.connect(_on_summary_lanjut)
	if daily_summary.has_signal("menu_utama"):
		daily_summary.menu_utama.connect(_on_summary_menu)
	if shop_panel.has_signal("shop_ditutup"):
		shop_panel.shop_ditutup.connect(_on_shop_ditutup)


func _sembunyikan_semua_panel() -> void:
	daily_summary.visible = false
	shop_panel.visible = false
	game_over_panel.visible = false
	demo_complete_panel.visible = false
	tutorial_panel.visible = false
	pause_menu.visible = false


func _cek_dan_spawn_robot() -> void:
	if GameManager.get_level_upgrade(&"robot") >= 1 and _robot_instance == null:
		_robot_instance = ROBOT_SCENE.instantiate() as Robot
		objects_container.add_child(_robot_instance)
		_robot_instance.setup(task_board, robot_home_point.global_position)


func _on_upgrade_dibeli(upgrade: Upgrade) -> void:
	if upgrade and upgrade.id == &"robot":
		_cek_dan_spawn_robot()
	elif upgrade and (upgrade.id == &"meja2" or upgrade.id == &"meja4"):
		_cek_dan_spawn_meja()
	elif upgrade and upgrade.id == &"rak_tablet":
		_cek_dan_spawn_rak_tablet()


func _cek_dan_spawn_meja() -> void:
	var pool := _kumpulkan_meja_upgrade()
	var spawned := 0
	spawned += _susun_meja_id(&"meja4", TABLE4_SCENE, pool, SLOT_MEJA4)
	spawned += _susun_meja_id(&"meja2", TABLE2_SCENE, pool, SLOT_MEJA2)
	if spawned > 0:
		_refresh_meja()


func _kumpulkan_meja_upgrade() -> Dictionary:
	var pool: Dictionary = {}
	for child in objects_container.get_children():
		var id: Variant = child.get_meta("meja_id", null)
		if id == null:
			continue
		if not pool.has(id):
			pool[id] = []
		pool[id].append(child)
	return pool


## Pakai ulang meja yang sudah ada atau spawn baru, tempatkan pada `slots` sesuai level.
func _susun_meja_id(id: StringName, scene: PackedScene, pool: Dictionary, slots: Array[Vector2]) -> int:
	var level := GameManager.get_level_upgrade(id)
	var nodes: Array = pool.get(id, [])
	var spawned := 0
	for i in range(mini(level, slots.size())):
		var tbl: Node2D = null
		if i < nodes.size() and is_instance_valid(nodes[i]):
			tbl = nodes[i]
		else:
			tbl = scene.instantiate() as Node2D
			objects_container.add_child(tbl)
			tbl.set_meta("meja_id", id)
			spawned += 1
		tbl.position = slots[i]
	return spawned


func _refresh_meja() -> void:
	if seating_manager:
		seating_manager.refresh_tables()
	_bake_navigation_mesh()


## Spawn rak tablet tambahan (1x) setelah dibeli di shop.
func _cek_dan_spawn_rak_tablet() -> void:
	if GameManager.get_level_upgrade(&"rak_tablet") < 1:
		return
	if is_instance_valid(_rak_tablet_extra):
		return
	# Tempelkan di node konter agar sebaris dengan rak tablet default.
	var parent: Node = get_tree().get_first_node_in_group("counter")
	if parent == null:
		parent = objects_container
	_rak_tablet_extra = TABLET_RACK_SCENE.instantiate() as TabletRack
	parent.add_child(_rak_tablet_extra)
	_rak_tablet_extra.position = SLOT_RAK_TABLET


func _on_tutorial_selesai() -> void:
	GameManager.tutorial_selesai = true
	tutorial_panel.visible = false
	click_manager.input_blocked = false
	day_manager.mulai_hari()


func _on_hari_selesai(ringkasan: Dictionary) -> void:
	click_manager.input_blocked = true
	daily_summary.tampilkan(ringkasan)


## Tiap hari dimulai, MC dan robot kembali ke titik spawn/home.
func _on_hari_mulai(_hari: int) -> void:
	if player:
		player.kembali_ke(_player_spawn)
	if _robot_instance and is_instance_valid(_robot_instance):
		_robot_instance.kembali_ke_home()


## Summary [LANJUT] -> tampilkan Shop (mode antar-hari).
func _on_summary_lanjut() -> void:
	daily_summary.visible = false
	shop_panel.buka()


## Summary [MENU UTAMA] -> simpan progres lalu kembali ke menu utama.
func _on_summary_menu() -> void:
	# Maju satu hari agar "Lanjutkan" tidak mengulang hari yang sudah selesai.
	GameManager.lanjut_hari_berikutnya()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


## Shop [MULAI HARI X] -> mulai hari berikutnya.
func _on_shop_ditutup() -> void:
	shop_panel.visible = false
	GameManager.lanjut_hari_berikutnya()
	click_manager.input_blocked = false
	day_manager.mulai_hari()


func _on_game_over() -> void:
	click_manager.input_blocked = true
	game_over_panel.tampilkan(GameManager.ringkasan_terakhir)


func _on_demo_selesai() -> void:
	click_manager.input_blocked = true
	demo_complete_panel.tampilkan(GameManager.ringkasan_terakhir)


func _boleh_pause() -> bool:
	return not (tutorial_panel.visible or daily_summary.visible or shop_panel.visible or game_over_panel.visible or demo_complete_panel.visible)


func _on_pause_button() -> void:
	if _boleh_pause():
		pause_menu.toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if not _boleh_pause():
			return
		pause_menu.toggle_pause()
		get_viewport().set_input_as_handled()
