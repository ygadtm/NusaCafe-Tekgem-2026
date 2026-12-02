extends Control

const MAIN_SCENE := "res://scenes/main/Main.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var detail_label: Label = %DetailLabel
@onready var retry_button: Button = %RetryButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	retry_button.pressed.connect(func():
		GameManager.reset_game()
		get_tree().change_scene_to_file(MAIN_SCENE)
	)
	menu_button.pressed.connect(func():
		get_tree().change_scene_to_file(MENU_SCENE)
	)


func tampilkan(ringkasan: Dictionary) -> void:
	var hari := int(ringkasan.get("hari", GameManager.hari_sekarang))
	detail_label.text = "Rating harian di bawah 2.5 ★ selama 3 hari berturut-turut.\nBerhenti di Hari %d • Total Bintang: %d ★ • Saldo: Rp %s" % [
		hari,
		GameManager.total_bintang,
		GameHUD.format_rupiah(GameManager.uang),
	]
	visible = true
	retry_button.grab_focus()
