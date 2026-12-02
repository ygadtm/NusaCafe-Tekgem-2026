extends Control

signal buka_shop
signal lanjut_hari

@onready var title_label: Label = %TitleLabel
@onready var served_label: Label = %ServedLabel
@onready var gave_up_label: Label = %GaveUpLabel
@onready var income_label: Label = %IncomeLabel
@onready var star_label: Label = %StarLabel
@onready var status_label: Label = %StatusLabel
@onready var total_money_label: Label = %TotalMoneyLabel
@onready var shop_button: Button = %ShopButton
@onready var next_day_button: Button = %NextDayButton


func _ready() -> void:
	shop_button.pressed.connect(func(): buka_shop.emit())
	next_day_button.pressed.connect(func(): lanjut_hari.emit())


func tampilkan(ringkasan: Dictionary) -> void:
	var hari := int(ringkasan.get("hari", GameManager.hari_sekarang))
	var dilayani := int(ringkasan.get("pelanggan_dilayani", 0))
	var menyerah := int(ringkasan.get("pelanggan_menyerah", 0))
	var pendapatan := int(ringkasan.get("pendapatan", 0))
	var rata := float(ringkasan.get("rata_bintang", 5.0))
	var bad := int(ringkasan.get("bad_days", GameManager.bad_days))
	var total_uang := int(ringkasan.get("uang_total", GameManager.uang))

	title_label.text = "RINGKASAN HARI %d" % hari
	served_label.text = "Pelanggan Dilayani: %d" % dilayani
	gave_up_label.text = "Pelanggan Menyerah: %d" % menyerah
	income_label.text = "Pendapatan Hari Ini: Rp %s" % GameHUD.format_rupiah(pendapatan)
	star_label.text = "Rata-rata Rating: %.1f ★" % rata
	total_money_label.text = "Saldo Kas: Rp %s" % GameHUD.format_rupiah(total_uang)

	if bad <= 0:
		status_label.text = "Status Kafe: NORMAL DAY (Rating >= 2.5 ★)"
		status_label.add_theme_color_override("font_color", Color("5dff9a"))
	else:
		status_label.text = "WARNING DAY %d/%d — Rating di bawah 2.5 ★! (Kesempatan terakhir!)" % [mini(bad, GameManager.MAX_WARNING_DAYS), GameManager.MAX_WARNING_DAYS]
		status_label.add_theme_color_override("font_color", Color("ff5d7a"))

	visible = true
	next_day_button.grab_focus()
