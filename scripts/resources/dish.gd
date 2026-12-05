class_name Dish
extends Resource

@export var id: StringName = &"nasi_goreng_neon"
@export var nama: String = "Nasi Goreng Neon"
@export var asal_daerah: String = "Umum"
@export_multiline var deskripsi: String = "Nasi goreng spesial dengan bumbu rempah Nusantara dan taburan kristal neon."
@export var waktu_masak: float = 15.0
@export var harga: int = 35000
@export var bonus_bintang: int = 0
@export var butuh_bintang: int = 0
@export var harga_buka: int = 0
@export var tekstur_sajian: Texture2D
@export var jumlah_frame: int = 4
@export var frame_makan_maks: int = 2
@export var frame_kotor: int = 3
@export var is_minuman: bool = false
