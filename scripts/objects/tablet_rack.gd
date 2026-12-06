class_name TabletRack
extends Node2D

const MAX_STOK := 3

@onready var tablet_icon: AnimatedSprite2D = $TabletIcon
@onready var stand_point: Marker2D = $StandPoint

var stok: int = MAX_STOK


func _ready() -> void:
	add_to_group("tablet_rack")
	_update_visual()


func get_stand_position() -> Vector2:
	return stand_point.global_position


func diklik(player: Node) -> void:
	if player and player.has_method("pergi_ke"):
		player.pergi_ke(stand_point.global_position, func(): _aksi_pemain(player))


func _aksi_pemain(player: Node) -> void:
	if player.membawa == null:
		if stok > 0:
			stok -= 1
			player.ambil_benda("tablet")
			player.tablet_asal = self
			_update_visual()
			AudioManager.play_sfx("tablet_pickup")
		else:
			Events.toast_tampil.emit("Semua tablet sedang dipakai!", Color("ff9a3d"))
	elif player.membawa is String and player.membawa == "tablet":
		stok = mini(stok + 1, MAX_STOK)
		player.taruh_benda()
		_update_visual()
		AudioManager.play_sfx("dish_dropoff")
	else:
		Events.toast_tampil.emit("Antar makanan ke meja terlebih dahulu!", Color("ffd94d"))


func kembalikan_tablet() -> void:
	stok = mini(stok + 1, MAX_STOK)
	_update_visual()


## Rak yang masih punya ruang stok; bila semua penuh, pakai rak pertama.
static func cari_dengan_ruang(tree: SceneTree) -> TabletRack:
	var racks := tree.get_nodes_in_group("tablet_rack")
	for node in racks:
		var rack := node as TabletRack
		if rack and rack.stok < MAX_STOK:
			return rack
	if racks.size() > 0:
		return racks[0] as TabletRack
	return null


## Rak tujuan pengembalian: utamakan rak asal tablet, jika penuh pakai rak lain yang kosong.
static func pilih_untuk_kembali(asal: TabletRack, tree: SceneTree) -> TabletRack:
	if asal != null and is_instance_valid(asal) and asal.stok < MAX_STOK:
		return asal
	return cari_dengan_ruang(tree)


func _update_visual() -> void:
	if not tablet_icon:
		return
	tablet_icon.stop()
	if stok >= 3:
		tablet_icon.frame = 0
		tablet_icon.modulate = Color(1, 1, 1, 1)
	elif stok == 2:
		tablet_icon.frame = 1
		tablet_icon.modulate = Color(1, 1, 1, 1)
	elif stok == 1:
		tablet_icon.frame = 2
		tablet_icon.modulate = Color(1, 1, 1, 1)
	else:
		tablet_icon.frame = 2
		tablet_icon.modulate = Color(0.45, 0.45, 0.55, 0.7)
