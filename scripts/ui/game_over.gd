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
	var pendapatan := int(ringkasan.get("pendapatan", 0))
	var target := int(ringkasan.get("target", 0))
	detail_label.text = "Target pendapatan harian tidak tercapai %d kali — game over.\nBerhenti di Hari %d • Pendapatan terakhir: Rp %s / Rp %s\nTotal Bintang: %d ★ • Saldo: Rp %s" % [
		GameManager.MAX_BAD_DAYS,
		hari,
		GameHUD.format_rupiah(pendapatan),
		GameHUD.format_rupiah(target),
		GameManager.total_bintang,
		GameHUD.format_rupiah(GameManager.uang),
	]
	visible = true
	retry_button.grab_focus()
