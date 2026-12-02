extends Node

const SAVE_PATH := "user://savegame.cfg"
const MAX_WARNING_DAYS := 1
const MAX_BAD_DAYS := MAX_WARNING_DAYS + 1

var menu: Array[Dish] = []
var resep_terbuka: Array[Dish] = []
var upgrades: Array[Upgrade] = []
var level_upgrade: Dictionary = {&"robot": 0}

var uang: int = 0
var hari_sekarang: int = 1
var total_bintang: int = 0
var bad_days: int = 0
var endless_mode: bool = false
var tutorial_selesai: bool = false
var ringkasan_terakhir: Dictionary = {}


func _ready() -> void:
	_muat_semua_resource()


func _muat_semua_resource() -> void:
	menu = _muat_dishes("res://resources/dishes/")
	if menu.is_empty():
		var fallback_dish := load("res://resources/dishes/nasi_goreng_neon.tres") as Dish
		if fallback_dish:
			menu.append(fallback_dish)

	resep_terbuka.clear()
	for d in menu:
		if d.harga_buka == 0:
			resep_terbuka.append(d)

	upgrades = _muat_upgrades("res://resources/upgrades/")
	if upgrades.is_empty():
		var fallback_upgrade := load("res://resources/upgrades/robot_lv1.tres") as Upgrade
		if fallback_upgrade:
			upgrades.append(fallback_upgrade)


func _muat_dishes(path: String) -> Array[Dish]:
	var hasil: Array[Dish] = []
	if not DirAccess.dir_exists_absolute(path):
		return hasil
	for f in DirAccess.get_files_at(path):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var res := load(path + f.trim_suffix(".remap")) as Dish
			if res:
				hasil.append(res)
	return hasil


func _muat_upgrades(path: String) -> Array[Upgrade]:
	var hasil: Array[Upgrade] = []
	if not DirAccess.dir_exists_absolute(path):
		return hasil
	for f in DirAccess.get_files_at(path):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			var res := load(path + f.trim_suffix(".remap")) as Upgrade
			if res:
				hasil.append(res)
	return hasil


func pilih_menu() -> Dish:
	if resep_terbuka.is_empty():
		_muat_semua_resource()
	return resep_terbuka.pick_random()


func tambah_uang(jumlah: int) -> void:
	uang += jumlah
	Events.uang_berubah.emit(uang)


func get_level_upgrade(id: StringName) -> int:
	return int(level_upgrade.get(id, 0))


func beli_upgrade(upgrade: Upgrade) -> bool:
	if upgrade == null:
		return false
	if get_level_upgrade(upgrade.id) >= upgrade.level:
		return false
	if uang < upgrade.harga:
		return false

	uang -= upgrade.harga
	level_upgrade[upgrade.id] = upgrade.level
	Events.uang_berubah.emit(uang)
	Events.upgrade_dibeli.emit(upgrade)
	simpan_game()
	return true


func catat_hasil_hari(rata_bintang: float, ada_pelanggan: bool) -> Dictionary:
	if ada_pelanggan and rata_bintang < 2.5:
		bad_days += 1
	else:
		bad_days = 0
	Events.bad_day_berubah.emit(bad_days)
	return {
		"hari": hari_sekarang,
		"rata_bintang": rata_bintang,
		"bad_days": bad_days,
	}


func lanjut_hari_berikutnya() -> void:
	hari_sekarang += 1
	simpan_game()


func reset_game() -> void:
	uang = 0
	hari_sekarang = 1
	total_bintang = 0
	bad_days = 0
	endless_mode = false
	tutorial_selesai = false
	level_upgrade = {&"robot": 0}
	ringkasan_terakhir = {}
	Events.uang_berubah.emit(uang)
	Events.bad_day_berubah.emit(bad_days)


func simpan_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "uang", uang)
	cfg.set_value("progress", "hari_sekarang", hari_sekarang)
	cfg.set_value("progress", "total_bintang", total_bintang)
	cfg.set_value("progress", "bad_days", bad_days)
	cfg.set_value("progress", "endless_mode", endless_mode)
	cfg.set_value("progress", "tutorial_selesai", tutorial_selesai)
	cfg.set_value("progress", "robot_level", get_level_upgrade(&"robot"))
	cfg.save(SAVE_PATH)


func muat_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	uang = int(cfg.get_value("progress", "uang", 0))
	hari_sekarang = int(cfg.get_value("progress", "hari_sekarang", 1))
	total_bintang = int(cfg.get_value("progress", "total_bintang", 0))
	bad_days = int(cfg.get_value("progress", "bad_days", 0))
	endless_mode = bool(cfg.get_value("progress", "endless_mode", false))
	tutorial_selesai = bool(cfg.get_value("progress", "tutorial_selesai", false))
	level_upgrade = {&"robot": int(cfg.get_value("progress", "robot_level", 0))}
	Events.uang_berubah.emit(uang)
	Events.bad_day_berubah.emit(bad_days)
	return true


func ada_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
