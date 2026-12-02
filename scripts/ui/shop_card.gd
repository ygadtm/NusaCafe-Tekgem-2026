extends PanelContainer

signal beli_diklik(upgrade: Upgrade)

@onready var name_label: Label = %NameLabel
@onready var desc_label: Label = %DescLabel
@onready var price_label: Label = %PriceLabel
@onready var buy_button: Button = %BuyButton

var _upgrade: Upgrade


func _ready() -> void:
	buy_button.pressed.connect(func():
		if _upgrade:
			beli_diklik.emit(_upgrade)
	)


func setup(upgrade: Upgrade) -> void:
	_upgrade = upgrade
	name_label.text = upgrade.nama
	desc_label.text = upgrade.deskripsi
	price_label.text = "Harga: Rp %s" % GameHUD.format_rupiah(upgrade.harga)
	refresh_status()


func refresh_status() -> void:
	if _upgrade == null:
		return
	var sudah_punya := GameManager.get_level_upgrade(_upgrade.id) >= _upgrade.level
	if sudah_punya:
		buy_button.text = "SUDAH DIMILIKI"
		buy_button.disabled = true
	elif GameManager.uang < _upgrade.harga:
		buy_button.text = "UANG KURANG"
		buy_button.disabled = true
	else:
		buy_button.text = "BELI"
		buy_button.disabled = false
