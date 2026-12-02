class_name Counter
extends TileMapLayer

const PIXEL_FONT := preload("res://assets/fonts/HS_LunaObscura.otf")

@onready var food_slots: Node2D = $FoodSlots
@onready var stand_point: Marker2D = $StandPoint

var _slot_sprites: Array[Sprite2D] = []
var _slot_labels: Array[Label] = []
var _slot_orders: Array = [null, null, null]


func _ready() -> void:
	add_to_group("counter")
	for child in food_slots.get_children():
		if child is Sprite2D:
			child.visible = false
			child.z_index = 2
			_slot_sprites.append(child)

			var lbl := Label.new()
			lbl.position = Vector2(-20, -28)
			lbl.size = Vector2(40, 14)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_override("font", PIXEL_FONT)
			lbl.add_theme_font_size_override("font_size", 9)
			lbl.add_theme_color_override("font_color", Color("4df0e6"))
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 1))
			lbl.add_theme_constant_override("outline_size", 3)
			lbl.visible = false
			child.add_child(lbl)
			_slot_labels.append(lbl)


func taruh_makanan(order: Order) -> bool:
	for i in range(_slot_orders.size()):
		if _slot_orders[i] == null:
			_slot_orders[i] = order
			order.counter_slot = i
			if i < _slot_sprites.size():
				_slot_sprites[i].visible = true
			if i < _slot_labels.size():
				_slot_labels[i].text = "M%d" % order.table_number
				_slot_labels[i].visible = true
			return true
	return false


func hapus_pesanan(order: Order) -> void:
	for i in range(_slot_orders.size()):
		if _slot_orders[i] == order:
			_kosongkan_slot(i)
			return


func _kosongkan_slot(idx: int) -> void:
	_slot_orders[idx] = null
	if idx < _slot_sprites.size():
		_slot_sprites[idx].visible = false
	if idx < _slot_labels.size():
		_slot_labels[idx].visible = false


func diklik(player: Node) -> void:
	if player and player.has_method("pergi_ke"):
		player.pergi_ke(stand_point.global_position, func(): _aksi_pemain(player))


func _aksi_pemain(player: Node) -> void:
	if player.membawa != null:
		Events.toast_tampil.emit("Tangan penuh! Antar barang yang dibawa dulu.", Color("ff9a3d"))
		return

	var best_idx := -1
	var min_time := INF
	for i in range(_slot_orders.size()):
		var ord: Order = _slot_orders[i]
		if ord != null and ord.time_left < min_time:
			min_time = ord.time_left
			best_idx = i

	if best_idx == -1:
		Events.toast_tampil.emit("Belum ada makanan siap saji di konter.", Color("6f86a0"))
		return

	var picked: Order = _slot_orders[best_idx]
	_kosongkan_slot(best_idx)
	picked.counter_slot = -1
	picked.state = "picked_up"
	player.ambil_benda(picked)
	AudioManager.play_sfx("pickup_food")
