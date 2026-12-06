extends Control

const MAIN_SCENE := "res://scenes/main/Main.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

@onready var title_label: Label = $CenterContainer/Panel/VBox/Title
@onready var detail_label: Label = %DetailLabel
@onready var endless_button: Button = %EndlessButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	if GameManager.mode_pameran:
		# Mode pameran: satu tombol COBA LAGI (mulai bersih), tanpa endless.
		endless_button.visible = false
		menu_button.text = "COBA LAGI"
		menu_button.pressed.connect(func():
			GameManager.reset_game()
			get_tree().change_scene_to_file(MAIN_SCENE)
		)
	else:
		endless_button.text = "MAIN MODE BEBAS"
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
	if GameManager.mode_pameran:
		title_label.text = "DEMO SELESAI!"
		detail_label.text = "Terima kasih sudah bermain Nusa Cafe!\nTotal Bintang: %d ★ • Saldo Akhir: Rp %s" % [
			GameManager.total_bintang,
			GameHUD.format_rupiah(GameManager.uang),
		]
	else:
		title_label.text = "HARI KE-%d SELESAI!" % hari
		detail_label.text = "Kamu menuntaskan bab pembuka Nusa Cafe. Mode Bebas kini terbuka!\nTotal Bintang: %d ★ • Saldo Akhir: Rp %s" % [
			GameManager.total_bintang,
			GameHUD.format_rupiah(GameManager.uang),
		]
	visible = true
	if GameManager.mode_pameran:
		menu_button.grab_focus()
	else:
		endless_button.grab_focus()
