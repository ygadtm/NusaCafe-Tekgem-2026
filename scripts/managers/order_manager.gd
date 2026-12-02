class_name OrderManager
extends Node

const ORDER_GRACE_LIMIT := -15.0

var pesanan_aktif: Array[Order] = []
var _next_id: int = 1


func _ready() -> void:
	add_to_group("order_manager")
	if not Events.pesanan_dibuat.is_connected(_on_pesanan_dibuat):
		Events.pesanan_dibuat.connect(_on_pesanan_dibuat)
	if not Events.makanan_siap.is_connected(_on_makanan_siap):
		Events.makanan_siap.connect(_on_makanan_siap)
	if not Events.makanan_diantar.is_connected(_on_makanan_diantar):
		Events.makanan_diantar.connect(_on_makanan_diantar)
	_emit_papan()


func _on_pesanan_dibuat(order: Order) -> void:
	if order == null:
		return
	order.id = _next_id
	_next_id += 1
	pesanan_aktif.append(order)

	var kitchen := get_tree().get_first_node_in_group("kitchen_window")
	if kitchen and kitchen.has_method("mulai_masak"):
		kitchen.mulai_masak(order)

	Events.pesanan_masuk_papan.emit(order)
	_emit_papan()


func _on_makanan_siap(order: Order) -> void:
	if order == null or order.state == "cancelled":
		return
	var counter := get_tree().get_first_node_in_group("counter")
	if counter and counter.has_method("taruh_makanan"):
		counter.taruh_makanan(order)
	_emit_papan()


func _on_makanan_diantar(order: Order) -> void:
	if order == null:
		return
	order.state = "delivered"
	pesanan_aktif.erase(order)
	_emit_papan()


func batalkan_pesanan(order: Order) -> void:
	if order == null:
		return
	order.state = "cancelled"
	pesanan_aktif.erase(order)

	var kitchen := get_tree().get_first_node_in_group("kitchen_window")
	if kitchen and kitchen.has_method("batalkan_pesanan"):
		kitchen.batalkan_pesanan(order)

	var counter := get_tree().get_first_node_in_group("counter")
	if counter and counter.has_method("hapus_pesanan"):
		counter.hapus_pesanan(order)

	var player := get_tree().get_first_node_in_group("player")
	if player and "membawa" in player and player.membawa == order:
		player.taruh_benda()

	_emit_papan()


func _process(delta: float) -> void:
	if pesanan_aktif.is_empty():
		return

	var expired: Array[Order] = []
	for ord in pesanan_aktif:
		ord.time_left -= delta
		if ord.time_left <= ORDER_GRACE_LIMIT:
			expired.append(ord)

	for ord in expired:
		if ord.table and is_instance_valid(ord.table) and ord.table.has_method("waktu_pesanan_habis"):
			ord.table.waktu_pesanan_habis()
		else:
			batalkan_pesanan(ord)

	_emit_papan()


func _emit_papan() -> void:
	var sorted := pesanan_aktif.duplicate()
	sorted.sort_custom(func(a: Order, b: Order) -> bool:
		return a.time_left < b.time_left
	)
	var tiket: Array = []
	for i in range(mini(sorted.size(), 3)):
		tiket.append(sorted[i].to_ticket_dict())
	Events.papan_pesanan_berubah.emit(tiket)
