class_name Table
extends Node2D

enum State {
	KOSONG,
	RESERVED,
	MENUNGGU_TABLET,
	MEMILIH_MENU,
	MENUNGGU_MAKANAN,
	MAKAN,
	SIAP_BAYAR,
	KOTOR,
}

const MENU_READ_TIME := 2.5
const EAT_DURATION := 6.0
const ORDER_GRACE_TIME := 0.0
const PAY_ICON_TEX := preload("res://assets/ui/pay_icon.png")
const PIXEL_FONT := preload("res://assets/fonts/HS_LunaObscura.otf")

@export var table_number: int = 1
@export var waktu_sabar_maks: float = 35.0

@onready var seats_container: Node2D = $seats
@onready var plates_container: Node2D = $plate
@onready var dirty_icon: Sprite2D = $dirtiicon
@onready var tablet_spot: Marker2D = $TabletSpot
@onready var holo_anim: AnimatedSprite2D = $TabletSpot/HoloAnim
@onready var request_bub: AnimatedSprite2D = $RequestBub
@onready var holo_clock: Sprite2D = $RequestBub/HoloClock
@onready var stand_point: Marker2D = $StandPoint
@onready var stand_point_2: Marker2D = get_node_or_null("stand point 2") if has_node("stand point 2") else get_node_or_null("StandPoint2")
@onready var _order_bar: ProgressBar = $OrderBar

var state: State = State.KOSONG
var kapasitas: int = 0
var pelanggan_aktif: Array = []
var _pelanggan_tiba: int = 0
var tablet_terpasang: bool = false
var tablet_siap_diambil: bool = false
var tablet_asal_rak: TabletRack = null # rak asal tablet yang terpasang di meja ini
var pesanan_aktif: Order = null
var _dish_aktif: Dish = null
var _piring_aktif: Array[Sprite2D] = []
var sisa_waktu: float = 0.0
var _sub_timer: float = 0.0

var tagihan_akhir: int = 0
var bintang_akhir: int = 5
var terlambat_akhir: bool = false
var diklaim_robot: bool = false

var _pay_icon: Sprite2D
var _table_badge: Label
var _order_label: Label
var _order_bar_default_top: float = 20.0
var _order_bar_default_bottom: float = 29.0


func _ready() -> void:
	add_to_group("tables")
	kapasitas = seats_container.get_child_count()
	if _order_bar:
		_order_bar_default_top = _order_bar.offset_top
		_order_bar_default_bottom = _order_bar.offset_bottom
		_order_bar.z_index = 10
	if request_bub:
		request_bub.z_index = 10
	_setup_visual_helpers()
	_reset_visual()


func _setup_visual_helpers() -> void:
	_pay_icon = Sprite2D.new()
	_pay_icon.name = "PayIcon"
	_pay_icon.texture = PAY_ICON_TEX
	_pay_icon.position = Vector2(160, 44)
	_pay_icon.scale = Vector2(1.25, 1.25)
	_pay_icon.z_index = 10
	_pay_icon.visible = false
	add_child(_pay_icon)

	_table_badge = Label.new()
	_table_badge.name = "TableBadge"
	_table_badge.position = Vector2(138, 108)
	_table_badge.size = Vector2(44, 16)
	_table_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_table_badge.z_index = 3
	_table_badge.add_theme_font_override("font", PIXEL_FONT)
	_table_badge.add_theme_font_size_override("font_size", 10)
	_table_badge.add_theme_color_override("font_color", Color("4df0e6"))
	_table_badge.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 1))
	_table_badge.add_theme_constant_override("outline_size", 3)
	_table_badge.text = "M%d" % table_number
	add_child(_table_badge)

	_order_label = Label.new()
	_order_label.name = "OrderLabel"
	_order_label.position = Vector2(80, 8)
	_order_label.size = Vector2(160, 16)
	_order_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_order_label.z_index = 10
	_order_label.visible = false
	_order_label.add_theme_font_override("font", PIXEL_FONT)
	_order_label.add_theme_font_size_override("font_size", 10)
	_order_label.add_theme_color_override("font_color", Color("4df0e6"))
	_order_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12, 1))
	_order_label.add_theme_constant_override("outline_size", 4)
	add_child(_order_label)


func set_table_number(num: int) -> void:
	table_number = num
	if _table_badge:
		_table_badge.text = "M%d" % table_number


func get_stand_position(from_pos: Vector2 = Vector2.INF) -> Vector2:
	if stand_point_2 == null or not from_pos.is_finite():
		return stand_point.global_position
	var d1 := from_pos.distance_squared_to(stand_point.global_position)
	var d2 := from_pos.distance_squared_to(stand_point_2.global_position)
	return stand_point.global_position if d1 <= d2 else stand_point_2.global_position


func get_seat_entry_position(seat: Node2D) -> Vector2:
	if seat == null:
		return get_stand_position()
	var is_left := seat.global_position.x < get_stand_position().x
	var entry_x := global_position.x + (104.0 if is_left else 216.0)
	return Vector2(entry_x, seat.global_position.y)


func _update_order_bar_color(rasio: float) -> void:
	if _order_bar == null:
		return
	if rasio < 0.25:
		_order_bar.modulate = Color("ff5d7a")
	elif rasio < 0.50:
		_order_bar.modulate = Color("ffd94d")
	else:
		_order_bar.modulate = Color.WHITE


func _reset_visual() -> void:
	if dirty_icon:
		dirty_icon.visible = false
	if tablet_spot:
		tablet_spot.visible = false
	if holo_anim:
		holo_anim.visible = false
		holo_anim.stop()
		holo_anim.modulate = Color(1, 1, 1, 1)
	if request_bub:
		request_bub.visible = false
		request_bub.stop()
	if holo_clock:
		holo_clock.visible = false
		holo_clock.frame = 0
	if _pay_icon:
		_pay_icon.visible = false
	if _order_label:
		_order_label.visible = false
	if _order_bar:
		_order_bar.visible = false
		_order_bar.modulate = Color.WHITE
	if plates_container:
		plates_container.visible = true
		for piring in plates_container.get_children():
			piring.visible = false


func _process(delta: float) -> void:
	match state:
		State.MENUNGGU_TABLET:
			sisa_waktu -= delta
			var ratio := clampf(sisa_waktu / maxf(waktu_sabar_maks, 1.0), 0.0, 1.0)
			_update_jam_holo(ratio)
			if _order_bar:
				_order_bar.value = ratio
				_update_order_bar_color(ratio)
			if sisa_waktu <= 0.0:
				_pelanggan_menyerah()
		State.MEMILIH_MENU:
			_sub_timer -= delta
			if _sub_timer <= 0.0:
				_kirim_pesanan_otomatis()
		State.MENUNGGU_MAKANAN:
			if pesanan_aktif != null:
				var ratio := clampf(maxf(pesanan_aktif.time_left, 0.0) / Order.SERVICE_TIME, 0.0, 1.0)
				_update_jam_holo(ratio)
				if _order_bar:
					_order_bar.value = ratio
					_update_order_bar_color(ratio)
		State.MAKAN:
			_sub_timer -= delta
			var max_eat := _dish_aktif.frame_makan_maks if _dish_aktif else 2
			var progress := clampf(1.0 - (_sub_timer / EAT_DURATION), 0.0, 1.0)
			var frame_idx := mini(int(floor(progress * float(max_eat + 1))), max_eat)
			for piring in _get_piring_terpakai():
				piring.frame = frame_idx
			if _sub_timer <= 0.0:
				_selesai_makan()

	if tablet_siap_diambil and holo_anim and holo_anim.visible:
		var pulse := 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.008)
		holo_anim.modulate = Color(1.0, 0.92, 0.5, pulse)


func _update_jam_holo(rasio: float) -> void:
	var frame_idx := 0
	if rasio > 0.75:
		frame_idx = 0
	elif rasio > 0.50:
		frame_idx = 1
	elif rasio > 0.25:
		frame_idx = 2
	else:
		frame_idx = 3

	if holo_clock:
		holo_clock.frame = frame_idx


func diklik(player: Node) -> void:
	if player and player.has_method("pergi_ke"):
		var target_pos := get_stand_position(player.global_position) if player is Node2D else get_stand_position()
		player.pergi_ke(target_pos, func(): _aksi_pemain(player))


func _aksi_pemain(player: Node) -> void:
	match state:
		State.MENUNGGU_TABLET:
			if player.membawa is String and player.membawa == "tablet":
				tablet_asal_rak = player.tablet_asal
				player.taruh_benda()
				_terima_tablet()
			else:
				Events.toast_tampil.emit("Ambil tablet di Rak Tablet dulu!", Color("ffd94d"))
		State.MENUNGGU_MAKANAN:
			if player.membawa is Order:
				var carried: Order = player.membawa
				if carried == pesanan_aktif or carried.table == self:
					player.taruh_benda()
					_sajikan_makanan(carried)
				else:
					Events.toast_tampil.emit("Pesanan ini untuk Meja %d!" % carried.table_number, Color("ff9a3d"))
			elif player.membawa == null and tablet_siap_diambil:
				_ambil_tablet_oleh_pemain(player)
			elif player.membawa == null:
				Events.toast_tampil.emit("Ambil makanan siap saji di Konter!", Color("ffd94d"))
			else:
				Events.toast_tampil.emit("Taruh tablet di Rak Tablet atau Meja menunggu terlebih dahulu!", Color("ffd94d"))
		State.MAKAN:
			if player.membawa == null and tablet_siap_diambil:
				_ambil_tablet_oleh_pemain(player)
		State.SIAP_BAYAR:
			if player.membawa == null or (player.membawa is String and player.membawa == "tablet"):
				_ambil_bayaran()
			else:
				Events.toast_tampil.emit("Taruh makanan dulu untuk mengambil bayaran!", Color("ffd94d"))
		State.KOTOR:
			if player.membawa == null:
				if tablet_siap_diambil:
					_ambil_tablet_oleh_pemain(player)
				else:
					_bersihkan_meja()
			else:
				Events.toast_tampil.emit("Kosongkan tangan untuk membersihkan meja!", Color("ffd94d"))


func reservasi_dan_dudukkan(grup_pelanggan: Array) -> void:
	if state != State.KOSONG:
		return
	pelanggan_aktif = grup_pelanggan.duplicate()
	_pelanggan_tiba = 0
	tablet_terpasang = false
	tablet_siap_diambil = false
	tablet_asal_rak = null
	pesanan_aktif = null
	_dish_aktif = null
	_piring_aktif.clear()
	diklaim_robot = false
	tagihan_akhir = 0
	state = State.RESERVED

	var min_sabar := 35.0
	for p in pelanggan_aktif:
		if p and "kesabaran" in p:
			min_sabar = minf(min_sabar, float(p.kesabaran))
	waktu_sabar_maks = min_sabar

	var kursi_asli := seats_container.get_children()
	var kursi_list := kursi_asli.duplicate()
	kursi_list.shuffle()
	for i in range(mini(pelanggan_aktif.size(), kursi_list.size())):
		var seat := kursi_list[i] as Node2D
		var piring := _cari_piring_untuk_kursi(seat, _piring_aktif)
		if piring != null:
			_piring_aktif.append(piring)
		var cust = pelanggan_aktif[i]
		if cust and cust.has_method("jalan_ke_kursi"):
			var seat_idx := kursi_asli.find(seat)
			cust.jalan_ke_kursi(get_seat_entry_position(seat), seat.global_position, self, seat_idx)


func _cari_piring_untuk_kursi(seat: Node2D, dipakai: Array[Sprite2D]) -> Sprite2D:
	if seat == null or plates_container == null:
		return null
	var best: Sprite2D = null
	var min_dist := INF
	for child in plates_container.get_children():
		if not (child is Sprite2D):
			continue
		var piring := child as Sprite2D
		if dipakai.has(piring):
			continue
		var d := piring.global_position.distance_squared_to(seat.global_position)
		if d < min_dist:
			min_dist = d
			best = piring
	return best


func _get_piring_terpakai() -> Array[Sprite2D]:
	if not _piring_aktif.is_empty():
		return _piring_aktif
	var fallback: Array[Sprite2D] = []
	if plates_container == null:
		return fallback
	var anak := plates_container.get_children()
	for i in range(mini(pelanggan_aktif.size(), anak.size())):
		if anak[i] is Sprite2D:
			fallback.append(anak[i] as Sprite2D)
	return fallback


func konfirmasi_duduk(customer: Node, seat_idx: int) -> void:
	if state != State.RESERVED:
		return
	Events.pelanggan_duduk.emit(customer, self, seat_idx)
	_pelanggan_tiba += 1
	if _pelanggan_tiba >= pelanggan_aktif.size():
		state = State.MENUNGGU_TABLET
		sisa_waktu = waktu_sabar_maks
		if request_bub:
			request_bub.visible = true
			request_bub.play("default")
		if holo_clock:
			holo_clock.visible = false
			_update_jam_holo(1.0)
		if _order_bar:
			_order_bar.offset_top = 4.0
			_order_bar.offset_bottom = 13.0
			_order_bar.value = 1.0
			_order_bar.modulate = Color.WHITE
			_order_bar.visible = true


func _terima_tablet() -> void:
	tablet_terpasang = true
	tablet_siap_diambil = false
	if _order_bar:
		_order_bar.visible = false
		_order_bar.modulate = Color.WHITE
	if request_bub:
		request_bub.visible = false
		request_bub.stop()
	if holo_clock:
		holo_clock.visible = false
	if tablet_spot:
		tablet_spot.visible = true
	if holo_anim:
		holo_anim.visible = true
		holo_anim.modulate = Color(1, 1, 1, 1)
		holo_anim.play("default")

	Events.tablet_diantar.emit(self)
	state = State.MEMILIH_MENU
	_sub_timer = MENU_READ_TIME


func _kirim_pesanan_otomatis() -> void:
	if state != State.MEMILIH_MENU:
		return
	var dish := GameManager.pilih_menu()
	var order := Order.new()
	order.table = self
	order.table_number = table_number
	order.dish = dish
	order.servings = maxi(pelanggan_aktif.size(), 1)
	order.cook_time_total = dish.waktu_masak * GameManager.faktor_waktu_masak()
	order.time_left = Order.SERVICE_TIME
	pesanan_aktif = order

	state = State.MENUNGGU_MAKANAN
	if _order_label:
		_order_label.text = dish.nama
		_order_label.visible = true
	if _order_bar:
		_order_bar.offset_top = _order_bar_default_top
		_order_bar.offset_bottom = _order_bar_default_bottom
		_order_bar.value = 1.0
		_order_bar.modulate = Color.WHITE
		_order_bar.visible = true
	# Pelanggan selesai memesan: tablet tetap di meja dan perlu diambil manual oleh pemain atau robot.
	tablet_siap_diambil = true
	if tablet_spot:
		tablet_spot.visible = true
	if holo_anim:
		holo_anim.visible = true
		holo_anim.stop()
		holo_anim.frame = 0
		holo_anim.modulate = Color(1.0, 0.92, 0.5, 1.0)
	_update_jam_holo(1.0)

	Events.pesanan_dibuat.emit(order)
	Events.tablet_siap_diambil.emit(self)


func _sajikan_makanan(order: Order) -> void:
	if state != State.MENUNGGU_MAKANAN:
		return
	bintang_akhir = order.hitung_bintang()
	terlambat_akhir = order.is_terlambat()
	var pengali_bayar := 1.0
	if pelanggan_aktif.size() > 0 and is_instance_valid(pelanggan_aktif[0]) and pelanggan_aktif[0].customer_type:
		pengali_bayar = pelanggan_aktif[0].customer_type.pengali_bayar
	var multiplier := _star_multiplier(bintang_akhir) * (0.85 if terlambat_akhir else 1.0) * pengali_bayar
	tagihan_akhir = int(round(
		float(order.dish.harga) * GameManager.faktor_harga_menu() * float(order.servings) * multiplier
	))

	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.sembunyikan_pesanan()
	if _order_label:
		_order_label.visible = false
	if _order_bar:
		_order_bar.visible = false
		_order_bar.modulate = Color.WHITE
	if holo_clock:
		holo_clock.visible = false
	if request_bub:
		request_bub.visible = false

	_dish_aktif = order.dish
	state = State.MAKAN
	_sub_timer = EAT_DURATION
	plates_container.visible = true
	for child in plates_container.get_children():
		child.visible = false
	for piring in _get_piring_terpakai():
		if _dish_aktif and _dish_aktif.tekstur_sajian:
			piring.texture = _dish_aktif.tekstur_sajian
			piring.hframes = maxi(_dish_aktif.jumlah_frame, 1)
		piring.visible = true
		piring.frame = 0

	pesanan_aktif = null
	Events.makanan_diantar.emit(order)


func _star_multiplier(bintang: int) -> float:
	match clampi(bintang, 1, 5):
		1:
			return 0.8
		2:
			return 0.9
		3:
			return 1.0
		4:
			return 1.1
		_:
			return 1.2


func _selesai_makan() -> void:
	state = State.SIAP_BAYAR
	if _pay_icon:
		_pay_icon.visible = true
	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.tampilkan_siap_bayar(true)
	AudioManager.play_sfx("done_eating")
	Events.meja_siap_bayar.emit(self)


func _ambil_tablet_meja() -> bool:
	if not tablet_terpasang or not tablet_siap_diambil:
		return false
	tablet_terpasang = false
	tablet_siap_diambil = false
	if tablet_spot:
		tablet_spot.visible = false
	if holo_anim:
		holo_anim.visible = false
		holo_anim.stop()
		holo_anim.modulate = Color(1, 1, 1, 1)
	AudioManager.play_sfx("tablet_pickup")
	Events.tablet_diambil.emit(self)
	return true


func _ambil_tablet_oleh_pemain(player: Node) -> void:
	var asal := tablet_asal_rak
	if _ambil_tablet_meja():
		player.ambil_benda("tablet")
		player.tablet_asal = asal


func ambil_tablet_oleh_robot() -> bool:
	return _ambil_tablet_meja()


func ambil_bayaran_oleh_robot() -> bool:
	if state != State.SIAP_BAYAR:
		return false
	_ambil_bayaran()
	return true


func _ambil_bayaran() -> void:
	if state != State.SIAP_BAYAR:
		return
	var bayaran := tagihan_akhir
	var bintang := bintang_akhir
	var terlambat := terlambat_akhir
	tagihan_akhir = 0

	GameManager.tambah_uang(bayaran)
	Events.bintang_diterima.emit(bintang, bayaran, terlambat)

	if _pay_icon:
		_pay_icon.visible = false
	if not tablet_siap_diambil:
		if tablet_spot:
			tablet_spot.visible = false
		if holo_anim:
			holo_anim.visible = false
			holo_anim.stop()
	var dirty_frame := _dish_aktif.frame_kotor if _dish_aktif else 3
	for piring in _get_piring_terpakai():
		piring.visible = true
		piring.frame = dirty_frame # Piring kotor / sisa makan

	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.keluar_kafe(true)
	pelanggan_aktif.clear()

	state = State.KOTOR
	diklaim_robot = false
	if dirty_icon:
		dirty_icon.visible = true
	Events.meja_kotor.emit(self)


func _bersihkan_meja() -> void:
	if state != State.KOTOR:
		return
	var ada_tablet := tablet_terpasang
	tablet_siap_diambil = false
	_kembalikan_tablet_ke_rak()
	if ada_tablet:
		Events.tablet_diambil.emit(self)
	state = State.KOSONG
	_dish_aktif = null
	_piring_aktif.clear()
	diklaim_robot = false
	_reset_visual()
	Events.meja_bersih.emit(self)


func bersihkan_oleh_robot() -> void:
	_bersihkan_meja()


func waktu_pesanan_habis() -> void:
	if state == State.MENUNGGU_MAKANAN:
		_pelanggan_menyerah()


func _pelanggan_menyerah() -> void:
	if pesanan_aktif != null:
		var order_mgr := get_tree().get_first_node_in_group("order_manager")
		if order_mgr and order_mgr.has_method("batalkan_pesanan"):
			order_mgr.batalkan_pesanan(pesanan_aktif)
		pesanan_aktif = null

	var ada_tablet := tablet_terpasang
	tablet_siap_diambil = false
	_kembalikan_tablet_ke_rak()
	if ada_tablet:
		Events.tablet_diambil.emit(self)
	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.menyerah()
	pelanggan_aktif.clear()
	tagihan_akhir = 0
	state = State.KOSONG
	_dish_aktif = null
	_piring_aktif.clear()
	diklaim_robot = false
	_reset_visual()
	Events.meja_bersih.emit(self)


func _kembalikan_tablet_ke_rak() -> void:
	if not tablet_terpasang:
		return
	tablet_terpasang = false
	var rack := TabletRack.pilih_untuk_kembali(tablet_asal_rak, get_tree())
	tablet_asal_rak = null
	if rack and rack.has_method("kembalikan_tablet"):
		rack.kembalikan_tablet()
