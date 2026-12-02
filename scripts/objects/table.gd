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
const ORDER_GRACE_TIME := -15.0
const PAY_ICON_TEX := preload("res://assets/ui/pay_icon.png")
const CLOCK_TEX := preload("res://assets/items/Clock.png")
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

var state: State = State.KOSONG
var kapasitas: int = 0
var pelanggan_aktif: Array = []
var _pelanggan_tiba: int = 0
var tablet_terpasang: bool = false
var pesanan_aktif: Order = null
var sisa_waktu: float = 0.0
var _sub_timer: float = 0.0

var tagihan_akhir: int = 0
var bintang_akhir: int = 5
var terlambat_akhir: bool = false
var diklaim_robot: bool = false

var _pay_icon: Sprite2D
var _table_badge: Label
var _wait_indicator: Node2D
var _wait_clock: Sprite2D
var _wait_bar: ProgressBar
var _wait_bar_fill: StyleBoxFlat


func _ready() -> void:
	add_to_group("tables")
	kapasitas = seats_container.get_child_count()
	_setup_visual_helpers()
	_reset_visual()


func _setup_visual_helpers() -> void:
	_pay_icon = Sprite2D.new()
	_pay_icon.name = "PayIcon"
	_pay_icon.texture = PAY_ICON_TEX
	_pay_icon.position = Vector2(160, 44)
	_pay_icon.scale = Vector2(1.25, 1.25)
	_pay_icon.z_index = 4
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

	_wait_indicator = Node2D.new()
	_wait_indicator.name = "WaitIndicator"
	_wait_indicator.position = Vector2(160, 32)
	_wait_indicator.z_index = 4
	_wait_indicator.visible = false
	add_child(_wait_indicator)

	_wait_clock = Sprite2D.new()
	_wait_clock.texture = CLOCK_TEX
	_wait_clock.hframes = 5
	_wait_clock.position = Vector2(-18, 0)
	_wait_clock.scale = Vector2(0.48, 0.48)
	_wait_indicator.add_child(_wait_clock)

	_wait_bar = ProgressBar.new()
	_wait_bar.position = Vector2(-6, -4)
	_wait_bar.size = Vector2(36, 8)
	_wait_bar.max_value = 1.0
	_wait_bar.value = 1.0
	_wait_bar.show_percentage = false
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.07, 0.08, 0.15, 0.9)
	bg_sb.set_border_width_all(1)
	bg_sb.border_color = Color(0.3, 0.94, 0.9, 0.7)
	_wait_bar_fill = StyleBoxFlat.new()
	_wait_bar_fill.bg_color = Color("4df0e6")
	_wait_bar.add_theme_stylebox_override("background", bg_sb)
	_wait_bar.add_theme_stylebox_override("fill", _wait_bar_fill)
	_wait_indicator.add_child(_wait_bar)


func set_table_number(num: int) -> void:
	table_number = num
	if _table_badge:
		_table_badge.text = "M%d" % table_number


func get_stand_position() -> Vector2:
	return stand_point.global_position


func _reset_visual() -> void:
	if dirty_icon:
		dirty_icon.visible = false
	if tablet_spot:
		tablet_spot.visible = false
	if holo_anim:
		holo_anim.visible = false
		holo_anim.stop()
	if request_bub:
		request_bub.visible = false
		request_bub.stop()
	if holo_clock:
		holo_clock.visible = false
		holo_clock.frame = 0
	if _pay_icon:
		_pay_icon.visible = false
	if _wait_indicator:
		_wait_indicator.visible = false
	if plates_container:
		plates_container.visible = true
		for piring in plates_container.get_children():
			piring.visible = false


func _process(delta: float) -> void:
	match state:
		State.MENUNGGU_TABLET:
			sisa_waktu -= delta
			_update_jam_holo(sisa_waktu / maxf(waktu_sabar_maks, 1.0))
			if sisa_waktu <= 0.0:
				_pelanggan_menyerah()
		State.MEMILIH_MENU:
			_sub_timer -= delta
			if _sub_timer <= 0.0:
				_kirim_pesanan_otomatis()
		State.MENUNGGU_MAKANAN:
			if pesanan_aktif != null:
				_update_jam_holo(maxf(pesanan_aktif.time_left, 0.0) / Order.SERVICE_TIME)
		State.MAKAN:
			_sub_timer -= delta
			var ratio := clampf(_sub_timer / EAT_DURATION, 0.0, 1.0)
			var piring_list := plates_container.get_children()
			var frame_idx := 0 if ratio > 0.6 else (1 if ratio > 0.25 else 2)
			for i in mini(pelanggan_aktif.size(), piring_list.size()):
				piring_list[i].frame = frame_idx
			if _sub_timer <= 0.0:
				_selesai_makan()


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
	if _wait_clock:
		_wait_clock.frame = frame_idx
	if _wait_bar and _wait_bar_fill:
		_wait_bar.value = clampf(rasio, 0.0, 1.0)
		if rasio > 0.50:
			_wait_bar_fill.bg_color = Color("4df0e6")
		elif rasio > 0.25:
			_wait_bar_fill.bg_color = Color("ffd94d")
		else:
			_wait_bar_fill.bg_color = Color("ff5d7a")


func diklik(player: Node) -> void:
	if player and player.has_method("pergi_ke"):
		player.pergi_ke(get_stand_position(), func(): _aksi_pemain(player))


func _aksi_pemain(player: Node) -> void:
	match state:
		State.MENUNGGU_TABLET:
			if player.membawa is String and player.membawa == "tablet":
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
			else:
				Events.toast_tampil.emit("Ambil makanan siap saji di Konter!", Color("ffd94d"))
		State.SIAP_BAYAR:
			if player.membawa == null:
				_ambil_bayaran()
			else:
				Events.toast_tampil.emit("Kosongkan tangan untuk mengambil bayaran!", Color("ffd94d"))
		State.KOTOR:
			if player.membawa == null:
				_bersihkan_meja()
			else:
				Events.toast_tampil.emit("Kosongkan tangan untuk membersihkan meja!", Color("ffd94d"))


func reservasi_dan_dudukkan(grup_pelanggan: Array) -> void:
	if state != State.KOSONG:
		return
	pelanggan_aktif = grup_pelanggan.duplicate()
	_pelanggan_tiba = 0
	tablet_terpasang = false
	pesanan_aktif = null
	diklaim_robot = false
	tagihan_akhir = 0
	state = State.RESERVED

	var min_sabar := 35.0
	for p in pelanggan_aktif:
		if p and "kesabaran" in p:
			min_sabar = minf(min_sabar, float(p.kesabaran))
	waktu_sabar_maks = min_sabar

	var kursi_list := seats_container.get_children()
	for i in range(mini(pelanggan_aktif.size(), kursi_list.size())):
		var cust = pelanggan_aktif[i]
		if cust and cust.has_method("jalan_ke_kursi"):
			cust.jalan_ke_kursi(get_stand_position(), kursi_list[i].global_position, self, i)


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
			holo_clock.visible = true
			_update_jam_holo(1.0)


func _terima_tablet() -> void:
	tablet_terpasang = true
	if request_bub:
		request_bub.visible = false
		request_bub.stop()
	if holo_clock:
		holo_clock.visible = false
	if tablet_spot:
		tablet_spot.visible = true
	if holo_anim:
		holo_anim.visible = true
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
	order.cook_time_total = dish.waktu_masak
	order.time_left = Order.SERVICE_TIME
	pesanan_aktif = order

	state = State.MENUNGGU_MAKANAN
	if pelanggan_aktif.size() > 0 and is_instance_valid(pelanggan_aktif[0]):
		pelanggan_aktif[0].tampilkan_pesanan(dish.nama)
	if _wait_indicator:
		_wait_indicator.visible = true
	_update_jam_holo(1.0)

	Events.pesanan_dibuat.emit(order)


func _sajikan_makanan(order: Order) -> void:
	if state != State.MENUNGGU_MAKANAN:
		return
	bintang_akhir = order.hitung_bintang()
	terlambat_akhir = order.is_terlambat()
	var pengali_bayar := 1.0
	if pelanggan_aktif.size() > 0 and is_instance_valid(pelanggan_aktif[0]) and pelanggan_aktif[0].customer_type:
		pengali_bayar = pelanggan_aktif[0].customer_type.pengali_bayar
	var multiplier := (0.85 if terlambat_akhir else 1.0) * pengali_bayar
	tagihan_akhir = int(round(order.dish.harga * order.servings * multiplier))

	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.sembunyikan_pesanan()
	if _wait_indicator:
		_wait_indicator.visible = false
	if holo_clock:
		holo_clock.visible = false
	if request_bub:
		request_bub.visible = false

	state = State.MAKAN
	_sub_timer = EAT_DURATION
	plates_container.visible = true
	var piring_list := plates_container.get_children()
	for i in range(mini(pelanggan_aktif.size(), piring_list.size())):
		piring_list[i].visible = true
		piring_list[i].frame = 0

	pesanan_aktif = null
	Events.makanan_diantar.emit(order)


func _selesai_makan() -> void:
	state = State.SIAP_BAYAR
	if _pay_icon:
		_pay_icon.visible = true
	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.tampilkan_siap_bayar(true)
	AudioManager.play_sfx("done_eating")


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
	if _wait_indicator:
		_wait_indicator.visible = false
	if tablet_spot:
		tablet_spot.visible = false
	if holo_anim:
		holo_anim.visible = false
		holo_anim.stop()

	var piring_list := plates_container.get_children()
	for i in range(mini(pelanggan_aktif.size(), piring_list.size())):
		piring_list[i].visible = true
		piring_list[i].frame = 3 # Piring kotor / sisa makan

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
	_kembalikan_tablet_ke_rak()
	state = State.KOSONG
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

	_kembalikan_tablet_ke_rak()
	for p in pelanggan_aktif:
		if is_instance_valid(p):
			p.menyerah()
	pelanggan_aktif.clear()
	tagihan_akhir = 0
	state = State.KOSONG
	diklaim_robot = false
	_reset_visual()
	Events.meja_bersih.emit(self)


func _kembalikan_tablet_ke_rak() -> void:
	if not tablet_terpasang:
		return
	tablet_terpasang = false
	var rack := get_tree().get_first_node_in_group("tablet_rack")
	if rack and rack.has_method("kembalikan_tablet"):
		rack.kembalikan_tablet()
