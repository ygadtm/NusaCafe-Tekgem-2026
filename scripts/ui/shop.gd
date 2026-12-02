extends Control

signal shop_ditutup

const SHOP_CARD_SCENE := preload("res://scenes/ui/shop_card.tscn")

@onready var money_label: Label = %MoneyLabel
@onready var tab_robot_btn: Button = %TabRobotButton
@onready var tab_recipe_btn: Button = %TabRecipeButton
@onready var robot_list: VBoxContainer = %RobotList
@onready var recipe_box: VBoxContainer = %RecipeBox
@onready var close_button: Button = %CloseButton

var _cards: Array = []


func _ready() -> void:
	tab_robot_btn.pressed.connect(func(): _pilih_tab(true))
	tab_recipe_btn.pressed.connect(func(): _pilih_tab(false))
	close_button.pressed.connect(func(): shop_ditutup.emit())
	_bangun_daftar_robot()
	_pilih_tab(true)


func _bangun_daftar_robot() -> void:
	for child in robot_list.get_children():
		child.queue_free()
	_cards.clear()

	for upg in GameManager.upgrades:
		var card := SHOP_CARD_SCENE.instantiate()
		robot_list.add_child(card)
		card.setup(upg)
		card.beli_diklik.connect(_on_beli_diklik)
		_cards.append(card)


func buka() -> void:
	_refresh_semua()
	_pilih_tab(true)
	visible = true
	close_button.grab_focus()


func _pilih_tab(robot_tab: bool) -> void:
	robot_list.visible = robot_tab
	recipe_box.visible = not robot_tab


func _on_beli_diklik(upgrade: Upgrade) -> void:
	if GameManager.beli_upgrade(upgrade):
		Events.toast_tampil.emit("%s berhasil dibeli!" % upgrade.nama, Color("5dff9a"))
	else:
		Events.toast_tampil.emit("Pembelian gagal.", Color("ff5d7a"))
	_refresh_semua()


func _refresh_semua() -> void:
	money_label.text = "Saldo: Rp %s" % GameHUD.format_rupiah(GameManager.uang)
	for card in _cards:
		if is_instance_valid(card):
			card.refresh_status()
