# PINOT — Smart Personal Expense Tracker

> *Spend Smart. Stay in Control.*

**PINOT** adalah aplikasi pencatat keuangan pribadi (*personal expense & cash flow tracker*) yang menempatkan **Python** sebagai **mesin utama (*Core Financial, Auth, OCR, & Analytics Engine*)** dan **Flutter** sebagai antarmuka pengguna lintas platform (*Cross-Platform UI*).

Seluruh logika inti—mulai dari penyimpanan basis data SQLite per akun (termasuk tabel relasional `transactions`, `categories`, `settings`, dan `savings_goals`), enkripsi kata sandi `PBKDF2-HMAC-SHA256`, OCR struk gambar/PDF (Apple Vision / Tesseract) dan ekstraksi **QRIS** berbasis ekspresi reguler, perhitungan saldo dan *budget alert* bulat (*integer Rupiah*), proyeksi pengeluaran akhir bulan (*spending forecast*), rekap lintas bulan, skor kesehatan finansial, ekspor laporan `.csv` & `.xlsx` multi-sheet, hingga CLI terminal—dijalankan sepenuhnya di **Python Standard Library** tanpa ketergantungan pustaka berbayar.

---

## Fitur Utama

- **Pencatatan Kas & Kategori Kustom:** Tambah, ubah, hapus, cari, dan filter transaksi (*income/expense*) dengan *swipe actions* serta antrean sinkronisasi (*sync queue*) dan banner **Coba Lagi** saat koneksi ke server Python terputus.
- **Scan Struk OCR & Parser QRIS:** Unggah gambar/PDF struk m-banking, QRIS, atau struk belanja fisik (via Apple Vision native macOS atau fallback Tesseract) untuk mengekstrak merchant, nominal, metode pembayaran, dan kategori secara otomatis.
- **Analitik, Donut Chart & Rekap Lintas Bulan:** Grafik tren (Harian/Mingguan/Bulanan), *interactive Donut Chart*, *spending forecast*, batas belanja harian aman (*safe daily spend*), skor kesehatan finansial (`0–100`), serta komparator arus kas antar bulan.
- **Budget Alert & Efek Suara:** Ambang batas peringatan budget yang dapat dikustomisasi (`50%`, `75%`, `90%`, `100%`), banner notifikasi *overlay*, prompt konfirmasi budget bulan baru, dan efek suara halus yang bisa diaktifkan/dimatikan.
- **Savings Goals (Target Tabungan):** Buat target tabungan, catat kontribusi secara atomik di tabel SQLite khusus `savings_goals`, dan pantau progresnya.
- **Personalisasi & Privasi:** *Material Dark Mode* (`Auto` / `Light` / `Dark`), *Privacy Eye* untuk menyembunyikan saldo, dukungan dwibahasa **Bahasa Indonesia / English (ID/EN)**, serta *3-step onboarding*.
- **Ekspor Laporan Siap Pakai:** Ekspor `.csv` tersanitasi, workbook Excel `.xlsx` multi-sheet (*Transactions* + *Monthly Recap* 6 bulan), dan laporan teks bulanan siap cetak.

---

## Arsitektur Sistem (Python-First)

```text
+-------------------------------------------------------------------+
|                  FLUTTER PRESENTATION LAYER                       |
|   Welcome · Auth · Home & Charts · Cash Flow · Savings · Settings |
|         (Dark Mode · ID/EN · Sync Queue & Retry Banner)           |
+---------------------------------+---------------------------------+
                                  | HTTP JSON / CSV / XLSX / Text (Port 8050)
                                  v
+-------------------------------------------------------------------+
|                 PYTHON CORE ENGINE (backend/)                     |
|                                                                   |
|  1. cashflow_api.py     -> REST API, SQLite Repo & CSV/XLSX Export|
|  2. analytics_engine.py -> Trend Bars, Cross-Month Recap, Forecast|
|  3. auth_engine.py      -> PBKDF2-SHA256 Auth & Recovery Tokens   |
|  4. qris_parser.py      -> Regex Nominal & Category Classifier    |
|  5. ocr_engine.py       -> Receipt Image/PDF OCR (macos_ocr.swift)|
|  6. cli.py              -> Pure-Python Terminal Financial Suite   |
+---------------------------------+---------------------------------+
                                  |
                                  v
          [ backend/user_data/<user_id>.sqlite3 + Export CSV/XLSX ]
```

---

## Pemetaan Konsep Python

1. **Pemrograman Berorientasi Objek (OOP) & Enkapsulasi:** Kelas `CashFlowRepository` dan `PinotApiHandler` di `backend/cashflow_api.py`.
2. **Modularisasi Paket Python:** Pemisahan tanggung jawab ke dalam modul `analytics_engine.py`, `auth_engine.py`, `qris_parser.py`, `ocr_engine.py`, `cashflow_api.py`, dan `cli.py`.
3. **Aritmetika Integer Presisi & Algoritma Proyeksi:** Perhitungan nominal Rupiah bulat (bebas galat *floating-point*), proyeksi pengeluaran akhir bulan (*daily burn rate*), rekomendasi batas belanja harian aman (*safe daily spend*), rekap lintas bulan, serta skor kesehatan finansial (`0–100`).
4. **Pengolahan Teks, OCR & Regular Expressions (`re`, `subprocess`):** Ekstraksi teks struk gambar/PDF di `backend/ocr_engine.py` (`macos_ocr.swift` / Tesseract) serta ekstraksi nama merchant, nominal Rupiah, metode pembayaran, dan klasifikasi kategori di `backend/qris_parser.py`.
5. **Keamanan & Kriptografi Pustaka Standar (`hashlib`, `secrets`, `hmac`):** Penyimpanan kata sandi dengan *salted* `PBKDF2-HMAC-SHA256` (120.000 iterasi), sesi *bearer token* ter-hash, kode pemulihan 6 digit, dan sanitasi formula berbahaya pada ekspor CSV/XLSX (`sanitize_csv_cell`).
6. **Persistensi Basis Data & Berkas (`sqlite3`, `csv`, `zipfile`, `argparse`):** Penyimpanan relasional lokal per akun (termasuk tabel `transactions`, `categories`, `settings`, dan `savings_goals`), pembuatan workbook Excel `.xlsx` (OpenXML) tanpa library eksternal, serta CLI interaktif (`backend/cli.py`).
7. **Pengujian Otomatis (`unittest`):** Pengujian unit menyeluruh pada logika perhitungan, autentikasi, parser QRIS & struk multi-baris, ekspor CSV/XLSX, tabel `savings_goals` + migrasi otomatis, CLI, dan endpoint HTTP di `backend/test_cashflow_api.py`.

---

## Struktur Repositori

```text
final-project-ddp1-kelompok2/
├── README.md                                 # Dokumentasi utama proyek
├── app.py                                    # Aplikasi Flask (web route & auth blueprint)
├── requirements.txt                          # Dependensi Flask opsional
├── backend/                                  # MESIN UTAMA PYTHON (Logika Bisnis, Auth, OCR, Analitik, SQLite)
│   ├── __init__.py
│   ├── cashflow_api.py                       # Server REST API, SQLite Repository (termasuk savings_goals) & ekspor CSV/XLSX
│   ├── analytics_engine.py                   # Kalkulator tren (Daily/Weekly/Monthly), Cross-Month Recap, Forecast & Insight
│   ├── auth_engine.py                        # Autentikasi pengguna PBKDF2-SHA256, sesi bearer token & token reset sandi
│   ├── auth_routes.py                        # Blueprint autentikasi Flask (/api/auth)
│   ├── db.py                                 # Helper SQLite lama; tidak dipakai route auth aktif
│   ├── qris_parser.py                        # Parser teks struk QRIS/transfer/kasir & klasifikasi kategori otomatis
│   ├── ocr_engine.py                         # Mesin OCR gambar & PDF struk (Apple Vision macOS + fallback Tesseract/PDF)
│   ├── macos_ocr.swift                       # Script Swift native Apple Vision & PDFKit untuk OCR di macOS
│   ├── cli.py                                # Aplikasi CLI Python murni untuk laporan & manajemen kas
│   └── test_cashflow_api.py                  # Unit test otomatis seluruh modul Python
└── frontend/
    └── pinot_app/                            # Antarmuka pengguna lintas platform (Flutter Web, Desktop & Mobile)
        ├── pubspec.yaml
        ├── lib/
        │   ├── main.dart                     # Entry point, tema Material Dark Mode & Welcome / Landing Page
        │   ├── app_locale.dart               # Pengaturan bahasa aplikasi (Bahasa Indonesia / English)
        │   ├── login_page.dart               # Halaman Sign In & Create Account (terhubung ke Python Auth)
        │   ├── forgot_password.dart          # Halaman Reset Password (token pemulihan Python)
        │   ├── main_shell.dart               # Navigasi utama, Settings, Onboarding, Budget Rollover & Banner Sync
        │   ├── home_page.dart                # Home, Privacy Eye, Forecast, Donut Chart, Cross-Month Recap & Savings Goals
        │   ├── cash_flow_page.dart           # Buku kas bulanan, pencarian, filter, swipe actions & ekspor CSV/XLSX
        │   ├── transaction_sheets.dart       # Modal Transaksi, Scanner Struk OCR/QRIS Python, & Laporan Python
        │   ├── cashflow_store.dart           # State management, antrean sinkronisasi FIFO & integrasi API Python
        │   ├── sync_storage_io.dart          # HTTP, file picker & session adapter untuk Desktop / Android / iOS
        │   ├── sync_storage_web.dart         # Fetch HTTP, file download & localStorage adapter untuk Web (Chrome)
        │   ├── sync_storage_stub.dart        # Stub adapter lintas platform
        │   ├── pinot_icons.dart              # Sistem ikon vektor kustom bergaya fintech
        │   └── pinot_logo.dart               # Komponen identitas logo PINOT
        └── test/
            ├── home_cashflow_test.dart       # Unit test format Rupiah & sinkronisasi store
            └── widget_test.dart              # Widget test tampilan awal PINOT
```

---

## Cara Menjalankan Proyek

### 1. Menjalankan Mesin Utama Python (`backend/`) — **Wajib Dinyalakan Pertama**
Hanya memerlukan **Python 3.10+** (tanpa instalasi paket eksternal `pip`):

```bash
# Jalankan mesin utama Python di [http://127.0.0.1:8050](http://127.0.0.1:8050)
python3 backend/cashflow_api.py
```

Endpoint API Python yang tersedia:
- `GET  /api/health` — Status koneksi mesin Python & SQLite
- `GET  /api/bootstrap?year=2026&month=12&period=weekly` — Muat profil, preferensi, *savings goals*, transaksi, kategori, & analitik penuh
- `POST /api/auth/register` & `POST /api/auth/login` — Registrasi/login PBKDF2 dan penerbitan bearer token
- `POST /api/auth/logout` — Cabut token sesi aktif
- `POST /api/auth/forgot-password` & `POST /api/auth/reset-password` — Pemulihan sandi dengan kode 6 digit
- `GET/POST /api/profile` — Baca/ubah nama pengguna, budget, ambang batas alert, dan preferensi (tema, bahasa, suara, privasi, onboarding)
- `GET/POST /api/categories` — Daftar dan tambah kategori kustom
- `GET/POST /api/savings-goals`, `PUT/DELETE /api/savings-goals/<id>`, & `POST /api/savings-goals/<id>/contribute` — CRUD target tabungan dan kontribusi saldo atomik
- `GET/POST /api/transactions` & `PUT/DELETE /api/transactions/<id>` — Daftar, filter, pencarian, tambah, ubah, dan hapus transaksi
- `POST /api/budget` — Perbarui batas budget bulanan
- `GET  /api/summary` & `GET /api/analytics?year=2026&month=12&period=daily|weekly|monthly` — Ringkasan bulanan, grafik tren, rekap lintas bulan, *forecast*, *safe daily spend*, & *health score*
- `POST /api/parse-qris` — Ekstraksi merchant, nominal, dan kategori otomatis dari teks struk QRIS
- `POST /api/scan-receipt` — OCR gambar/PDF struk (base64) + parsing otomatis (dengan opsi `auto_save`)
- `GET  /api/export.csv` — Unduh transaksi dalam format CSV yang telah disanitasi
- `GET  /api/export.xlsx` — Unduh workbook Excel multi-sheet (*Transactions* + *Monthly Recap*)
- `GET  /api/report.txt` — Laporan finansial bulanan siap cetak dari Python

Semua endpoint data selain `/api/health` memerlukan header `Authorization: Bearer <token>`. Sesi berlaku 30 hari dan token disimpan dalam bentuk hash di SQLite. Data kas, kategori, target tabungan, profil, dan budget disimpan terpisah per akun di `backend/user_data/`. Pengiriman email pemulihan belum tersedia dan kode recovery dinonaktifkan secara default. Untuk uji lokal saja, jalankan `PINOT_DEMO_RECOVERY_CODES=1 python3 backend/cashflow_api.py`; mode ini mengirim kode ke caller sehingga jangan aktifkan pada server yang terbuka ke jaringan.

### 2. Menjalankan Mode CLI Python Murni (Opsional)
Seluruh kemampuan inti PINOT juga dapat dijalankan langsung lewat terminal tanpa membuka browser:

```bash
# Tampilkan laporan keuangan bulanan, proyeksi akhir bulan, & skor kesehatan finansial
python3 -m backend.cli report

# Tampilkan buku kas terkelompok per tanggal (dengan filter opsional)
python3 -m backend.cli ledger --type expense

# Uji ekstraksi struk QRIS langsung dari Python (tambahkan --save untuk menyimpan ke SQLite)
python3 -m backend.cli parse-qris "QRIS Kopi Tuku Total Rp 31.000 berhasil"

# Ekspor laporan transaksi ke berkas CSV
python3 -m backend.cli export-csv --out laporan_pinot.csv
```

### 3. Menjalankan Antarmuka Flutter (`frontend/pinot_app`)
Buka terminal kedua (biarkan server Python tetap berjalan di terminal pertama), lalu jalankan:

```bash
cd frontend/pinot_app
flutter pub get
flutter run -d chrome
```

*(Untuk membuka sebagai aplikasi desktop macOS, ganti `-d chrome` menjadi `-d macos`.)*

---

## Menjalankan Pengujian Otomatis (Unit Tests)

**Pengujian Mesin Utama Python (`unittest`):**
```bash
python3 -m unittest backend/test_cashflow_api.py -v
```

**Pengujian Antarmuka Flutter:**
```bash
cd frontend/pinot_app
flutter test
```

---

## Catatan Privasi Data
Seluruh data transaksi contoh, akun pengguna bawaan, dan simulasi struk QRIS di dalam repositori ini merupakan **100% data sintetis** untuk keperluan pengujian dan demonstrasi aplikasi.