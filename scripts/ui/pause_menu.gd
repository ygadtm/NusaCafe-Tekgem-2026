extends Control

const MAIN_SCENE := "res://scenes/main/Main.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_style_buttons()
	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(func():
		get_tree().paused = false
		GameManager.reset_game()
		get_tree().change_scene_to_file(MAIN_SCENE)
	)
	menu_button.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file(MENU_SCENE)
	)


func _style_buttons() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.16, 0.36)
	normal.border_color = Color(0.95, 0.71, 0.19)
	normal.set_border_width_all(4)

	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.15, 0.22, 0.48)
	hover.border_color = Color(0.29, 0.94, 0.91)

	for button in [resume_button, restart_button, menu_button]:
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.add_theme_color_override("font_color", Color(0.29, 0.94, 0.91))
		button.add_theme_color_override("font_hover_color", Color.WHITE)
		button.add_theme_color_override("font_focus_color", Color.WHITE)


func toggle_pause() -> void:
	var paused := not visible
	visible = paused
	get_tree().paused = paused
	if paused:
		resume_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_resume()
		get_viewport().set_input_as_handled()


func _resume() -> void:
	visible = false
	get_tree().paused = false
