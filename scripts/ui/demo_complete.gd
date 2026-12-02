extends Control

const MAIN_SCENE := "res://scenes/main/Main.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var detail_label: Label = %DetailLabel
@onready var endless_button: Button = %EndlessButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	endless_button.pressed.connect(func():
		GameManager.endless_mode = true
		GameManager.lanjut_hari_berikutnya()
		visible = false
		get_tree().change_scene_to_file(MAIN_SCENE)
	)
	menu_button.pressed.connect(func():
		get_tree().change_scene_to_file(MENU_SCENE)
	)


func tampilkan(ringkasan: Dictionary) -> void:
	var hari := int(ringkasan.get("hari", GameManager.hari_sekarang))
	detail_label.text = "Selamat! Kamu berhasil menyelesaikan Demo MVP Nusa Cafe hingga Hari %d.\nTotal Bintang: %d ★ • Saldo Akhir: Rp %s" % [
		hari,
		GameManager.total_bintang,
		GameHUD.format_rupiah(GameManager.uang),
	]
	visible = true
	endless_button.grab_focus()
