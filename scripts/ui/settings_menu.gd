extends Control

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SETTINGS_PATH := "user://settings.cfg"

const COLOR_CYAN := Color(0.29, 0.94, 0.91)
const COLOR_MAGENTA := Color(0.88, 0.19, 0.62)
const COLOR_GOLD := Color(0.95, 0.71, 0.19)
const COLOR_NAVY := Color(0.06, 0.09, 0.20)
const COLOR_NAVY_LIGHT := Color(0.11, 0.16, 0.36)
const COLOR_NAVY_HOVER := Color(0.15, 0.22, 0.48)

@onready var _volume_label: Label = %VolumeLabel
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_style_back_button()
	_style_slider()
	_volume_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.99))

	_volume_slider.value_changed.connect(_apply_volume)
	_back_button.pressed.connect(_on_back_pressed)

	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	_volume_slider.value = float(config.get_value("audio", "volume", 80.0))
	_apply_volume(_volume_slider.value)
	AudioManager.play_bgm("menu")
	_back_button.grab_focus()


func _apply_volume(value: float) -> void:
	_volume_label.text = "Volume: %d%%" % int(value)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001) / 100.0))


func _on_back_pressed() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "volume", _volume_slider.value)
	config.save(SETTINGS_PATH)
	get_tree().change_scene_to_file(MENU_SCENE)


func _make_box(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	return box


func _style_back_button() -> void:
	var normal := _make_box(COLOR_NAVY_LIGHT, COLOR_GOLD, 4)
	var hover := _make_box(COLOR_NAVY_HOVER, COLOR_CYAN, 4)
	_back_button.add_theme_stylebox_override("normal", normal)
	_back_button.add_theme_stylebox_override("hover", hover)
	_back_button.add_theme_stylebox_override("pressed", hover)
	_back_button.add_theme_color_override("font_color", COLOR_CYAN)
	_back_button.add_theme_color_override("font_hover_color", Color.WHITE)


func _style_slider() -> void:
	var track := _make_box(COLOR_NAVY, COLOR_GOLD, 2)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := _make_box(COLOR_CYAN, COLOR_CYAN, 2)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	var fill_highlight := _make_box(COLOR_MAGENTA, COLOR_MAGENTA, 2)
	fill_highlight.content_margin_top = 4
	fill_highlight.content_margin_bottom = 4

	_volume_slider.add_theme_stylebox_override("slider", track)
	_volume_slider.add_theme_stylebox_override("grabber_area", fill)
	_volume_slider.add_theme_stylebox_override("grabber_area_highlight", fill_highlight)
	_volume_slider.add_theme_icon_override("grabber", _square_icon(COLOR_CYAN))
	_volume_slider.add_theme_icon_override("grabber_highlight", _square_icon(COLOR_MAGENTA))


func _square_icon(color: Color) -> ImageTexture:
	var image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
