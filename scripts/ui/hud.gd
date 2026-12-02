class_name GameHUD
extends CanvasLayer

const MAX_SLOTS := 3
const MAX_BAD_DAYS := 3
const C_TEXT := Color("e8f7ff")
const C_GOOD := Color("5dff9a")
const C_WARN := Color("ff5d7a")

@onready var day_label: Label = %DayLabel
@onready var money_label: Label = %MoneyLabel
@onready var status_label: Label = %StatusLabel
@onready var day_bar: ProgressBar = %DayBar
@onready var board_title: Label = %BoardTitle
@onready var board_panel: PanelContainer = $Root/BoarPanel
@onready var slots: Array = [%Slot1, %Slot2, %Slot3]
@onready var prompt_panel: PanelContainer = %PromptPanel
@onready var prompt_label: Label = %PromptLabel
@onready var toast_label: Label = %ToastLabel

var _toast_tween: Tween
var _board_tween: Tween
const BOARD_SHOW_TIME := 4.0


func _ready() -> void:
	set_money(GameManager.uang)
	set_day(GameManager.hari_sekarang)
	set_bad_days(GameManager.bad_days)
	set_day_progress(0.0)
	set_board([])
	board_panel.visible = false
	_update_prompt_benda(null)

	Events.uang_berubah.connect(set_money)
	Events.bad_day_berubah.connect(set_bad_days)
	Events.hari_mulai.connect(func(hari: int): set_day(hari))
	Events.hari_progress_berubah.connect(set_day_progress)
	Events.papan_pesanan_berubah.connect(set_board)
	Events.pesanan_masuk_papan.connect(func(_o): _flash_board())
	Events.makanan_siap.connect(_on_makanan_siap)
	Events.bintang_diterima.connect(show_rating)
	Events.toast_tampil.connect(func(teks: String, warna: Color): show_toast(teks, warna, 2.2))

	call_deferred("_hubungkan_player")


func _hubungkan_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_signal("benda_berubah"):
		if not player.benda_berubah.is_connected(_update_prompt_benda):
			player.benda_berubah.connect(_update_prompt_benda)
		_update_prompt_benda(player.membawa)


func _update_prompt_benda(membawa: Variant) -> void:
	if membawa == null:
		show_interact_prompt("Tangan Kosong — Klik Rak Tablet / Konter / Meja")
	elif membawa is String and membawa == "tablet":
		show_interact_prompt("Membawa: Tablet — Klik Meja yang menunggu tablet")
	elif membawa is Order:
		var ord: Order = membawa
		show_interact_prompt("Membawa: %s (Meja %d) — Klik Meja %d" % [ord.dish.nama, ord.table_number, ord.table_number])


func set_money(amount: int) -> void:
	money_label.text = "Rp %s" % format_rupiah(amount)


func set_day(day: int) -> void:
	day_label.text = "HARI %d" % day


func set_bad_days(count: int) -> void:
	if count <= 0:
		status_label.text = "NORMAL DAY"
		status_label.add_theme_color_override("font_color", C_GOOD)
	else:
		status_label.text = "WARNING DAY %d/%d" % [count, MAX_BAD_DAYS]
		status_label.add_theme_color_override("font_color", C_WARN)


func set_day_progress(ratio: float) -> void:
	day_bar.value = clampf(ratio, 0.0, 1.0)


func set_board(tickets: Array) -> void:
	board_title.text = "PAPAN PESANAN  %d/%d" % [mini(tickets.size(), MAX_SLOTS), MAX_SLOTS]
	for i in MAX_SLOTS:
		if i < tickets.size():
			slots[i].set_ticket(tickets[i])
		else:
			slots[i].clear()


func _flash_board() -> void:
	board_panel.visible = true
	board_panel.modulate.a = 1.0
	if _board_tween:
		_board_tween.kill()
	_board_tween = create_tween()
	_board_tween.tween_interval(BOARD_SHOW_TIME)
	_board_tween.tween_property(board_panel, "modulate:a", 0.0, 0.4)
	_board_tween.tween_callback(func(): board_panel.visible = false)


func _on_makanan_siap(order: Order) -> void:
	if order == null:
		return
	_flash_board()
	show_toast("Meja %d — %s siap diantar!" % [order.table_number, order.dish.nama], C_GOOD, 3.0)


func show_interact_prompt(text: String, key := "") -> void:
	prompt_label.text = ("[%s]  %s" % [key, text]) if key != "" else text
	prompt_panel.visible = true


func hide_interact_prompt() -> void:
	prompt_panel.visible = false


func show_rating(stars: int, reward: int, late := false) -> void:
	stars = clampi(stars, 1, 5)
	var text := "%s   +Rp %s" % ["★".repeat(stars) + "☆".repeat(5 - stars), format_rupiah(reward)]
	if late:
		text += "  (TERLAMBAT -15%)"
	show_toast(text, C_WARN if late else C_GOOD, 2.2)


func show_toast(text: String, color: Color = C_TEXT, duration := 2.0) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", color)
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.4)


static func format_rupiah(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if n < 0 else "") + out
