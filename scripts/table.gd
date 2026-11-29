class_name Table
extends Node2D

enum State { KOSONG, MENUNGGU_TABLET, MEMILIH_MENU, MENUNGGU_MAKANAN, MAKAN, KOTOR }

@export var waktu_sabar_maks: float = 25.0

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
var sisa_waktu: float = 0.0
var total_tagihan: int = 0

func _ready() -> void:
	kapasitas = seats_container.get_child_count()
	_reset_visual()

func _reset_visual() -> void:
	dirty_icon.visible = false
	tablet_spot.visible = false
	holo_anim.stop()
	request_bub.visible = false
	for piring in plates_container.get_children():
		piring.visible = false

func _process(delta: float) -> void:
	if state == State.MENUNGGU_TABLET or state == State.MENUNGGU_MAKANAN:
		sisa_waktu -= delta
		_update_jam_holo()
		if sisa_waktu <= 0.0:
			_pelanggan_kabur()

func _update_jam_holo() -> void:
	var rasio := sisa_waktu / waktu_sabar_maks
	if rasio > 0.75:
		holo_clock.frame = 0 # Penuh Cyan
	elif rasio > 0.50:
		holo_clock.frame = 1 # 3/4 Cyan
	elif rasio > 0.25:
		holo_clock.frame = 2 # 1/2 Kuning
	else:
		holo_clock.frame = 3 # 1/4 Merah

# --- DIPANGGIL OLEH CLICKMANAGER SAAT MEJA DIKLIK ---
func diklik(player) -> void:
	player.pergi_ke(stand_point.global_position, func(): _aksi_pemain(player))

func _aksi_pemain(player) -> void:
	match state:
		State.MENUNGGU_TABLET:
			# MC membawa tablet -> taruh tablet & langsung nyalakan holo menu
			if player.membawa is String and player.membawa == "tablet":
				player.taruh_benda()
				_terima_tablet()
				
		State.MENUNGGU_MAKANAN:
			# MC membawa pesanan ("nasi_goreng_neon") -> sajikan ke piring
			if player.membawa is String and player.membawa == "nasi_goreng_neon":
				player.taruh_benda()
				_sajikan_makanan()
				
		State.KOTOR:
			# Tangan kosong -> ambil bayaran & bersihkan meja
			if player.membawa == null:
				_bersihkan_meja()

# --- ALUR GAMEPLAY MEJA ---
func dudukkan_pelanggan(grup_pelanggan: Array) -> void:
	pelanggan_aktif = grup_pelanggan
	var kursi_list := seats_container.get_children()
	for i in range(min(grup_pelanggan.size(), kursi_list.size())):
		grup_pelanggan[i].duduk_di(kursi_list[i].global_position)
	
	state = State.MENUNGGU_TABLET
	sisa_waktu = waktu_sabar_maks
	request_bub.visible = true
	request_bub.play("default")

func _terima_tablet() -> void:
	request_bub.visible = false
	request_bub.stop()
	
	# Nyalakan hologram menu di tengah meja
	tablet_spot.visible = true
	holo_anim.visible = true
	holo_anim.play("default")
	
	state = State.MEMILIH_MENU
	# Pelanggan melihat menu holo selama 3 detik sebelum kirim pesanan ke dapur
	await get_tree().create_timer(3.0).timeout
	if state == State.MEMILIH_MENU:
		_kirim_pesanan_otomatis()

func _kirim_pesanan_otomatis() -> void:
	state = State.MENUNGGU_MAKANAN
	sisa_waktu = waktu_sabar_maks
	total_tagihan = pelanggan_aktif.size() * 25 # Contoh harga 1 porsi Nasi Goreng Neon
	# Kirim sinyal pesanan ke dapur (jumlah porsi sesuai jumlah pelanggan di meja)
	Events.pesanan_masuk.emit(self, "nasi_goreng_neon", pelanggan_aktif.size())

func _sajikan_makanan() -> void:
	state = State.MAKAN
	var piring_list := plates_container.get_children()
	for i in range(pelanggan_aktif.size()):
		piring_list[i].visible = true
		piring_list[i].frame = 0 # Piring penuh Nasi Goreng Neon
	
	# Simulasi makan selama 5 detik
	await get_tree().create_timer(5.0).timeout
	_selesai_makan()

func _selesai_makan() -> void:
	state = State.KOTOR
	var piring_list := plates_container.get_children()
	for i in range(pelanggan_aktif.size()):
		piring_list[i].frame = 2 # Piring kotor / sisa makan (sesuaikan index frame piringmu)
	
	dirty_icon.visible = true
	for p in pelanggan_aktif:
		p.keluar_kafe()
	pelanggan_aktif.clear()

func _bersihkan_meja() -> void:
	Events.tambah_uang.emit(total_tagihan)
	total_tagihan = 0
	state = State.KOSONG
	_reset_visual()
	Events.meja_kosong.emit(self)

func _pelanggan_kabur() -> void:
	state = State.KOSONG
	_reset_visual()
	for p in pelanggan_aktif:
		p.keluar_kafe(true) # true = marah
	pelanggan_aktif.clear()
	Events.meja_kosong.emit(self)
