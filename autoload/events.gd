extends Node

# Signal bus global antar scene & manager (Revisi 3)
signal pelanggan_duduk(customer, table, seat_idx)
signal tablet_diantar(table)
signal tablet_siap_diambil(table)
signal tablet_diambil(table)
signal pesanan_dibuat(order)
signal pesanan_masuk_papan(order)
signal makanan_siap(order)
signal makanan_diantar(order)
signal meja_siap_bayar(table)
signal pelanggan_pergi(customer, puas)
signal pelanggan_menyerah(customer)
signal meja_kotor(table)
signal meja_bersih(table)
signal upgrade_dibeli(upgrade)
signal resep_dibuka(dish)
signal hari_mulai(hari)
signal hari_selesai(ringkasan)
signal game_over
signal demo_selesai

# Sinyal helper UI & sinkronisasi HUD
signal uang_berubah(uang_baru: int)
signal pendapatan_harian_berubah(pendapatan: int, target: int)
signal rata_bintang_berubah(rata: float, jumlah: int)
signal bad_day_berubah(jumlah_bad_day: int)
signal hari_progress_berubah(rasio: float)
signal papan_pesanan_berubah(daftar_tiket: Array)
signal bintang_diterima(bintang: int, bayaran: int, terlambat: bool)
signal toast_tampil(teks: String, warna: Color)
