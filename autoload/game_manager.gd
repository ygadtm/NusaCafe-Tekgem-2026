extends Node

const SAVE_PATH := "user://savegame.cfg"
const MAX_WARNING_DAYS := 1
const MAX_BAD_DAYS := MAX_WARNING_DAYS + 1

# Semua id upgrade yang dilacak (generalisasi simpan/muat).
const UPGRADE_IDS: Array[StringName] = [
	&"robot", &"robot_speed", &"player_speed", &"cook_speed", &"menu_price",
	&"meja2", &"meja4", &"rak_tablet",
]

var menu: Array[Dish] = []
var resep_terbuka: Array[Dish] = []
var upgrades: Array[Upgrade] = []
var level_upgrade: Dictionary = {}

var uang: int = 0
var hari_sekarang: int = 1
var total_bintang: int = 0
var bad_days: int = 0
var endless_mode: bool = false
var tutorial_selesai: bool = false
var ringkasan_terakhir: Dictionary = {}
## True bila game dijalankan dengan argumen --booth (mode pameran).
var mode_pameran: bool = false


func _ready() -> void:
	# Deteksi mode pameran dari argumen command line --booth.
	mode_pameran = "--booth" in OS.get_cmdline_args() or "--booth" in OS.get_cmdline_user_args()
	if level_upgrade.is_empty():
		level_upgrade = _level_upgrade_default()
	_muat_semua_resource()


func _muat_semua_resource() -> void:
	menu = _muat_dishes("res://resources/dishes/")
	if menu.is_empty():
		var fallback_dish := load("res://resources/dishes/nasi_goreng_neon.tres") as Dish
		if fallback_dish:
			menu.append(fallback_dish)

	menu.sort_custom(func(a: Dish, b: Dish) -> bool:
		if a.harga_buka != b.harga_buka:
			return a.harga_buka < b.harga_buka
		if a.harga != b.harga:
			return a.harga < b.harga
		return a.nama < b.nama
	)
	_reset_resep_terbuka()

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


func _reset_resep_terbuka() -> void:
	resep_terbuka.clear()
	for d in menu:
		if d.harga_buka <= 0:
			resep_terbuka.append(d)


func is_resep_terbuka(dish: Dish) -> bool:
	return dish != null and (dish.harga_buka <= 0 or resep_terbuka.has(dish))


func bisa_beli_resep(dish: Dish) -> bool:
	if dish == null or is_resep_terbuka(dish):
		return false
	if uang < dish.harga_buka or total_bintang < dish.butuh_bintang:
		return false
	return true


func beli_resep(dish: Dish) -> bool:
	if not bisa_beli_resep(dish):
		return false
	uang -= dish.harga_buka
	resep_terbuka.append(dish)
	Events.uang_berubah.emit(uang)
	Events.resep_dibuka.emit(dish)
	simpan_game()
	return true


func tambah_uang(jumlah: int) -> void:
	uang += jumlah
	Events.uang_berubah.emit(uang)


func _level_upgrade_default() -> Dictionary:
	var hasil: Dictionary = {}
	for id in UPGRADE_IDS:
		hasil[id] = 0
	return hasil


func get_level_upgrade(id: StringName) -> int:
	return int(level_upgrade.get(id, 0))


## Bonus harga menu dari upgrade (1.0 base, +5% per level menu_price).
func faktor_harga_menu() -> float:
	return 1.0 + 0.05 * float(get_level_upgrade(&"menu_price"))


## Pengali waktu masak dari upgrade (turun 5% per level cook_speed, minimal 0.5).
func faktor_waktu_masak() -> float:
	return clampf(1.0 - 0.05 * float(get_level_upgrade(&"cook_speed")), 0.5, 1.0)


func bisa_beli_upgrade(upgrade: Upgrade) -> bool:
	if upgrade == null:
		return false
	# Beli berurutan: level sebelumnya harus sudah dimiliki.
	if get_level_upgrade(upgrade.id) != upgrade.level - 1:
		return false
	# Kecepatan robot hanya bisa dibeli setelah robot dimiliki.
	if upgrade.id == &"robot_speed" and get_level_upgrade(&"robot") < 1:
		return false
	# Upgrade dengan syarat hari baru terbuka setelah hari tersebut selesai.
	if upgrade.butuh_hari > 0 and hari_sekarang < upgrade.butuh_hari:
		return false
	if uang < upgrade.harga:
		return false
	return true


func beli_upgrade(upgrade: Upgrade) -> bool:
	if not bisa_beli_upgrade(upgrade):
		return false

	uang -= upgrade.harga
	level_upgrade[upgrade.id] = upgrade.level
	Events.uang_berubah.emit(uang)
	Events.upgrade_dibeli.emit(upgrade)
	simpan_game()
	return true


## Satu-satunya kondisi kalah adalah target pendapatan harian tidak tercapai.
## Hari bagus TIDAK menghapus warning (bad_days tidak di-reset).
func catat_hasil_hari(rata_bintang: float, _ada_pelanggan: bool, pendapatan: int = 0, target: int = 0) -> Dictionary:
	if pendapatan < target:
		bad_days += 1
	Events.bad_day_berubah.emit(bad_days)
	return {
		"hari": hari_sekarang,
		"rata_bintang": rata_bintang,
		"bad_days": bad_days,
		"pendapatan": pendapatan,
		"target": target,
		"lolos": pendapatan >= target,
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
	level_upgrade = _level_upgrade_default()
	_reset_resep_terbuka()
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
	var unlocked_ids: Array[String] = []
	for d in resep_terbuka:
		if d:
			unlocked_ids.append(String(d.id))
	cfg.set_value("progress", "resep_terbuka", unlocked_ids)
	# Simpan SEMUA level upgrade (generalisasi, bukan hanya robot).
	for id in level_upgrade.keys():
		cfg.set_value("level_upgrade", String(id), int(level_upgrade[id]))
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

	_reset_resep_terbuka()
	var saved_recipes: Array = cfg.get_value("progress", "resep_terbuka", [])
	for raw_id in saved_recipes:
		var dish_id := StringName(str(raw_id))
		for d in menu:
			if d.id == dish_id and not resep_terbuka.has(d):
				resep_terbuka.append(d)

	level_upgrade = _level_upgrade_default()
	if cfg.has_section("level_upgrade"):
		for key in cfg.get_section_keys("level_upgrade"):
			level_upgrade[StringName(key)] = int(cfg.get_value("level_upgrade", key, 0))
	# Kompatibilitas save lama (hanya menyimpan robot_level).
	if cfg.has_section_key("progress", "robot_level"):
		level_upgrade[&"robot"] = int(cfg.get_value("progress", "robot_level", 0))

	Events.uang_berubah.emit(uang)
	Events.bad_day_berubah.emit(bad_days)
	return true


func ada_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
