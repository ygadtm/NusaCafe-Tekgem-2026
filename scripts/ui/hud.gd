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
@onready var slots: Array = [%Slot1, %Slot2, %Slot3]
@onready var prompt_panel: PanelContainer = %PromptPanel
@onready var prompt_label: Label = %PromptLabel
@onready var toast_label: Label = %ToastLabel

var _toast_tween: Tween


func _ready() -> void:
	set_money(0)
	set_day(1)
	set_bad_days(0)
	set_day_progress(0.0)
	set_board([])
	
	set_money(150000)
	set_day(3)
	set_bad_days(1)
	set_day_progress(0.4)
	set_board([
		{"table": 3, "item": "Jamu Galaxy", "time_left": 42.0, "state": "preparing"},
		{"table": 5, "item": "Nasi Goreng Neon", "time_left": 8.0, "state": "ready"},
	])
	show_interact_prompt("Catat pesanan")
	show_rating(4, 25000)


func set_money(amount: int) -> void:
	money_label.text = "Rp %s" % _format_rupiah(amount)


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


func show_interact_prompt(text: String, key := "E") -> void:
	prompt_label.text = "[%s]  %s" % [key, text]
	prompt_panel.visible = true


func hide_interact_prompt() -> void:
	prompt_panel.visible = false


func show_rating(stars: int, reward: int, late := false) -> void:
	stars = clampi(stars, 1, 5)
	var text := "%s   +Rp %s" % ["★".repeat(stars) + "☆".repeat(5 - stars), _format_rupiah(reward)]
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


func _format_rupiah(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if n < 0 else "") + out
