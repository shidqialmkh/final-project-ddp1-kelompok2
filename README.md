# PINOT — Smart Personal Expense Tracker

> *Spend Smart. Stay in Control.*

**PINOT** adalah aplikasi pencatat keuangan pribadi (*personal expense & cash flow tracker*) yang menempatkan **Python** sebagai **mesin utama (*Core Financial, Auth, & Analytics Engine*)** dan **Flutter** sebagai antarmuka pengguna lintas platform (*Thin Cross-Platform UI*).

Seluruh logika inti—mulai dari penyimpanan basis data SQLite, enkripsi kata sandi PBKDF2-HMAC-SHA256, ekstraksi struk **QRIS** berbasis ekspresi reguler, perhitungan saldo dan *budget alert* bulat (*integer Rupiah*), proyeksi pengeluaran akhir bulan (*spending forecast*), skor kesehatan finansial, hingga ekspor laporan `.csv` dan CLI terminal—dijalankan sepenuhnya di **Python Standard Library** tanpa ketergantungan pustaka berbayar.

---

## Arsitektur Sistem (Python-First)

```text
+-------------------------------------------------------------------+
|               FLUTTER THIN PRESENTATION LAYER                     |
|   Welcome · Auth · Home & Charts · Cash Flow Ledger · Settings    |
+---------------------------------+---------------------------------+
                                  | HTTP JSON / CSV / Text (Port 8050)
                                  v
+-------------------------------------------------------------------+
|                 PYTHON CORE ENGINE (backend/)                     |
|                                                                   |
|  1. cashflow_api.py     -> REST API Server & SQLite Repository    |
|  2. analytics_engine.py -> Trend Bars, Forecast, Safe Daily Spend |
|  3. auth_engine.py      -> PBKDF2-SHA256 Auth & Recovery Tokens   |
|  4. qris_parser.py      -> Regex Nominal & Category Classifier    |
|  5. cli.py              -> Pure-Python Terminal Financial Suite   |
+---------------------------------+---------------------------------+
                                  |
                                  v
                 [ pinot_cashflow.sqlite3 + Export CSV ]
```

---

## Pemetaan Konsep Python

1. **Pemrograman Berorientasi Objek (OOP) & Enkapsulasi:** Kelas `CashFlowRepository` dan `PinotApiHandler` di `backend/cashflow_api.py`.
2. **Modularisasi Paket Python:** Pemisahan tanggung jawab ke dalam modul `analytics_engine.py`, `auth_engine.py`, `qris_parser.py`, `cashflow_api.py`, dan `cli.py`.
3. **Aritmetika Integer Presisi & Algoritma Proyeksi:** Perhitungan nominal Rupiah bulat (bebas galat *floating-point*), proyeksi pengeluaran akhir bulan (*daily burn rate*), rekomendasi batas belanja harian aman (*safe daily spend*), serta skor kesehatan finansial (`0–100`).
4. **Pengolahan Teks & Regular Expressions (`re`):** Ekstraksi otomatis nama merchant, nominal Rupiah, metode pembayaran, dan klasifikasi kategori dari teks notifikasi/struk QRIS di `backend/qris_parser.py`.
5. **Keamanan & Kriptografi Pustaka Standar (`hashlib`, `secrets`, `hmac`):** Penyimpanan kata sandi dengan *salted* `PBKDF2-HMAC-SHA256` (120.000 iterasi), pembuatan kode pemulihan 6 digit, dan sanitasi formula berbahaya pada ekspor CSV (`sanitize_csv_cell`).
6. **Persistensi Basis Data & Berkas (`sqlite3`, `csv`, `argparse`):** Penyimpanan relasional lokal dan antarmuka baris perintah interaktif (`backend/cli.py`).
7. **Pengujian Otomatis (`unittest`):** Pengujian unit menyeluruh pada logika perhitungan, autentikasi, parser QRIS, sanitasi CSV, CLI, dan endpoint HTTP di `backend/test_cashflow_api.py`.

---

## Struktur Repositori

```text
final-project-ddp1-kelompok2/
├── README.md                                 # Dokumentasi utama proyek
├── app.py                                    # Aplikasi Flask (web route & auth blueprint)
├── requirements.txt                          # Dependensi Flask opsional
├── backend/                                  # MESIN UTAMA PYTHON (Logika Bisnis, Auth, Analitik, SQLite)
│   ├── __init__.py
│   ├── cashflow_api.py                       # Server REST API + Repository SQLite & ekspor laporan
│   ├── analytics_engine.py                   # Kalkulator tren (Daily/Weekly/Monthly), Forecast & Insight
│   ├── auth_engine.py                        # Autentikasi pengguna PBKDF2-SHA256 & token reset sandi
│   ├── auth_routes.py                        # Blueprint autentikasi Flask (/api/auth)
│   ├── db.py                                 # Helper SQLite lama; tidak dipakai route auth aktif
│   ├── qris_parser.py                        # Parser teks struk QRIS & klasifikasi kategori otomatis
│   ├── cli.py                                # Aplikasi CLI Python murni untuk laporan & manajemen kas
│   └── test_cashflow_api.py                  # Unit test otomatis seluruh modul Python
└── frontend/
    └── pinot_app/                            # Antarmuka pengguna lintas platform (Flutter Web & Mobile)
        ├── pubspec.yaml
        ├── lib/
        │   ├── main.dart                     # Entry point & Welcome / Landing Page
        │   ├── login_page.dart               # Halaman Sign In & Create Account (terhubung ke Python Auth)
        │   ├── forgot_password.dart          # Halaman Reset Password (token pemulihan Python)
        │   ├── main_shell.dart               # Navigasi utama (Home, Cash Flow, Setting)
        │   ├── home_page.dart                # Home, Forecast Card, & Spending Analytics
        │   ├── cash_flow_page.dart           # Buku kas bulanan, pencarian, filter, & ekspor laporan
        │   ├── transaction_sheets.dart       # Modal Transaksi, Scanner QRIS Python, & Laporan Python
        │   ├── cashflow_store.dart           # Sinkronisasi state dengan API Python utama
        │   ├── sync_storage_io.dart          # HTTP & session adapter untuk Desktop / Android / iOS
        │   ├── sync_storage_web.dart         # Fetch HTTP & localStorage adapter untuk Web (Chrome)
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
# Jalankan mesin utama Python di http://127.0.0.1:8050
python3 backend/cashflow_api.py
```

Endpoint API Python yang tersedia:
- `GET  /api/health` — Status koneksi mesin Python & SQLite
- `GET  /api/bootstrap?year=2026&month=12&period=weekly` — Muat profil, transaksi, kategori, & analitik penuh
- `POST /api/auth/register` & `POST /api/auth/login` — Registrasi/login PBKDF2 dan penerbitan bearer token
- `POST /api/auth/logout` — Cabut token sesi aktif
- `POST /api/auth/forgot-password` & `POST /api/auth/reset-password` — Pemulihan sandi dengan kode 6 digit
- `GET  /api/analytics?year=2026&month=12&period=daily|weekly|monthly` — Grafik tren, *forecast*, *safe daily spend*, & *health score*
- `GET  /api/transactions` & `POST /api/transactions` — Daftar, filter, pencarian, dan simpan transaksi
- `POST /api/parse-qris` — Ekstraksi merchant, nominal, dan kategori otomatis dari teks struk QRIS
- `GET  /api/export.csv` — Unduh seluruh transaksi dalam format CSV yang telah disanitasi
- `GET  /api/report.txt` — Laporan finansial bulanan siap cetak dari Python

Semua endpoint data selain `/api/health` memerlukan header `Authorization: Bearer <token>`. Sesi berlaku 30 hari dan token disimpan dalam bentuk hash di SQLite. Data kas, kategori, profil, dan budget disimpan terpisah per akun di `backend/user_data/`. Baris transaksi lama yang sebelumnya tersimpan global tetap berada di database lama dan tidak dipindahkan otomatis karena belum memiliki pemilik akun yang jelas. Pengiriman email pemulihan belum tersedia dan kode recovery dinonaktifkan secara default. Untuk uji lokal saja, jalankan `PINOT_DEMO_RECOVERY_CODES=1 python3 backend/cashflow_api.py`; mode ini mengirim kode ke caller sehingga jangan aktifkan pada server yang terbuka ke jaringan.

### 2. Menjalankan Mode CLI Python Murni (Opsional)
Seluruh kemampuan PINOT juga dapat dijalankan langsung lewat terminal tanpa membuka browser:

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
*(Saat terhubung ke server Python, indikator hijau **"Python Core Engine Connected · SQLite & Analytics Active"** akan menyala di bagian atas halaman Home).*

---

## Menjalankan Pengujian Otomatis (Unit Tests)

**Pengujian Mesin Utama Python (`unittest`):**
```bash
python3 -m unittest backend/test_cashflow_api.py -v
```

**Pengujian Antarmuka Flutter:**
```bash
cd frontend/pinot_app
flutter analyze
flutter test
```

---

## Catatan Privasi Data
Seluruh data transaksi contoh, akun pengguna bawaan, dan simulasi struk QRIS di dalam repositori ini merupakan **100% data sintetis** untuk keperluan pengujian dan demonstrasi aplikasi.
