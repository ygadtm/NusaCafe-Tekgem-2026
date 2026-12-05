extends Node

const SETTINGS_PATH := "user://settings.cfg"
const SFX_POOL_SIZE := 8
const BGM_VOLUME_DB := -8.0

const BGM_PATHS := {
	"menu": "res://assets/audio/music/bgm_main_menu.mp3",
	"gameplay": "res://assets/audio/music/bgm_gameplay.mp3",
}

const SFX_PATHS := {
	"party_arrive": ["res://assets/audio/sfx/sfx_party_arrive_1_snd.mp3"],
	"seat_people": ["res://assets/audio/sfx/sfx_seat_people_snd.mp3"],
	"tablet_pickup": [
		"res://assets/audio/sfx/sfx_get_drinks_1_snd.mp3",
		"res://assets/audio/sfx/sfx_get_drinks_2_snd.mp3",
	],
	"tablet_drop": ["res://assets/audio/sfx/sfx_menu_down_2.mp3"],
	"order_placed": [
		"res://assets/audio/sfx/sfx_pencil_write_2.mp3",
		"res://assets/audio/sfx/sfx_deliver_order_1_snd.mp3",
		"res://assets/audio/sfx/sfx_deliver_order_2_snd.mp3",
	],
	"food_ready": [
		"res://assets/audio/sfx/sfx_food_ready_1_snd.mp3",
		"res://assets/audio/sfx/sfx_food_ready_2_snd.mp3",
	],
	"pickup_food": ["res://assets/audio/sfx/sfx_pickup_food_1_snd.mp3"],
	"deliver_food": [
		"res://assets/audio/sfx/sfx_deliver_food_1_snd.mp3",
		"res://assets/audio/sfx/sfx_deliver_food_2_snd.mp3",
	],
	"make_drink": [
		"res://assets/audio/sfx/sfx_get_drinks_1_snd.mp3",
		"res://assets/audio/sfx/sfx_get_drinks_2_snd.mp3",
		"res://assets/audio/sfx/sfx_get_drinks_3_snd.mp3",
	],
	"deliver_drink": [
		"res://assets/audio/sfx/sfx_dropoff_drinks_1_snd.mp3",
		"res://assets/audio/sfx/sfx_dropoff_drinks_2_snd.mp3",
	],
	"done_eating": [
		"res://assets/audio/sfx/sfx_done_eating_1_snd.mp3",
		"res://assets/audio/sfx/sfx_done_eating_2_snd.mp3",
	],
	"collect_pay": ["res://assets/audio/sfx/sfx_bring_check_1_snd.mp3"],
	"gain_star": ["res://assets/audio/sfx/sfx_gain_heart_1.mp3"],
	"lose_star": ["res://assets/audio/sfx/sfx_lose_heart_1.mp3"],
	"clear_dishes": [
		"res://assets/audio/sfx/sfx_clear_dishes_1_snd.mp3",
		"res://assets/audio/sfx/sfx_clear_dishes_3_snd.mp3",
	],
	"dish_dropoff": [
		"res://assets/audio/sfx/sfx_dish_dropoff_1_snd.mp3",
		"res://assets/audio/sfx/sfx_dish_dropoff_2_snd.mp3",
	],
	"upgrade_buy": ["res://assets/audio/sfx/sfx_build_rest.mp3"],
	"day_start": ["res://assets/audio/sfx/sfx_diner.mp3"],
	"day_end": ["res://assets/audio/sfx/sfx_success_menu.wav"],
	"demo_win": ["res://assets/audio/sfx/sfx_goddess.mp3"],
	"ui_hover": [
		"res://assets/audio/sfx/sfx_rollover_1.mp3",
		"res://assets/audio/sfx/sfx_rollover_2.mp3",
		"res://assets/audio/sfx/sfx_rollover_3.mp3",
	],
	"ui_click": ["res://assets/audio/sfx/sfx_menu_down_2.mp3"],
}

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _current_bgm_key: String = ""

var _bgm_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_saved_volume()
	_setup_players()
	_preload_streams()
	_connect_game_events()
	_hook_existing_buttons(get_tree().root)
	get_tree().node_added.connect(_on_node_added)


func _apply_saved_volume() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	var volume := float(config.get_value("audio", "volume", 80.0))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001) / 100.0))


func _setup_players() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.bus = &"Master"
	_bgm_player.volume_db = BGM_VOLUME_DB
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = &"Master"
		add_child(player)
		_sfx_pool.append(player)


func _preload_streams() -> void:
	for key: String in BGM_PATHS:
		var path: String = BGM_PATHS[key]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream is AudioStreamMP3:
				(stream as AudioStreamMP3).loop = true
			if stream:
				_bgm_cache[key] = stream

	for key: String in SFX_PATHS:
		var variants: Array[AudioStream] = []
		for path: String in SFX_PATHS[key]:
			if ResourceLoader.exists(path):
				var stream := load(path) as AudioStream
				if stream:
					variants.append(stream)
		if not variants.is_empty():
			_sfx_cache[key] = variants


func _connect_game_events() -> void:
	Events.pelanggan_duduk.connect(func(_c, _t, _s): play_sfx("seat_people"))
	Events.tablet_diantar.connect(func(_t): play_sfx("tablet_drop"))
	Events.pesanan_dibuat.connect(func(_o): play_sfx("order_placed"))
	Events.makanan_siap.connect(func(_o): play_sfx("food_ready"))
	Events.makanan_diantar.connect(func(order):
		if order != null and order.dish != null and order.dish.is_minuman:
			play_sfx("deliver_drink")
		else:
			play_sfx("deliver_food")
	)
	Events.bintang_diterima.connect(func(bintang: int, _bayaran: int, _terlambat: bool):
		play_sfx("collect_pay")
		play_sfx("gain_star" if bintang >= 3 else "lose_star")
	)
	Events.pelanggan_menyerah.connect(func(_c): play_sfx("lose_star"))
	Events.meja_bersih.connect(func(_t): play_sfx("clear_dishes"))
	Events.upgrade_dibeli.connect(func(_u): play_sfx("upgrade_buy"))
	Events.resep_dibuka.connect(func(_d): play_sfx("upgrade_buy"))
	Events.hari_mulai.connect(func(_h): play_sfx("day_start"))
	Events.hari_selesai.connect(func(_r): play_sfx("day_end", 0.0))
	Events.demo_selesai.connect(func(): play_sfx("demo_win"))
	Events.game_over.connect(func(): play_sfx("lose_star"))


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)


func _hook_existing_buttons(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)
	for child in node.get_children():
		_hook_existing_buttons(child)


func _hook_button(btn: BaseButton) -> void:
	if btn.has_meta("audio_hooked"):
		return
	btn.set_meta("audio_hooked", true)
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			play_sfx("ui_hover", 0.03, -8.0)
	)
	btn.pressed.connect(func():
		play_sfx("ui_click", 0.02, -4.0)
	)


func play_bgm(key: String) -> void:
	if not _bgm_cache.has(key):
		return
	if _current_bgm_key == key and _bgm_player.playing:
		return
	_current_bgm_key = key
	_bgm_player.stream = _bgm_cache[key]
	if _bgm_player.stream is AudioStreamMP3:
		(_bgm_player.stream as AudioStreamMP3).loop = true
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm_key = ""
	if _bgm_player:
		_bgm_player.stop()


func play_sfx(key: String, pitch_jitter := 0.04, volume_offset_db := 0.0) -> void:
	if not _sfx_cache.has(key) or _sfx_pool.is_empty():
		return
	var variants: Array = _sfx_cache[key]
	if variants.is_empty():
		return
	var stream: AudioStream = variants.pick_random()
	var player := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = volume_offset_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()
