extends Control

signal shop_ditutup

const SHOP_CARD_SCENE := preload("res://scenes/ui/shop_card.tscn")
const URUTAN_ID: Array[StringName] = [
	&"robot", &"robot_speed", &"player_speed", &"cook_speed", &"menu_price",
	&"meja2", &"meja4", &"rak_tablet",
]

@onready var money_label: Label = %MoneyLabel
@onready var tab_robot_btn: Button = %TabRobotButton
@onready var tab_skill_btn: Button = %TabSkillButton
@onready var tab_recipe_btn: Button = %TabRecipeButton
@onready var scroll_robot: ScrollContainer = %ScrollRobot
@onready var scroll_skill: ScrollContainer = %ScrollSkill
@onready var robot_list: VBoxContainer = %RobotList
@onready var skill_list: VBoxContainer = %SkillList
@onready var scroll_recipe: ScrollContainer = %ScrollRecipe
@onready var recipe_list: VBoxContainer = %RecipeList
@onready var close_button: Button = %CloseButton

var _cards: Array = []
var _recipe_cards: Array = []
var _by_id: Dictionary = {}
var _card_id: Dictionary = {}


func _ready() -> void:
	tab_robot_btn.pressed.connect(func(): _pilih_tab("robot"))
	tab_skill_btn.pressed.connect(func(): _pilih_tab("skill"))
	tab_recipe_btn.pressed.connect(func(): _pilih_tab("recipe"))
	close_button.pressed.connect(func(): shop_ditutup.emit())
	_bangun_daftar()
	_pilih_tab("robot")


func _bersihkan(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()


func _bangun_daftar() -> void:
	_bersihkan(robot_list)
	_bersihkan(skill_list)
	_bersihkan(recipe_list)
	_cards.clear()
	_recipe_cards.clear()
	_by_id.clear()
	_card_id.clear()

	# Kelompokkan semua resource upgrade berdasarkan id (satu kartu per id).
	for upg in GameManager.upgrades:
		if not _by_id.has(upg.id):
			_by_id[upg.id] = []
		_by_id[upg.id].append(upg)
	for id in _by_id.keys():
		_by_id[id].sort_custom(func(a: Upgrade, b: Upgrade) -> bool:
			return a.level < b.level
		)

	# Buat kartu sesuai urutan id yang dikenal GameManager.
	for id in URUTAN_ID:
		_buat_kartu(id)
	# Jaga-jaga untuk id lain yang belum ditangani.
	for id in _by_id.keys():
		if not _card_id.values().has(id):
			_buat_kartu(id)

	# Daftar resep menu Nusantara pada tab RESEP NUSANTARA.
	for dish in GameManager.menu:
		var card := SHOP_CARD_SCENE.instantiate()
		recipe_list.add_child(card)
		card.setup_dish(dish)
		card.resep_diklik.connect(_on_resep_diklik)
		_recipe_cards.append(card)


func _buat_kartu(id: StringName) -> void:
	if not _by_id.has(id):
		return
	var list: Array = _by_id[id]
	if list.is_empty():
		return

	var kategori: String = (list[0] as Upgrade).kategori
	var target_list: VBoxContainer = null
	if kategori == "skill":
		target_list = skill_list
	elif kategori == "robot":
		target_list = robot_list
	if target_list == null:
		return

	var card := SHOP_CARD_SCENE.instantiate()
	target_list.add_child(card)
	card.beli_diklik.connect(_on_beli_diklik)
	_cards.append(card)
	_card_id[card] = id
	_apply_card(card, id)


func _max_level(list: Array) -> int:
	var upg := list.back() as Upgrade
	return upg.level if upg else 0


## Resource level yang akan dibeli berikutnya (atau level maksimum bila sudah penuh).
func _upgrade_berikut(list: Array, current_level: int) -> Upgrade:
	var max_level := _max_level(list)
	var target_level := mini(current_level + 1, max_level)
	for u in list:
		var upg := u as Upgrade
		if upg and upg.level == target_level:
			return upg
	return list.back() as Upgrade


func _apply_card(card: Node, id: StringName) -> void:
	var list: Array = _by_id[id]
	var current := GameManager.get_level_upgrade(id)
	var chosen := _upgrade_berikut(list, current)
	card.setup(chosen, current, _max_level(list))


func buka() -> void:
	_refresh_semua()
	_pilih_tab("robot")
	visible = true
	close_button.grab_focus()


func _pilih_tab(nama: String) -> void:
	scroll_robot.visible = nama == "robot"
	scroll_skill.visible = nama == "skill"
	scroll_recipe.visible = nama == "recipe"


func _on_beli_diklik(upgrade: Upgrade) -> void:
	if GameManager.beli_upgrade(upgrade):
		Events.toast_tampil.emit("%s berhasil dibeli!" % upgrade.nama, Color("5dff9a"))
	else:
		Events.toast_tampil.emit("Pembelian gagal.", Color("ff5d7a"))
	_refresh_semua()


func _on_resep_diklik(dish: Dish) -> void:
	if GameManager.beli_resep(dish):
		Events.toast_tampil.emit("Resep %s berhasil dibuka!" % dish.nama, Color("5dff9a"))
	else:
		Events.toast_tampil.emit("Pembelian gagal.", Color("ff5d7a"))
	_refresh_semua()


func _refresh_semua() -> void:
	money_label.text = "Saldo: Rp %s" % GameHUD.format_rupiah(GameManager.uang)
	close_button.text = "MULAI HARI %d" % (GameManager.hari_sekarang + 1)
	for card in _cards:
		if is_instance_valid(card):
			var id: StringName = _card_id.get(card, &"")
			if _by_id.has(id):
				_apply_card(card, id)
	for card in _recipe_cards:
		if is_instance_valid(card):
			card.refresh_status()