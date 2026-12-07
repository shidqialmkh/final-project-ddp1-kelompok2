# PINOT Flutter App (`pinot_app`)

Antarmuka lintas platform (Web, macOS, Windows, Linux, Android, iOS) untuk **PINOT: Smart Personal Expense Tracker** (Proyek DDP1 Kelompok 2).

Untuk dokumentasi lengkap, arsitektur sistem, daftar endpoint API Python, dan panduan pengujian, lihat [README utama repositori](../../README.md).

## Menjalankan Cepat

1. Jalankan backend Python dari direktori akar proyek:
   ```bash
   python3 backend/cashflow_api.py
   ```
2. Jalankan aplikasi Flutter dari direktori ini:
   ```bash
   flutter pub get
   flutter run -d chrome
   ```
3. Jalankan pengujian otomatis:
   ```bash
   flutter test
   ```
