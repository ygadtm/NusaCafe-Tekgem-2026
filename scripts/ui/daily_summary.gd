extends Control

signal lanjut_ke_shop
signal menu_utama

@onready var title_label: Label = %TitleLabel
@onready var served_label: Label = %ServedLabel
@onready var gave_up_label: Label = %GaveUpLabel
@onready var income_label: Label = %IncomeLabel
@onready var star_label: Label = %StarLabel
@onready var status_label: Label = %StatusLabel
@onready var warning_label: Label = %WarningLabel
@onready var total_money_label: Label = %TotalMoneyLabel
@onready var lanjut_button: Button = %LanjutButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	lanjut_button.pressed.connect(func(): lanjut_ke_shop.emit())
	menu_button.pressed.connect(func(): menu_utama.emit())


func tampilkan(ringkasan: Dictionary) -> void:
	var hari := int(ringkasan.get("hari", GameManager.hari_sekarang))
	var dilayani := int(ringkasan.get("pelanggan_dilayani", 0))
	var menyerah := int(ringkasan.get("pelanggan_menyerah", 0))
	var pendapatan := int(ringkasan.get("pendapatan", 0))
	var target := int(ringkasan.get("target", 0))
	var lolos := bool(ringkasan.get("lolos", pendapatan >= target))
	var rata := float(ringkasan.get("rata_bintang", 5.0))
	var bad := int(ringkasan.get("bad_days", GameManager.bad_days))
	var total_uang := int(ringkasan.get("uang_total", GameManager.uang))

	title_label.text = "RINGKASAN HARI %d" % hari
	served_label.text = "Pelanggan Dilayani: %d" % dilayani
	gave_up_label.text = "Pelanggan Menyerah: %d" % menyerah
	income_label.text = "Pendapatan: Rp %s / Rp %s (target)" % [
		GameHUD.format_rupiah(pendapatan),
		GameHUD.format_rupiah(target),
	]
	star_label.text = "Rata-rata Rating: %.1f ★" % rata
	total_money_label.text = "Saldo Kas: Rp %s" % GameHUD.format_rupiah(total_uang)

	if lolos:
		status_label.text = "TARGET TERCAPAI ✓"
		status_label.add_theme_color_override("font_color", Color("5dff9a"))
	else:
		status_label.text = "BELUM CAPAI TARGET ✗"
		status_label.add_theme_color_override("font_color", Color("ff5d7a"))

	if bad > 0:
		var sisa := maxi(GameManager.MAX_BAD_DAYS - bad, 0)
		warning_label.visible = true
		warning_label.text = "WARNING DAY — sisa %d kesempatan" % sisa
		warning_label.add_theme_color_override("font_color", Color("ff5d7a"))
	else:
		warning_label.visible = false

	visible = true
	lanjut_button.grab_focus()