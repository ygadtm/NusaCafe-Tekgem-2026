class_name TicketSlot
extends PanelContainer

const SERVICE_TIME := 60.0
const C_CYAN := Color("4df0e6")
const C_DIM := Color("6f86a0")
const C_TEXT := Color("e8f7ff")
const C_GOOD := Color("5dff9a")
const C_WARN := Color("ff5d7a")

const STATE_TEXT := {
	"waiting_prep": "Menunggu koki",
	"preparing": "Dimasak...",
	"ready": "Siap diantar!",
}

@onready var table_label: Label = %TableLabel
@onready var state_label: Label = %StateLabel
@onready var item_label: Label = %ItemLabel
@onready var timer_bar: ProgressBar = %TimerBar
@onready var time_label: Label = %TimeLabel

var _panel_style: StyleBoxFlat
var _fill_style: StyleBoxFlat
var _urgent := false


func _ready() -> void:
	# duplikat style supaya tiap tiket punya warna sendiri
	_panel_style = get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	add_theme_stylebox_override("panel", _panel_style)
	_fill_style = timer_bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	timer_bar.add_theme_stylebox_override("fill", _fill_style)
	clear()


func _process(_delta: float) -> void:
	if _urgent:
		modulate.a = 0.7 + 0.3 * absf(sin(Time.get_ticks_msec() / 150.0))
	else:
		modulate.a = 1.0


## tk: {"table": 3, "item": "Jamu Galaxy", "time_left": 42.5, "state": "preparing"}
func set_ticket(tk: Dictionary) -> void:
	var left := clampf(float(tk.get("time_left", SERVICE_TIME)), 0.0, SERVICE_TIME)
	var color := _time_color(left)
	var state: String = tk.get("state", "")

	table_label.text = "MEJA %d" % int(tk.get("table", 0))
	table_label.add_theme_color_override("font_color", C_CYAN)
	item_label.text = str(tk.get("item", "-"))
	item_label.add_theme_color_override("font_color", C_TEXT)
	state_label.text = STATE_TEXT.get(state, "")
	state_label.add_theme_color_override("font_color", C_GOOD if state == "ready" else C_DIM)

	timer_bar.value = left / SERVICE_TIME
	_fill_style.bg_color = color
	time_label.text = "%ds" % ceili(left)
	time_label.add_theme_color_override("font_color", color)

	_urgent = left <= 10.0 and left > 0.0
	_panel_style.border_color = C_WARN if _urgent else C_CYAN


func clear() -> void:
	table_label.text = "— kosong —"
	table_label.add_theme_color_override("font_color", C_DIM)
	item_label.text = ""
	state_label.text = ""
	timer_bar.value = 0.0
	time_label.text = ""
	_urgent = false
	_panel_style.border_color = C_DIM


# warna mengikuti tier bintang di GDD (31-60 = 5★, 21-30 = 4★, ...)
func _time_color(left: float) -> Color:
	if left > 30.0: return C_GOOD
	if left > 20.0: return Color("b6f55d")
	if left > 10.0: return Color("ffd94d")
	if left > 5.0: return Color("ff9a3d")
	return C_WARN
