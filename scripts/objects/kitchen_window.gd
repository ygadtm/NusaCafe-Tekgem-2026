class_name KitchenWindow
extends Node2D

const MAX_SLOTS := 3
const DRINK_SFX_INTERVAL := 3.5

@onready var chefbot: AnimatedSprite2D = $chefbot
@onready var progress_container: Node2D = $progresbar
@onready var steam: CPUParticles2D = get_node_or_null("Steam")
@onready var pickup_point: Marker2D = get_node_or_null("PickupPoint")

var _bars: Array[ProgressBar] = []
var _active_slots: Array = [null, null, null]
var _pending_queue: Array[Order] = []
var _drink_sfx_timer: float = 0.0


func _ready() -> void:
	add_to_group("kitchen_window")
	for child in progress_container.get_children():
		if child is ProgressBar:
			child.min_value = 0.0
			child.max_value = 1.0
			child.value = 0.0
			child.visible = false
			_bars.append(child)
	_update_cooking_visuals()


func mulai_masak(order: Order) -> void:
	if order == null:
		return
	for i in range(MAX_SLOTS):
		if _active_slots[i] == null:
			_mulai_di_slot(i, order)
			return
	order.state = "waiting_prep"
	_pending_queue.append(order)


func _mulai_di_slot(slot_idx: int, order: Order) -> void:
	order.state = "preparing"
	order.cook_time_elapsed = 0.0
	_active_slots[slot_idx] = order
	if slot_idx < _bars.size():
		_bars[slot_idx].value = 0.0
		_bars[slot_idx].visible = true
	if order.dish and order.dish.is_minuman:
		AudioManager.play_sfx("make_drink", 0.04, -2.0)
		_drink_sfx_timer = DRINK_SFX_INTERVAL
	_update_cooking_visuals()


func batalkan_pesanan(order: Order) -> void:
	if order == null:
		return
	var q_idx := _pending_queue.find(order)
	if q_idx != -1:
		_pending_queue.remove_at(q_idx)
		return
	for i in range(MAX_SLOTS):
		if _active_slots[i] == order:
			_selesaikan_slot(i, false)
			return


func _process(delta: float) -> void:
	var buat_minuman := false
	for i in range(MAX_SLOTS):
		var ord: Order = _active_slots[i]
		if ord == null:
			continue
		if ord.dish and ord.dish.is_minuman:
			buat_minuman = true
		ord.cook_time_elapsed += delta
		var ratio := clampf(ord.cook_time_elapsed / maxf(ord.cook_time_total, 0.1), 0.0, 1.0)
		if i < _bars.size():
			_bars[i].value = ratio
		if ord.cook_time_elapsed >= ord.cook_time_total:
			_selesaikan_slot(i, true)

	if buat_minuman:
		_drink_sfx_timer -= delta
		if _drink_sfx_timer <= 0.0:
			AudioManager.play_sfx("make_drink", 0.05, -4.0)
			_drink_sfx_timer = DRINK_SFX_INTERVAL
	else:
		_drink_sfx_timer = 0.0


func _selesaikan_slot(slot_idx: int, emit_ready: bool) -> void:
	var finished_order: Order = _active_slots[slot_idx]
	_active_slots[slot_idx] = null
	if slot_idx < _bars.size():
		_bars[slot_idx].visible = false
		_bars[slot_idx].value = 0.0

	if emit_ready and finished_order != null:
		finished_order.state = "ready"
		Events.makanan_siap.emit(finished_order)

	if not _pending_queue.is_empty():
		var next_order: Order = _pending_queue.pop_front()
		_mulai_di_slot(slot_idx, next_order)

	_update_cooking_visuals()


func _update_cooking_visuals() -> void:
	var ada_masak := false
	for slot in _active_slots:
		if slot != null:
			ada_masak = true
			break
	if chefbot:
		if ada_masak:
			if not chefbot.is_playing():
				chefbot.play("default")
		else:
			chefbot.stop()
			chefbot.frame = 0
	if steam:
		steam.emitting = ada_masak
