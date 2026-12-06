class_name GameHUD
extends CanvasLayer

signal pause_pressed

const MAX_QUEUE_VISIBLE := 3
const C_TEXT := Color("e8f7ff")
const C_GOOD := Color("5dff9a")
const C_WARN := Color("ff5d7a")

const TICKET_SCENE := preload("res://scenes/ui/ticket_slot.tscn")
const CARD_WIDTH := 250.0
const CARD_GAP := 8.0
const QUEUE_OFFSCREEN_X := -290.0
const SLIDE_IN_TIME := 0.35
const SLIDE_OUT_TIME := 0.3
const DISPLAY_TIME := 5.0
const NOTIF_DISPLAY_TIME := 5.0

@onready var day_label: Label = %DayLabel
@onready var income_label: Label = %IncomeLabel
@onready var rating_label: Label = %RatingLabel
@onready var status_label: Label = %StatusLabel
@onready var day_bar: ProgressBar = %DayBar
@onready var order_queue: Control = %OrderQueue
@onready var prompt_panel: PanelContainer = %PromptPanel
@onready var prompt_label: Label = %PromptLabel
@onready var toast_label: Label = %ToastLabel
@onready var pause_button: Button = %PauseButton

var _toast_tween: Tween
var _queue_cards: Array[Control] = []
var _entry_by_key: Dictionary = {}
var _known_ids: Dictionary = {}
var _ticket_data: Dictionary = {}
var _pending_ids: Array[int] = []
var _reflow_tween: Tween
var _notif_seq: int = 0


func _ready() -> void:
	set_income(0, 0)
	set_rating(0.0, 0)
	set_day(GameManager.hari_sekarang)
	set_bad_days(GameManager.bad_days)
	set_day_progress(1.0)
	set_board([])
	_update_prompt_benda(null)

	Events.pendapatan_harian_berubah.connect(set_income)
	Events.rata_bintang_berubah.connect(set_rating)
	Events.bad_day_berubah.connect(set_bad_days)
	Events.hari_mulai.connect(func(hari: int): set_day(hari))
	Events.hari_progress_berubah.connect(set_day_progress)
	Events.papan_pesanan_berubah.connect(set_board)
	Events.makanan_siap.connect(_on_makanan_siap)
	Events.bintang_diterima.connect(show_rating)
	Events.toast_tampil.connect(func(teks: String, warna: Color): show_toast(teks, warna, 2.2))

	pause_button.pressed.connect(func(): pause_pressed.emit())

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
		show_interact_prompt("Membawa: Tablet — Klik Meja menunggu atau kembalikan ke Rak Tablet")
	elif membawa is Order:
		var ord: Order = membawa
		show_interact_prompt("Membawa: %s (Meja %d) — Klik Meja %d" % [ord.dish.nama, ord.table_number, ord.table_number])


func set_income(pendapatan: int, target: int) -> void:
	income_label.text = "Rp %s / Rp %s" % [format_rupiah(pendapatan), format_rupiah(target)]


func set_rating(rata: float, jumlah: int) -> void:
	if jumlah <= 0:
		rating_label.text = "★ —"
	else:
		rating_label.text = "★ %.1f" % rata


func set_day(day: int) -> void:
	day_label.text = "HARI %d" % day


func set_bad_days(count: int) -> void:
	if count <= 0:
		status_label.text = "NORMAL DAY"
		status_label.add_theme_color_override("font_color", C_GOOD)
	else:
		status_label.text = "WARNING DAY %d/%d" % [mini(count, GameManager.MAX_WARNING_DAYS), GameManager.MAX_WARNING_DAYS]
		status_label.add_theme_color_override("font_color", C_WARN)


func set_day_progress(ratio: float) -> void:
	day_bar.value = clampf(ratio, 0.0, 1.0)


func set_board(tickets: Array) -> void:
	var active_ids := {}
	for tk in tickets:
		var id := int(tk.get("id", 0))
		if id <= 0:
			continue
		active_ids[id] = true
		_ticket_data[id] = tk

		if _entry_by_key.has(id):
			var wrapper: Control = _entry_by_key[id]
			if is_instance_valid(wrapper):
				var card: TicketSlot = wrapper.get_meta("card", null)
				if is_instance_valid(card):
					card.set_ticket(tk)
		elif not _known_ids.has(id):
			_known_ids[id] = true
			if _queue_cards.size() < MAX_QUEUE_VISIBLE:
				_show_ticket(id)
			else:
				_pending_ids.append(id)

	# Tiket yang pesanannya sudah selesai/dibatalkan langsung keluar.
	for id in _known_ids.keys():
		if active_ids.has(id):
			continue
		_known_ids.erase(id)
		_ticket_data.erase(id)
		_pending_ids.erase(id)
		if _entry_by_key.has(id):
			var wrapper: Control = _entry_by_key[id]
			if is_instance_valid(wrapper):
				_exit_entry(wrapper)

	for i in range(_pending_ids.size() - 1, -1, -1):
		if not _ticket_data.has(_pending_ids[i]):
			_pending_ids.remove_at(i)


func _show_ticket(id: int) -> void:
	if not _ticket_data.has(id):
		return
	var card := TICKET_SCENE.instantiate() as TicketSlot
	_push_entry(card, id, DISPLAY_TIME, 72.0, func(): card.set_ticket(_ticket_data[id]))


func _push_entry(card: Control, key: Variant, duration: float, min_height: float, setup: Callable = Callable()) -> void:
	var wrapper := Control.new()
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.set_meta("entry_key", key)
	order_queue.add_child(wrapper)

	wrapper.add_child(card)
	wrapper.set_meta("card", card)
	_ignore_mouse_recursive(card)
	if setup.is_valid():
		setup.call()

	card.size = Vector2(CARD_WIDTH, maxf(card.get_combined_minimum_size().y, min_height))
	card.position = Vector2.ZERO
	wrapper.size = card.size
	wrapper.custom_minimum_size = card.size

	var target_y := _queue_height()
	wrapper.position = Vector2(QUEUE_OFFSCREEN_X, target_y)
	wrapper.modulate.a = 0.0

	_queue_cards.append(wrapper)
	_entry_by_key[key] = wrapper

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(wrapper, "position:x", 0.0, SLIDE_IN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(wrapper, "modulate:a", 1.0, SLIDE_IN_TIME)
	wrapper.set_meta("entry_tween", tw)

	var timer := Timer.new()
	timer.wait_time = duration
	timer.one_shot = true
	timer.autostart = true
	wrapper.add_child(timer)
	timer.timeout.connect(func(): _exit_entry(wrapper))

	_reflow_queue()


func _exit_entry(wrapper: Control, show_next: bool = true) -> void:
	if not is_instance_valid(wrapper) or not _queue_cards.has(wrapper):
		return

	var key: Variant = wrapper.get_meta("entry_key", null)
	_queue_cards.erase(wrapper)
	_entry_by_key.erase(key)

	var entry_tw: Tween = wrapper.get_meta("entry_tween", null)
	if entry_tw and entry_tw.is_valid():
		entry_tw.kill()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(wrapper, "position:x", QUEUE_OFFSCREEN_X, SLIDE_OUT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(wrapper, "modulate:a", 0.0, SLIDE_OUT_TIME)
	tw.finished.connect(func():
		if is_instance_valid(wrapper):
			wrapper.queue_free()
	)

	_reflow_queue()
	if show_next:
		_show_next_pending()


func push_notification(text: String, color: Color = C_TEXT) -> void:
	_notif_seq += 1
	var key := "notif_%d" % _notif_seq
	var card := _build_notification_card(text, color)
	if _queue_cards.size() >= MAX_QUEUE_VISIBLE:
		_exit_entry(_queue_cards[0], false)
	_push_entry(card, key, NOTIF_DISPLAY_TIME, 48.0)
	_show_next_pending()


func _build_notification_card(text: String, color: Color) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07058824, 0.078431375, 0.14901961, 0.9)
	style.set_border_width_all(2)
	style.border_color = color
	style.content_margin_left = 10.0
	style.content_margin_top = 8.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 1))
	label.add_theme_constant_override("outline_size", 3)
	panel.add_child(label)
	return panel


func _on_makanan_siap(order: Order) -> void:
	if order == null:
		return
	push_notification("Makanan Meja %d Siap!" % order.table_number, C_GOOD)


func _reflow_queue() -> void:
	if _reflow_tween and _reflow_tween.is_valid():
		_reflow_tween.kill()
	_reflow_tween = null

	var valid_cards: Array[Control] = []
	for card in _queue_cards:
		if is_instance_valid(card):
			valid_cards.append(card)
	if valid_cards.is_empty():
		return

	_reflow_tween = create_tween()
	_reflow_tween.set_parallel(true)
	var y := 0.0
	for card in valid_cards:
		_reflow_tween.tween_property(card, "position:y", y, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		y += card.size.y + CARD_GAP


func _queue_height() -> float:
	var h := 0.0
	for card in _queue_cards:
		if is_instance_valid(card):
			h += card.size.y + CARD_GAP
	return h


func _show_next_pending() -> void:
	while _queue_cards.size() < MAX_QUEUE_VISIBLE and not _pending_ids.is_empty():
		var id: int = _pending_ids.pop_front()
		if _ticket_data.has(id) and not _entry_by_key.has(id):
			_show_ticket(id)


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)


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
