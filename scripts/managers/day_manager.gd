class_name DayManager
extends Node

const SPAWN_INTERVAL_PER_HARI: Array[float] = [20.0, 17.5, 15.5, 13.5, 12.0]
# Harga dasar dish (JANGAN pakai harga setelah upgrade) untuk hitung target.
const HARGA_BASE := 35000

@export var durasi_hari: float = 90.0
@export var target_hari_demo: int = 5
@export var spawn_timer_path: NodePath
@export var day_timer_path: NodePath
@export var seating_manager_path: NodePath

var _spawn_timer: Timer
var _day_timer: Timer
var _seating_manager: SeatingManager

var hari_aktif: bool = false
var menunggu_tutup: bool = false
var pelanggan_dilayani: int = 0
var pelanggan_menyerah: int = 0
var pendapatan_hari: int = 0
var daftar_bintang: Array[int] = []
var target_harian: int = 0
var _plan_grup: Array[int] = []


func _ready() -> void:
	add_to_group("day_manager")
	_spawn_timer = get_node_or_null(spawn_timer_path) as Timer
	_day_timer = get_node_or_null(day_timer_path) as Timer
	_seating_manager = get_node_or_null(seating_manager_path) as SeatingManager

	if _spawn_timer and not _spawn_timer.timeout.is_connected(_on_spawn_timeout):
		_spawn_timer.timeout.connect(_on_spawn_timeout)
	if _day_timer and not _day_timer.timeout.is_connected(_on_day_timeout):
		_day_timer.timeout.connect(_on_day_timeout)

	if not Events.bintang_diterima.is_connected(_on_bintang_diterima):
		Events.bintang_diterima.connect(_on_bintang_diterima)
	if not Events.pelanggan_menyerah.is_connected(_on_pelanggan_menyerah):
		Events.pelanggan_menyerah.connect(_on_pelanggan_menyerah)


func hitung_interval_spawn(hari: int) -> float:
	var idx := maxi(hari, 1) - 1
	var interval := 0.0
	if idx < SPAWN_INTERVAL_PER_HARI.size():
		interval = SPAWN_INTERVAL_PER_HARI[idx]
	else:
		var ekstra_hari := idx - (SPAWN_INTERVAL_PER_HARI.size() - 1)
		interval = maxf(8.5, SPAWN_INTERVAL_PER_HARI.back() - float(ekstra_hari) * 1.0)
	# Endless (opsional): floor interval turun pelan setelah hari 10.
	if hari > 10:
		interval = minf(interval, maxf(6.5, 8.5 - 0.15 * float(hari - 10)))
	return interval


## Jumlah grup yang dijadwalkan hari ini: 1 + int(durasi_hari / interval_spawn).
func jumlah_grup_hari(hari: int) -> int:
	return 1 + int(durasi_hari / hitung_interval_spawn(hari))


## Pre-roll plan ukuran grup memakai RNG pelanggan hari itu.
func _susun_plan_grup(hari: int) -> void:
	_plan_grup.clear()
	if _seating_manager == null:
		return
	var jumlah := jumlah_grup_hari(hari)
	for i in range(jumlah):
		_plan_grup.append(_seating_manager.roll_ukuran_grup(hari))


func _hitung_target_harian() -> int:
	var total_serving := 0
	for size in _plan_grup:
		total_serving += size
	var potensi := total_serving * HARGA_BASE
	var persen := clampf(0.45 + 0.01 * float(GameManager.hari_sekarang - 1), 0.45, 0.65)
	return int(potensi * persen)


func _rata_bintang() -> float:
	if daftar_bintang.is_empty():
		return 0.0
	var jumlah := 0
	for b in daftar_bintang:
		jumlah += b
	return float(jumlah) / float(daftar_bintang.size())


func _emit_rata_bintang() -> void:
	Events.rata_bintang_berubah.emit(_rata_bintang(), daftar_bintang.size())


func _emit_pendapatan() -> void:
	Events.pendapatan_harian_berubah.emit(pendapatan_hari, target_harian)


func mulai_hari() -> void:
	hari_aktif = true
	menunggu_tutup = false
	pelanggan_dilayani = 0
	pelanggan_menyerah = 0
	pendapatan_hari = 0
	daftar_bintang.clear()

	# Susun rencana grup & target harian dari RNG pelanggan hari ini.
	_susun_plan_grup(GameManager.hari_sekarang)
	target_harian = _hitung_target_harian()

	if _day_timer:
		_day_timer.one_shot = true
		_day_timer.wait_time = durasi_hari
		_day_timer.start()

	if _spawn_timer:
		var interval := hitung_interval_spawn(GameManager.hari_sekarang)
		_spawn_timer.one_shot = false
		_spawn_timer.wait_time = interval
		_spawn_timer.start()

	Events.hari_mulai.emit(GameManager.hari_sekarang)
	Events.hari_progress_berubah.emit(1.0)
	_emit_pendapatan()
	_emit_rata_bintang()

	# Hari awal mulai lebih santai namun pelanggan pertama tetap datang cukup cepat
	var delay_awal := clampf(2.5 - float(GameManager.hari_sekarang - 1) * 0.2, 1.5, 2.5)
	get_tree().create_timer(delay_awal, false).timeout.connect(func():
		if hari_aktif and not menunggu_tutup:
			_coba_spawn_dari_plan()
	)


func _process(_delta: float) -> void:
	if not hari_aktif:
		return
	if _day_timer and not _day_timer.is_stopped():
		var remaining := clampf(_day_timer.time_left / maxf(durasi_hari, 1.0), 0.0, 1.0)
		Events.hari_progress_berubah.emit(remaining)
	elif menunggu_tutup:
		Events.hari_progress_berubah.emit(0.0)
		if _seating_manager and _seating_manager.jumlah_pelanggan_aktif() == 0:
			_akhiri_hari()


func _on_spawn_timeout() -> void:
	if hari_aktif and not menunggu_tutup:
		_coba_spawn_dari_plan()


## Coba spawn grup terdepan dari plan. Bila meja/antrean penuh, grup TIDAK dibuang
## dan akan dicoba lagi pada tick berikutnya.
func _coba_spawn_dari_plan() -> bool:
	if _seating_manager == null:
		return false
	if _plan_grup.is_empty():
		return false
	var jumlah := _plan_grup[0]
	if _seating_manager.spawn_grup_pelanggan(jumlah):
		_plan_grup.remove_at(0)
		return true
	return false


func _on_day_timeout() -> void:
	if not hari_aktif:
		return
	menunggu_tutup = true
	if _spawn_timer:
		_spawn_timer.stop()
	Events.toast_tampil.emit("Kafe hampir tutup! Selesaikan pelanggan tersisa.", Color("ffd94d"))
	if _seating_manager and _seating_manager.jumlah_pelanggan_aktif() == 0:
		_akhiri_hari()


func _on_bintang_diterima(bintang: int, bayaran: int, _terlambat: bool) -> void:
	if not hari_aktif:
		return
	pelanggan_dilayani += 1
	pendapatan_hari += bayaran
	daftar_bintang.append(bintang)
	GameManager.total_bintang += bintang
	_emit_pendapatan()
	_emit_rata_bintang()


func _on_pelanggan_menyerah(_customer: Node) -> void:
	if not hari_aktif:
		return
	pelanggan_menyerah += 1
	daftar_bintang.append(1)
	GameManager.total_bintang += 1
	_emit_rata_bintang()


func _akhiri_hari() -> void:
	if not hari_aktif:
		return
	hari_aktif = false
	menunggu_tutup = false
	if _spawn_timer:
		_spawn_timer.stop()
	if _day_timer:
		_day_timer.stop()

	var rata_bintang := 5.0 if daftar_bintang.is_empty() else _rata_bintang()
	var lolos := pendapatan_hari >= target_harian

	var hasil := GameManager.catat_hasil_hari(rata_bintang, not daftar_bintang.is_empty(), pendapatan_hari, target_harian)
	var ringkasan := {
		"hari": hasil["hari"],
		"pelanggan_dilayani": pelanggan_dilayani,
		"pelanggan_menyerah": pelanggan_menyerah,
		"pendapatan": pendapatan_hari,
		"target": target_harian,
		"lolos": lolos,
		"rata_bintang": rata_bintang,
		"bad_days": hasil["bad_days"],
		"uang_total": GameManager.uang,
		"total_bintang": GameManager.total_bintang,
	}
	GameManager.ringkasan_terakhir = ringkasan
	GameManager.simpan_game()

	if GameManager.bad_days >= GameManager.MAX_BAD_DAYS:
		Events.game_over.emit()
	elif GameManager.hari_sekarang >= target_hari_demo and not GameManager.endless_mode:
		Events.demo_selesai.emit()
	else:
		Events.hari_selesai.emit(ringkasan)
