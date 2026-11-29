extends Node

# Sinyal alur meja & dapur
signal pesanan_masuk(meja: Node, nama_menu: String, jumlah: int)
signal makanan_siap(meja: Node, nama_menu: String)
signal meja_kosong(meja: Node)

# Sinyal ekonomi & status kafe
signal tambah_uang(jumlah: int)
signal reputasi_berubah(nilai: int)
