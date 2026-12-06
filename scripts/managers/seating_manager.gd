class_name SeatingManager
extends Node

const CUSTOMER_SCENE := preload("res://scenes/actors/Customer.tscn")
const CUSTOMER_TYPES: Array[CustomerType] = [
	preload("res://resources/customer_types/lokal.tres"),
	preload("res://resources/customer_types/lokal2.tres"),
	preload("res://resources/customer_types/preman.tres"),
]

@export var actors_container_path: NodePath
@export var spawn_point_path: NodePath
@export var door_point_path: NodePath
@export var exit_point_path: NodePath
@export var queue_slot_paths: Array[NodePath] = []

var _actors_container: Node2D
var _spawn_point: Marker2D
var _door_point: Marker2D
var _exit_point: Marker2D
var _queue_slots: Array[Marker2D] = []

var tables: Array[Table] = []
var antrean: Array[Dictionary] = [] # [{"customers": Array[Customer], "slot_idx": int}]
var _pelanggan_di_kafe: Array[Customer] = []

# Jamin tiap tipe pelanggan muncul minimal sekali per hari (termasuk Pemuda Lokal).
var _tipe_wajib: Array[CustomerType] = []
var _hari_tipe: int = -1


func _ready() -> void:
	add_to_group("seating_manager")
	randomize()
	_actors_container = get_node_or_null(actors_container_path) as Node2D
	_spawn_point = get_node_or_null(spawn_point_path) as Marker2D
	_door_point = get_node_or_null(door_point_path) as Marker2D
	_exit_point = get_node_or_null(exit_point_path) as Marker2D
	for p in queue_slot_paths:
		var m := get_node_or_null(p) as Marker2D
		if m:
			_queue_slots.append(m)

	_temukan_semua_meja()
	if not Events.meja_bersih.is_connected(_on_meja_bersih):
		Events.meja_bersih.connect(_on_meja_bersih)


func refresh_tables() -> void:
	_temukan_semua_meja()


func _temukan_semua_meja() -> void:
	tables.clear()
	for node in get_tree().get_nodes_in_group("tables"):
		if node is Table:
			tables.append(node)
	# Urutkan konsisten: meja default dulu (M1..), lalu meja hasil upgrade (lanjut).
	# Dalam tiap kelompok: baris Y lalu kolom X.
	tables.sort_custom(func(a: Table, b: Table) -> bool:
		var a_upg := a.has_meta("meja_id")
		var b_upg := b.has_meta("meja_id")
		if a_upg != b_upg:
			return not a_upg
		if absf(a.global_position.y - b.global_position.y) > 20.0:
			return a.global_position.y < b.global_position.y
		return a.global_position.x < b.global_position.x
	)
	for i in range(tables.size()):
		tables[i].set_table_number(i + 1)


func spawn_grup_pelanggan(jumlah: int = -1) -> bool:
	if _actors_container == null or _spawn_point == null or _door_point == null or _exit_point == null:
		return false

	if jumlah <= 0:
		jumlah = _pilih_ukuran_grup()

	var meja := _cari_meja_kosong(jumlah)
	if meja == null and antrean.size() >= _queue_slots.size():
		return false # Meja dan antrean penuh

	var tipe := _pilih_tipe_pelanggan()
	var grup: Array = []
	for i in range(jumlah):
		var cust := CUSTOMER_SCENE.instantiate() as Customer
		_actors_container.add_child(cust)
		cust.global_position = _spawn_point.global_position + Vector2(i * 10 - 5, 0)
		cust.setup(tipe, _door_point.global_position, _exit_point.global_position)
		cust.keluar_selesai.connect(_on_customer_keluar_selesai)
		_pelanggan_di_kafe.append(cust)
		grup.append(cust)

	if meja != null:
		meja.reservasi_dan_dudukkan(grup)
	else:
		var slot_idx := antrean.size()
		antrean.append({"customers": grup, "slot_idx": slot_idx})
		for i in range(grup.size()):
			var offset := Vector2(i * 18, 0)
			grup[i].jalan_ke_antre(_queue_slots[slot_idx].global_position + offset)
	AudioManager.play_sfx("party_arrive")
	return true


## Dipakai DayManager untuk menyusun plan grup harian.
func roll_ukuran_grup(hari: int) -> int:
	return _pilih_ukuran_grup_untuk(hari)


func _pilih_ukuran_grup() -> int:
	return _pilih_ukuran_grup_untuk(GameManager.hari_sekarang)


func _pilih_ukuran_grup_untuk(hari: int) -> int:
	var roll := randf()
	if hari <= 1:
		return 1 if roll < 0.70 else 2
	if hari == 2:
		if roll < 0.50:
			return 1
		if roll < 0.88:
			return 2
		return 3
	if roll < 0.40:
		return 1
	if roll < 0.78:
		return 2
	if roll < 0.92:
		return 3
	return 4


func _pilih_tipe_pelanggan() -> CustomerType:
	# Di awal tiap hari, siapkan satu salinan tiap tipe lalu acak urutannya.
	# Dengan begitu tiap tipe (termasuk Pemuda Lokal) pasti muncul sebelum berulang.
	if _hari_tipe != GameManager.hari_sekarang:
		_hari_tipe = GameManager.hari_sekarang
		_tipe_wajib.clear()
		for t in CUSTOMER_TYPES:
			_tipe_wajib.append(t)
		_tipe_wajib.shuffle()
	if not _tipe_wajib.is_empty():
		var tipe_wajib: CustomerType = _tipe_wajib.pop_back()
		return tipe_wajib

	var total_bobot := 0.0
	for t in CUSTOMER_TYPES:
		total_bobot += t.bobot_muncul
	var r := randf() * total_bobot
	var acc := 0.0
	for t in CUSTOMER_TYPES:
		acc += t.bobot_muncul
		if r <= acc:
			return t
	return CUSTOMER_TYPES[0]


func _cari_meja_kosong(jumlah: int) -> Table:
	var kandidat: Array[Table] = []
	for t in tables:
		if t.state == Table.State.KOSONG and t.kapasitas >= jumlah:
			kandidat.append(t)
	if kandidat.is_empty():
		return null
	return kandidat.pick_random()


func _on_meja_bersih(_table: Node) -> void:
	_proses_antrean()


func _proses_antrean() -> void:
	# Bersihkan grup antrean yang semua anggotanya sudah menyerah
	var aktif_baru: Array[Dictionary] = []
	for entry in antrean:
		var valid_custs: Array = []
		for c in entry["customers"]:
			if is_instance_valid(c) and c.state != Customer.State.LEAVING:
				valid_custs.append(c)
		if not valid_custs.is_empty():
			entry["customers"] = valid_custs
			aktif_baru.append(entry)
	antrean = aktif_baru

	if antrean.is_empty():
		return

	var i := 0
	while i < antrean.size():
		var grup: Array = antrean[i]["customers"]
		var meja := _cari_meja_kosong(grup.size())
		if meja != null:
			antrean.remove_at(i)
			meja.reservasi_dan_dudukkan(grup)
			continue
		i += 1

	# Geser posisi slot antrean yang tersisa ke depan
	for idx in range(antrean.size()):
		antrean[idx]["slot_idx"] = idx
		if idx < _queue_slots.size():
			var grup: Array = antrean[idx]["customers"]
			for j in range(grup.size()):
				var c: Customer = grup[j]
				if is_instance_valid(c) and c.state == Customer.State.QUEUING:
					c.jalan_ke_antre(_queue_slots[idx].global_position + Vector2(j * 18, 0))


func _on_customer_keluar_selesai(customer: Customer) -> void:
	_pelanggan_di_kafe.erase(customer)


func jumlah_pelanggan_aktif() -> int:
	var count := 0
	for c in _pelanggan_di_kafe:
		if is_instance_valid(c):
			count += 1
	return count


func bersihkan_antrean_saat_tutup() -> void:
	# Pelanggan di antrean yang belum duduk tetap diselesaikan secara natural jika meja kosong,
	# atau tunggu sampai mereka duduk / menyerah.
	pass
