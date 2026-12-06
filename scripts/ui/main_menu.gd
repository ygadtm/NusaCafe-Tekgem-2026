extends Control

@export_file("*.tscn") var game_scene_path: String = "res://scenes/main/Main.tscn"

const SETTINGS_SCENE := "res://scenes/ui/settings_menu.tscn"
const SETTINGS_PATH := "user://settings.cfg"

@onready var _new_button: Button = %NewGame
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _load_button: Button = %LoadGame


func _ready() -> void:
	_style_buttons()
	_new_button.pressed.connect(_on_new_game_pressed)
	_load_button.pressed.connect(_on_load_game_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)

	_load_button.disabled = not GameManager.ada_save()
	# Mode pameran: selalu mulai bersih, sembunyikan "Load Game".
	if GameManager.mode_pameran:
		_load_button.visible = false
	_apply_saved_volume()
	AudioManager.play_bgm("menu")
	_new_button.grab_focus()


func _on_new_game_pressed() -> void:
	GameManager.reset_game()
	_open_game()


func _on_load_game_pressed() -> void:
	GameManager.muat_game()
	_open_game()


func _open_game() -> void:
	if not ResourceLoader.exists(game_scene_path):
		push_warning("Scene gameplay tidak ditemukan: " + game_scene_path)
		return
	get_tree().change_scene_to_file(game_scene_path)


func _on_settings_pressed() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _apply_saved_volume() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var volume := float(config.get_value("audio", "volume", 80.0))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001) / 100.0))


func _style_buttons() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.16, 0.36)
	normal.border_color = Color(0.95, 0.71, 0.19)
	normal.set_border_width_all(4)

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.15, 0.22, 0.48)
	hover.border_color = Color(0.29, 0.94, 0.91)

	for button in [_new_button, _load_button, _settings_button, _quit_button]:
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.add_theme_color_override("font_color", Color(0.29, 0.94, 0.91))
		button.add_theme_color_override("font_hover_color", Color.WHITE)
