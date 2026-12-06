extends PanelContainer

signal beli_diklik(upgrade: Upgrade)
signal resep_diklik(dish: Dish)

const C_GREEN := Color("5dff9a")
const C_RED := Color("ff5d7a")
const C_DARK := Color(0.09, 0.11, 0.22, 1)
const C_TEXT_DARK := Color(0.05, 0.07, 0.12, 1)
const C_TEXT_MUTED := Color(0.62, 0.66, 0.78, 1)

@onready var name_label: Label = %NameLabel
@onready var level_label: Label = %LevelLabel
@onready var desc_label: Label = %DescLabel
@onready var price_label: Label = %PriceLabel
@onready var buy_button: Button = %BuyButton

var _upgrade: Upgrade
var _dish: Dish
var _icon_rect: TextureRect


func _ready() -> void:
	buy_button.pressed.connect(func():
		if _upgrade:
			beli_diklik.emit(_upgrade)
		elif _dish:
			resep_diklik.emit(_dish)
	)


func setup(upgrade: Upgrade, current_level: int, max_level: int) -> void:
	_dish = null
	if _icon_rect:
		_icon_rect.visible = false
	_upgrade = upgrade
	name_label.text = _base_name(upgrade.nama)
	desc_label.text = _format_deskripsi(upgrade)
	price_label.text = "Harga: Rp %s" % GameHUD.format_rupiah(upgrade.harga)

	var lv_text := "Lv. %d / %d" % [upgrade.level, max_level]
	if current_level >= max_level:
		lv_text += "  •  MAX"
	level_label.text = lv_text

	refresh_status()


func setup_dish(dish: Dish) -> void:
	_upgrade = null
	_dish = dish
	_tampilkan_ikon_dish(dish)
	name_label.text = dish.nama
	level_label.text = "%s • Rp %s/porsi • %ds" % [
		dish.asal_daerah,
		GameHUD.format_rupiah(dish.harga),
		int(round(dish.waktu_masak)),
	]
	desc_label.text = dish.deskripsi
	if dish.harga_buka <= 0:
		price_label.text = "Resep Awal (Gratis)"
	else:
		price_label.text = "Buka Resep: Rp %s" % GameHUD.format_rupiah(dish.harga_buka)
	refresh_status()


func _tampilkan_ikon_dish(dish: Dish) -> void:
	if dish == null or dish.tekstur_sajian == null:
		if _icon_rect:
			_icon_rect.visible = false
		return
	if _icon_rect == null:
		_icon_rect = TextureRect.new()
		_icon_rect.name = "DishIcon"
		_icon_rect.custom_minimum_size = Vector2(44, 44)
		_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var hbox := get_node_or_null("HBox")
		if hbox:
			hbox.add_child(_icon_rect)
			hbox.move_child(_icon_rect, 0)
	var tex := dish.tekstur_sajian
	var frame_w := int(tex.get_width() / maxi(dish.jumlah_frame, 1))
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(0, 0, frame_w, tex.get_height())
	_icon_rect.texture = atlas
	_icon_rect.visible = true


func _format_deskripsi(upgrade: Upgrade) -> String:
	if upgrade.id == &"robot_speed":
		var mult := (Robot.BASE_SPEED + Robot.SPEED_PER_LEVEL * float(upgrade.level)) / Robot.BASE_SPEED
		return "Robot bergerak %.2f kali lebih cepat." % mult
	if upgrade.id == &"player_speed":
		var walk_mult := (Player.WALK_BASE + Player.SPEED_PER_LEVEL * float(upgrade.level)) / Player.WALK_BASE
		var sprint_mult := (Player.SPRINT_BASE + Player.SPEED_PER_LEVEL * float(upgrade.level)) / Player.SPRINT_BASE
		return "Player bergerak %.2f kali lebih cepat (sprint %.2f kali lebih cepat)." % [walk_mult, sprint_mult]
	return upgrade.deskripsi


## Hapus akhiran " Lv. N" dari nama resource agar level tampil di LevelLabel.
func _base_name(nama: String) -> String:
	var idx := nama.rfind(" Lv.")
	if idx > 0:
		return nama.substr(0, idx)
	return nama


func _apply_buy_style(bg: Color, font_col: Color) -> void:
	# Reset override lama tiap refresh.
	for state in ["normal", "hover", "pressed", "disabled"]:
		buy_button.remove_theme_stylebox_override(state)

	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		var state_bg := bg
		if state == "hover" or state == "pressed":
			state_bg = bg.lightened(0.12)
		sb.bg_color = state_bg
		sb.set_border_width_all(2)
		sb.border_color = bg.darkened(0.3)
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_right = 4
		sb.corner_radius_bottom_left = 4
		buy_button.add_theme_stylebox_override(state, sb)

	buy_button.add_theme_color_override("font_color", font_col)
	buy_button.add_theme_color_override("font_hover_color", font_col)
	buy_button.add_theme_color_override("font_focus_color", font_col)
	buy_button.add_theme_color_override("font_pressed_color", font_col)
	buy_button.add_theme_color_override("font_disabled_color", font_col)


func refresh_status() -> void:
	if _dish != null:
		if GameManager.is_resep_terbuka(_dish):
			buy_button.text = "TERBUKA"
			buy_button.disabled = true
			_apply_buy_style(C_RED, C_TEXT_DARK)
		elif GameManager.bisa_beli_resep(_dish):
			buy_button.text = "BELI"
			buy_button.disabled = false
			_apply_buy_style(C_GREEN, C_TEXT_DARK)
		else:
			buy_button.text = "UANG KURANG"
			buy_button.disabled = true
			_apply_buy_style(C_DARK, C_TEXT_MUTED)
		return
	if _upgrade == null:
		return
	var lvl := GameManager.get_level_upgrade(_upgrade.id)
	if lvl >= _upgrade.level:
		buy_button.text = "SUDAH DIBELI"
		buy_button.disabled = true
		_apply_buy_style(C_RED, C_TEXT_DARK)
	elif GameManager.bisa_beli_upgrade(_upgrade):
		buy_button.text = "BELI"
		buy_button.disabled = false
		_apply_buy_style(C_GREEN, C_TEXT_DARK)
	elif _upgrade.butuh_hari > 0 and GameManager.hari_sekarang < _upgrade.butuh_hari:
		buy_button.text = "TERKUNCI SAMPAI HARI KE-%d" % _upgrade.butuh_hari
		buy_button.disabled = true
		_apply_buy_style(C_DARK, C_TEXT_MUTED)
	elif GameManager.uang < _upgrade.harga:
		buy_button.text = "UANG KURANG"
		buy_button.disabled = true
		_apply_buy_style(C_DARK, C_TEXT_MUTED)
	else:
		# Level sebelumnya belum dibeli (beli berurutan).
		buy_button.text = "TERKUNCI"
		buy_button.disabled = true
		_apply_buy_style(C_DARK, C_TEXT_MUTED)