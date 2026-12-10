<p align="center">
  <img src="docs/assets/pinot-logo.png" alt="Logo PINOT" width="84" height="84" />
</p>

<h1 align="center">PINOT: Smart Personal Expense Tracker</h1>

<p align="center"><em>Spend Smart. Stay in Control.</em></p>

<p align="center">
  <a href="https://youtu.be/OUZafdtw8wo"><strong>Video Demonstrasi (YouTube)</strong></a>
</p>

PINOT adalah aplikasi pencatat keuangan pribadi (*personal expense & cash flow tracker*) buatan Kelompok 2 DDP1 Kelas D. Aplikasi ini memakai Python sebagai mesin utama (REST API, autentikasi kriptografis, OCR struk, parser QRIS, analitik perilaku, ekspor laporan, dan SQLite per akun) dan Flutter sebagai antarmuka lintas platform.

Seluruh logika inti backend berjalan di atas Python Standard Library tanpa dependensi `pip` wajib, sehingga proyek bisa langsung dijalankan di lingkungan penilai.

<h3 align="center">Tim Pengembang - Kelompok 2 DDP1 Kelas D</h3>

<table align="center">
  <tr>
    <td align="center" width="230">
      <img src="docs/assets/team/shidqi.jpg" alt="Shidqi Almikha Rinaldy" width="200" /><br />
      <strong>Shidqi Almikha Rinaldy</strong><br />
      <sub>NPM 2606860183</sub>
    </td>
    <td align="center" width="230">
      <img src="docs/assets/team/natania.jpg" alt="Natania Stevany Kosasih" width="200" /><br />
      <strong>Natania Stevany Kosasih</strong><br />
      <sub>NPM 2606748780</sub>
    </td>
    <td align="center" width="230">
      <img src="docs/assets/team/edzar.jpg" alt="Muhammad Edzar Farasya" width="200" /><br />
      <strong>Muhammad Edzar Farasya</strong><br />
      <sub>NPM 2606748686</sub>
    </td>
  </tr>
</table>

---

## Pratinjau Antarmuka

Tangkapan layar di bawah diambil langsung dari aplikasi PINOT yang berjalan lokal menggunakan data demo sintetis.

| Halaman Awal (Welcome) | Beranda & 1-Tap Quick Log (Home) |
| :---: | :---: |
| <img src="docs/assets/ui-welcome.png" alt="Halaman Awal PINOT" width="100%" /> | <img src="docs/assets/ui-home.png" alt="Beranda PINOT" width="100%" /> |
| **Analitik Pengeluaran & Donut Chart (Analytics)** | **Buku Kas Bulanan & Filter (Cash Flow)** |
| <img src="docs/assets/ui-analytics.png" alt="Analitik Pengeluaran PINOT" width="100%" /> | <img src="docs/assets/ui-cashflow.png" alt="Buku Kas PINOT" width="100%" /> |

---

## Daftar Isi

1. [Pratinjau Antarmuka](#pratinjau-antarmuka)
2. [Latar Belakang Masalah & Keunikan Solusi](#latar-belakang-masalah--keunikan-solusi)
3. [Teknologi di Luar Materi Kelas (Alasan & Cara Kerja)](#teknologi-di-luar-materi-kelas-alasan--cara-kerja)
4. [Status Fitur dan Kebutuhan Sistem](#status-fitur-dan-kebutuhan-sistem)
5. [Arsitektur Sistem & Alur Data](#arsitektur-sistem--alur-data)
6. [Panduan Instalasi & Menjalankan Proyek](#panduan-instalasi--menjalankan-proyek)
7. [Skenario Demo Singkat (Data Sintetis)](#skenario-demo-singkat-data-sintetis)
8. [Perilaku Saat Backend Tidak Aktif & Sinkronisasi Ulang](#perilaku-saat-backend-tidak-aktif--sinkronisasi-ulang)
9. [Transparansi Rumus Analitik](#transparansi-rumus-analitik-backendanalytics_enginepy)
10. [Ringkasan Endpoint API Python](#ringkasan-endpoint-api-python)
11. [Menjalankan Pengujian Otomatis](#menjalankan-pengujian-otomatis)
12. [Struktur Repositori](#struktur-repositori)
13. [Catatan Privasi Data](#catatan-privasi-data)

---

## Latar Belakang Masalah & Keunikan Solusi

### Masalah yang Diangkat & Bukti Data Pendukung
Kemudahan pembayaran non-tunai seperti QRIS dan dompet digital membuat transaksi bernominal kecil (kopi, makan, transportasi harian) terjadi sangat cepat tanpa terasa (*invisible spending*). Masalah ini tercermin dari dua data sekunder nasional berikut:

1. **Lonjakan transaksi non-tunai harian (Bank Indonesia, 2024-2025):**
   Pada Semester I 2025, transaksi QRIS mencapai sekitar 6,05 miliar transaksi dengan nilai Rp579 triliun (pertumbuhan volume tahunan di atas 145% yoy), digunakan oleh lebih dari 57 juta pengguna di 39,3 juta merchant (lebih dari 93% UMKM). Tingginya frekuensi transaksi mikro membuat pengeluaran harian jauh lebih mudah tercecer dibanding pembayaran tunai.
2. **Kesenjangan akses dan kemampuan mengelola keuangan (OJK & BPS, SNLIK 2024-2025):**
   Survei Nasional Literasi dan Inklusi Keuangan (SNLIK) 2025 mencatat indeks inklusi keuangan sebesar 80,51% (naik dari 75,02% pada 2024), sedangkan indeks literasi keuangan berada di 66,46% (naik dari 65,43% pada 2024). Selisih 14,05 poin persentase ini menunjukkan kondisi akses tinggi dengan literasi yang belum seimbang, terutama pada kelompok Gen Z dan pelajar atau mahasiswa yang aktif bertransaksi digital namun rentan mengalami kebocoran arus kas.

Di sisi lain, banyak pengguna berhenti memakai aplikasi pencatat keuangan biasa dalam 1-2 minggu karena dua hambatan:
1. Friksi pencatatan tinggi, karena merchant, nominal, dan kategori harus diketik manual setiap kali bertransaksi.
2. Minim panduan harian, karena aplikasi hanya menampilkan riwayat pengeluaran masa lalu tanpa memberi tahu batas aman belanja harian atau dampak kebiasaan kecil terhadap tabungan bulanan.

### Pengguna Sasaran
Mahasiswa, anak kos, dan pengguna muda dengan anggaran atau uang saku bulanan tetap yang aktif bertransaksi harian lewat QRIS, transfer, maupun tunai.

### Dampak & Nilai Tambah PINOT Dibanding Solusi Umum
| Tantangan Pengguna | Solusi di Aplikasi Umum | Solusi PINOT |
| :--- | :--- | :--- |
| Malas input manual berulang | Formulir manual penuh | 1-Tap Quick Log kustom, Scan Struk OCR (gambar/PDF), dan Parser Teks QRIS otomatis |
| Tidak tahu batas aman hari ini | Hanya menampilkan total pengeluaran | Safe Daily Spend, Proyeksi Akhir Bulan, Budget Alert (`50%`/`75%`/`90%`/`100%`), dan Financial Health Score (0-100) |
| Sulit membangun kebiasaan hemat | Grafik statis saja | 7-Day Smart Spend Streak, What-If Savings Simulator, deteksi transaksi berulang/anomali, dan acuan 50/30/20 |
| Khawatir data hilang atau privasi | Bergantung pada cloud pihak ketiga | SQLite terisolasi per akun di mesin lokal, Offline-First Sync Queue (FIFO), dan Privacy Eye |

---

## Teknologi di Luar Materi Kelas (Alasan & Cara Kerja)

Seluruh teknologi di luar materi dasar kelas diintegrasikan langsung ke fungsi inti aplikasi (bukan sekadar impor tambahan):

| Teknologi / Konsep Baru | Modul Utama | Alasan Pemilihan | Cara Kerja Singkat |
| :--- | :--- | :--- | :--- |
| **Client-Server REST API (`http.server` + JSON)** | `backend/cashflow_api.py` | Memisahkan mesin logika Python dari antarmuka agar bisa diakses oleh Flutter Web/Desktop sekaligus CLI tanpa dependensi `pip` wajib. | `ThreadingHTTPServer` menerima request HTTP (`GET/POST/PUT/DELETE`), memvalidasi *Bearer Token* dan payload JSON, memproses data, lalu mengembalikan respons JSON/CSV/XLSX. |
| **Relational Database SQLite3 per Akun (`sqlite3`)** | `backend/cashflow_api.py`, `backend/auth_engine.py` | Menyimpan data secara persisten, terstruktur, dan terisolasi antar pengguna tanpa perlu setup server database terpisah. | Setiap akun memiliki berkas `backend/user_data/<user_id>.sqlite3` berisi tabel transaksi, kategori, profil, dan target tabungan dengan *parameterized queries* untuk mencegah SQL injection. |
| **Autentikasi Kriptografis (`PBKDF2-HMAC-SHA256` & Bearer Sessions)** | `backend/auth_engine.py` | Melindungi kredensial pengguna sesuai praktik keamanan modern (tidak menyimpan kata sandi atau token mentah). | Kata sandi di-hash dengan `PBKDF2-HMAC-SHA256` (120.000 iterasi + *random salt*). Login menghasilkan *bearer token* 30 hari yang disimpan sebagai hash `SHA-256` dan dapat dicabut saat logout/ganti sandi. |
| **Cross-Platform OCR Bridge & Regex Parser QRIS** | `backend/ocr_engine.py`, `macos_ocr.swift`, `windows_ocr.ps1`, `qris_parser.py` | Memangkas friksi input manual struk belanja/QRIS secara lokal tanpa memerlukan API cloud berbayar. | `ocr_engine.py` menjalankan OCR native OS (Apple Vision/PDFKit di macOS, Windows WinRT di Windows 10/11, atau Tesseract di Linux), lalu `qris_parser.py` mengekstrak merchant, nominal Rupiah (termasuk koreksi typo OCR), metode bayar, dan kategori berbasis regex & kata kunci. |
| **Flutter Cross-Platform UI & Offline FIFO Sync Queue** | `frontend/pinot_app/lib/cashflow_store.dart`, `sync_storage_*.dart` | Menghadirkan UI responsif lintas platform (Web/Desktop) yang tetap dapat mencatat transaksi meski backend lokal sedang mati. | Perubahan lokal disimpan berurutan (FIFO) di `localStorage` (Web) atau berkas JSON lokal (Desktop/Mobile), digabungkan (*coalesced*) bila menyasar entitas sama, dan dikirim ulang saat tombol **Coba Lagi** ditekan. |
| **Pure-Python `.xlsx` Generator & Procedural Audio Synth** | `backend/cashflow_api.py`, `backend/sound_synth.py` | Menghasilkan workbook Excel multi-sheet asli dan umpan balik audio mikro-interaksi tanpa library eksternal tambahan. | Ekspor `.xlsx` menyusun arsip OOXML menggunakan `zipfile`, sedangkan `sound_synth.py` membangkitkan gelombang suara `.wav` secara matematis menggunakan `math` & `wave`. |

---

## Status Fitur dan Kebutuhan Sistem

### 1. Fitur Aktif (Python Standard Library + Flutter)
- **Autentikasi, Keamanan Akun & Isolasi Data per Akun:** Registrasi, masuk, keluar, ubah kata sandi (`POST /api/auth/change-password` dengan pencabutan sesi lain otomatis), hapus akun permanen (`POST /api/auth/delete-account`), hashing kata sandi `PBKDF2-HMAC-SHA256` (120.000 iterasi), sesi *bearer token* (berlaku 30 hari, disimpan sebagai hash SHA-256), serta berkas SQLite terpisah per akun di `backend/user_data/<user_id>.sqlite3`.
- **Pencatatan Arus Kas & Kelola Kategori Kustom:** Tambah, ubah, duplikasi, hapus, cari, urutkan, dan filter transaksi (*income/expense*) beserta *swipe actions*, kalkulator mini di input nominal, *1-Tap Quick Log* yang dapat dikustomisasi (nama, jenis, nominal, kategori, metode, ikon) dan tersimpan otomatis per akun, serta tambah/ubah nama/hapus kategori kustom (dengan pemindahan transaksi aman bila kategori sedang dipakai).
- **Parser Teks QRIS & Struk:** Ekstraksi merchant, nominal Rupiah bulat (termasuk normalisasi typo OCR), metode pembayaran, dan klasifikasi kategori dari teks struk/notifikasi melalui `backend/qris_parser.py` (`POST /api/parse-qris`).
- **Antrean Sinkronisasi Lokal:** Perubahan yang dibuat saat server Python tidak aktif tetap disimpan secara lokal per akun, dipertahankan urutannya (FIFO), dan dapat dikirim ulang lewat tombol **Coba Lagi** (`Retry`).
- **Analitik, Behavioral Insights Pro & Rekap Lintas Bulan:** Grafik tren (Harian/Mingguan/Bulanan), *Donut Chart* kategori, proyeksi akhir bulan, batas belanja harian aman, skor kesehatan finansial (`0-100`), **7-Day Smart Spend Streak & No-Spend Day**, **What-If Savings Simulator**, deteksi transaksi berulang & anomali kategori, alokasi budget 50/30/20 (`backend/insights_engine.py`), dan komparator antar bulan.
- **Budget Alert, Efek Suara & Target Tabungan:** Peringatan ambang batas budget (`50%`, `75%`, `90%`, `100%`), synthesizer efek suara prosedural Web Audio & Python (`backend/sound_synth.py`) yang dapat dimatikan, serta CRUD target tabungan (*Savings Goals*) lengkap dengan perayaan milestone pada tabel SQLite `savings_goals`.
- **Ekspor Laporan & Mode CLI:** Ekspor `.csv` tersanitasi (mencegah injeksi formula spreadsheet), workbook Excel `.xlsx` multi-sheet (*Transactions* + *Monthly Recap*), laporan teks bulanan, serta CLI Python (`python3 -m backend.cli`).
- **Personalisasi:** Tema terang/gelap/otomatis (termasuk toggle sejak halaman Welcome/Login), *Privacy Eye* untuk menyembunyikan saldo, serta dwibahasa **Bahasa Indonesia / English (ID/EN)**.

### 2. Fitur yang Membutuhkan Alat Sistem Tambahan
- **OCR Gambar & PDF Struk (`POST /api/scan-receipt`):**
  - **macOS:** Menggunakan runtime `swift` sistem untuk menjalankan `backend/macos_ocr.swift` (Apple Vision `VNRecognizeTextRequest` + `PDFKit`).
  - **Windows 10/11:** Menggunakan Windows Native OCR bawaan lewat `backend/windows_ocr.ps1` (PowerShell WinRT `Windows.Media.Ocr.OcrEngine`) tanpa perlu instalasi tambahan, dengan fallback otomatis ke `tesseract` jika tersedia.
  - **Linux (fallback gambar):** Memerlukan `tesseract` CLI terpasang di `PATH` untuk membaca berkas gambar (`.png`, `.jpg`, `.jpeg`, `.webp`).
  - **Fallback PDF tanpa macOS:** Ekstraksi teks Python sederhana (`_extract_pdf_text_fallback`) hanya bekerja pada PDF berbasis teks yang tidak terkompresi.
- **Pemilih Berkas & Kamera Struk:**
  - **Web (Chrome):** Menggunakan `<input type="file">` browser dan `navigator.mediaDevices.getUserMedia` untuk kamera (jika izin kamera diberikan).
  - **Desktop (Flutter IO):** Membutuhkan `osascript` (macOS), `zenity` (Linux), atau `powershell` (Windows).
- **Web Server Flask Opsional (`app.py`):** Tidak digunakan oleh aplikasi Flutter. Jika ingin menjalankan rute web Flask, pasang dependensi di `requirements.txt` (`pip install -r requirements.txt`).

### 3. Fitur yang Belum Tersedia
- **Pemulihan Kata Sandi Mandiri / Pengiriman Email:** Pengiriman email reset sandi belum tersedia. Halaman **Lupa kata sandi** (`ForgotPasswordPage`) menjelaskan kondisi ini secara jujur, dan kode pemulihan demo dinonaktifkan secara default pada penggunaan normal.
- **Sinkronisasi Cloud Multi-Perangkat:** Data disimpan pada SQLite lokal di mesin tempat `backend/cashflow_api.py` berjalan, bukan pada layanan cloud publik.
- **Enkripsi End-to-End Berkas Struk:** Berkas gambar struk diproses sementara untuk OCR lalu dihapus; PINOT tidak menerapkan enkripsi end-to-end.

---

## Arsitektur Sistem & Alur Data

```text
+-------------------------------------------------------------------+
|                  FLUTTER PRESENTATION LAYER                       |
|   Welcome · Auth · Home & Charts · Cash Flow · Savings · Settings |
|      (Dark Mode · ID/EN · Persistent Sync Queue & Retry UI)       |
+---------------------------------+---------------------------------+
                                  | HTTP JSON / CSV / XLSX / Text (Port 8050)
                                  v
+-------------------------------------------------------------------+
|                 PYTHON CORE ENGINE (backend/)                     |
|                                                                   |
|  1. cashflow_api.py     -> REST API, SQLite Repo & CSV/XLSX Export|
|  2. analytics_engine.py -> Trend Bars, Cross-Month Recap, Forecast|
|  3. insights_engine.py  -> 7-Day Streak, What-If, Anomaly, 50/30/20|
|  4. auth_engine.py      -> PBKDF2-SHA256 Auth & Bearer Sessions   |
|  5. qris_parser.py      -> Regex Nominal & Category Classifier    |
|  6. ocr_engine.py       -> Receipt OCR (macOS Vision / Windows    |
|                            WinRT PowerShell / Tesseract fallback) |
|  7. sound_synth.py      -> Procedural Pure-Python WAV Synthesizer |
|  8. cli.py              -> Pure-Python Terminal Financial Suite   |
+---------------------------------+---------------------------------+
                                  |
                                  v
          [ backend/user_data/<user_id>.sqlite3 + Export CSV/XLSX ]
```

### Alur Data Utama (End-to-End)
1. **Autentikasi & Isolasi Akun:** Pengguna masuk lewat `login_page.dart`, lalu `auth_engine.py` memverifikasi hash `PBKDF2-HMAC-SHA256` dan mengembalikan *bearer token* sesi. Semua request berikutnya diikat ke berkas SQLite milik akun tersebut (`backend/user_data/<user_id>.sqlite3`).
2. **Input Transaksi & Scan Struk:** Pengguna mencatat transaksi melalui formulir manual, 1-Tap Quick Log, teks QRIS (`POST /api/parse-qris`), atau gambar/PDF struk (`POST /api/scan-receipt`). Jika berasal dari struk, `ocr_engine.py` membaca teks lewat OCR native OS, lalu `qris_parser.py` mengekstrak merchant, nominal Rupiah bulat, metode pembayaran, dan kategori ke draft form sebelum disimpan.
3. **Analitik & Umpan Balik Instan:** Begitu transaksi masuk ke SQLite, `analytics_engine.py` dan `insights_engine.py` menghitung ulang saldo, progres budget, grafik tren, proyeksi akhir bulan, batas aman harian, skor kesehatan finansial, streak 7 hari, serta deteksi anomali, lalu `cashflow_store.dart` menyegarkan seluruh tampilan Home dan Arus Kas.
4. **Mode Offline & Ekspor:** Jika server Python sedang mati, perubahan masuk ke antrean lokal FIFO dan dikirim ulang saat tombol Coba Lagi ditekan. Kapan saja, data yang tersimpan bisa diekspor ke `.csv` tersanitasi, `.xlsx` multi-sheet, atau laporan teks bulanan.

---

## Panduan Instalasi & Menjalankan Proyek

### Prasyarat
- **Python 3.10+** (backend utama 100% menggunakan Python Standard Library, tanpa instalasi `pip` wajib)
- **Flutter SDK** dengan Dart SDK `^3.14.0` (sesuai `frontend/pinot_app/pubspec.yaml`)
- **Google Chrome** (untuk menjalankan Flutter Web) atau target desktop seperti **macOS**

### Langkah 0: Clone Repositori
```bash
git clone https://github.com/shidqialmkh/pinot-ddp1-kelompok2.git
cd pinot-ddp1-kelompok2
```

> **Catatan `requirements.txt`:** Berkas `requirements.txt` hanya berisi `Flask==3.1.3` untuk aplikasi web opsional (`app.py`). Jika Anda menjalankan alur utama (**Backend Python + Flutter** atau **Mode CLI**), Anda **tidak perlu** menjalankan `pip install`.

### Langkah 1: Jalankan Backend Python (Wajib Pertama)
Buka terminal pertama di direktori akar repositori, lalu jalankan:

```bash
python3 backend/cashflow_api.py
```

Server akan berjalan di `http://127.0.0.1:8050`. Anda dapat memastikan server aktif dengan perintah opsional:

```bash
curl http://127.0.0.1:8050/api/health
```

Respons yang diharapkan:
```json
{"status": "ok", "service": "pinot-python-api", "engine": "python-sqlite3"}
```

> Catatan konfigurasi opsional: host dan port dapat diubah melalui variabel lingkungan `PINOT_API_HOST` dan `PINOT_API_PORT`. Lokasi penyimpanan database SQLite dapat diarahkan ke volume persisten melalui `PINOT_DB_PATH`, `PINOT_DATA_DIR`, atau `RAILWAY_VOLUME_MOUNT_PATH`.

### Langkah 2: Jalankan Aplikasi Flutter
Biarkan terminal backend Python tetap menyala. Buka terminal kedua, lalu jalankan:

```bash
cd frontend/pinot_app
flutter pub get
flutter run -d chrome
```

Untuk menjalankan sebagai aplikasi desktop macOS, ganti `-d chrome` menjadi `-d macos`.

### Langkah 2b (Opsional): Build Android & Konfigurasi Deployment
- **Build Android APK ke backend khusus:**
  ```bash
  cd frontend/pinot_app
  flutter build apk --release --dart-define="PINOT_API_BASE_URL=https://alamat-backend-anda"
  ```
- **Deploy Backend (Docker / Render):** Gunakan `Dockerfile` (berbasis `python:3.12-slim` + `tesseract-ocr`) dan `render.yaml` dengan health check `/api/health`.
- **Deploy Frontend Web (Vercel):** Menggunakan `vercel.json`, `.vercelignore`, dan `scripts/vercel_build.sh` untuk membangun Flutter Web statis dengan `PINOT_API_BASE_URL` opsional.

### Langkah 3 (Opsional): Mode CLI Python Murni
Seluruh mesin perhitungan, buku kas, parser QRIS, dan ekspor CSV juga bisa dijalankan langsung di terminal:

```bash
# Laporan keuangan bulanan, proyeksi akhir bulan, dan skor kesehatan finansial
python3 -m backend.cli report

# Streak 7 hari, simulasi What-If, dan Insights Pro (anomali, recurring, 50/30/20)
python3 -m backend.cli streak
python3 -m backend.cli what-if --daily 20000
python3 -m backend.cli insights
python3 -m backend.cli goals

# Buku kas terkelompok per tanggal (dengan filter opsional)
python3 -m backend.cli ledger --type expense

# Uji ekstraksi teks struk QRIS sintetis (tambahkan --save untuk simpan ke SQLite)
python3 -m backend.cli parse-qris "QRIS Kopi Tuku Total Rp 31.000 berhasil"

# Ekspor transaksi ke berkas CSV
python3 -m backend.cli export-csv --out laporan_pinot.csv
```

### Pemecahan Masalah Umum (Troubleshooting)
- **Port `8050` sudah dipakai aplikasi lain:** Jalankan backend di port lain dengan `PINOT_API_PORT=8060 python3 backend/cashflow_api.py`.
- **Muncul banner *Menunggu dikirim* (`Waiting to sync`) di Flutter:** Pastikan terminal backend Python (`python3 backend/cashflow_api.py`) masih aktif dan `curl http://127.0.0.1:8050/api/health` mengembalikan `status: ok`, lalu klik tombol **Coba Lagi** (`Retry`).
- **Gagal membaca gambar struk di Linux:** Pasang `tesseract-ocr` agar tersedia di `PATH`, atau gunakan fitur tempel teks QRIS dan tombol **Input Manual** yang langsung tersedia di layar scanner.
- **Error dependensi saat menjalankan Flutter:** Jalankan `flutter pub get` di dalam folder `frontend/pinot_app` dan pastikan versi Dart SDK memenuhi syarat `^3.14.0` pada `pubspec.yaml`.

---

## Skenario Demo Singkat (Data Sintetis)

Gunakan seluruh contoh berikut sebagai **data sintetis (khusus demo/pengujian)** agar tidak mencampur data pribadi nyata:

1. **Daftar atau Masuk Akun Sintetis:**
   - Pada halaman awal, pilih bahasa (`ID` atau `EN`) bila diinginkan, lalu klik **Mulai Sekarang / Get Started**.
   - Daftar dengan data sintetis, misalnya:
     - Nama: `Nadia Demo (Sintetis)`
     - Email: `nadia.demo@example.com`
     - Kata sandi: `pinotdemo123` (minimal 8 karakter)
   - Jika akun sudah terdaftar sebelumnya, gunakan halaman **Masuk / Sign In**.
2. **Tambah Transaksi Sintetis:**
   - Buka tombol tambah transaksi di Beranda atau Arus Kas.
   - Tambahkan Pemasukan sintetis: `Uang Saku Bulanan (Sintetis)`, nominal `Rp 3.500.000`, kategori `Uang Saku / Gaji`.
   - Tambahkan Pengeluaran sintetis: `Kopi Kenangan (Sintetis)`, nominal `Rp 38.000`, kategori `Makan & Minum`, metode `QRIS`.
3. **Coba Scan Struk / Parser QRIS:**
   - Buka **Scan QRIS / Struk**.
   - **Jika alat OCR tersedia** (macOS `swift` atau `tesseract`): unggah gambar/PDF struk uji, lalu tinjau dan koreksi kolom **Merchant** serta **Nominal (Rp)** sebelum menekan **Simpan Pengeluaran**.
   - **Jika tidak memakai gambar:** tempel teks struk sintetis seperti `QRIS Fore Coffee Total Rp 34.000 berhasil` lalu klik **Ekstrak Teks ke Form Draft**, atau pilih salah satu **Contoh Struk QRIS Sintetis (Demo)**.
   - Jika OCR gagal membaca gambar atau teks kosong, aplikasi menampilkan pesan galat dan tombol **Input Manual** agar pencatatan tetap bisa dilanjutkan.
4. **Tinjau Ringkasan, Analitik, dan Ekspor:**
   - Di tab **Beranda**, periksa kartu Saldo, progres Budget Bulanan, Rekap Lintas Bulan, Grafik Tren (Harian/Mingguan/Bulanan), Donut Chart kategori, Proyeksi Akhir Bulan, Batas Aman Harian, dan Skor Kesehatan Finansial.
   - Di tab **Arus Kas**, uji pencarian, filter kategori/tipe, *swipe* ubah/hapus, serta ekspor laporan `.xlsx` atau `.csv`.

---

## Perilaku Saat Backend Tidak Aktif & Sinkronisasi Ulang

Saat aplikasi sudah masuk (*signed in*) lalu server `backend/cashflow_api.py` dimatikan atau koneksi terputus:
- **Perubahan tetap tercatat lokal:** Transaksi baru, suntingan, penghapusan, perubahan budget, dan preferensi dimasukkan ke antrean sinkronisasi berurutan (**FIFO**) dan disimpan secara persisten per akun (`localStorage` pada Web, atau `~/.pinot/pending_sync_<akun>.json` pada Desktop/Mobile) agar tidak hilang saat aplikasi ditutup dan dibuka kembali.
- **Pencegahan duplikasi:** Operasi tertunda yang belum dikirim digabungkan secara aman bila menyasar entitas yang sama (misalnya suntingan pada transaksi yang masih antre memperbarui payload aslinya, dan penghapusan transaksi yang belum pernah sampai ke server membatalkan antrean pembuatannya).
- **Status sinkronisasi di antarmuka:**
  - **Tersimpan di server** (`Saved on server`): seluruh perubahan sudah tersinkron dengan SQLite.
  - **Menunggu dikirim** (`Waiting to sync`): server belum terjangkau; perubahan tersimpan lokal di antrean.
  - **Gagal dikirim** (`Failed to send`): server menolak permintaan (misalnya validasi 4xx atau sesi 401 berakhir). Perubahan **tidak dihapus secara diam-diam**; pengguna dapat mencoba ulang atau membuangnya secara eksplisit bila memang tidak valid.
- **Cara mencoba lagi setelah koneksi pulih:**
  1. Jalankan kembali `python3 backend/cashflow_api.py`.
  2. Ketuk tombol **Coba Lagi** (`Retry`) pada banner sinkronisasi di bagian atas layar.
  3. Antrean akan dikirim berurutan hingga kosong, lalu data dan analitik disegarkan dari server.

---

## Transparansi Rumus Analitik (`backend/analytics_engine.py`)

Seluruh metrik analitik dihitung secara deterministik oleh backend Python menggunakan aritmetika Rupiah bulat (*integer*), dengan fallback perhitungan lokal di Flutter saat offline. Berikut rumus aktual, asumsi, dan keterbatasannya:

### 1. Grafik Tren (`compute_trend_bars`)
- **Daily (`daily`):** 7 hari berurutan yang berakhir pada hari ini (untuk bulan berjalan) atau hari terakhir bulan terpilih (untuk bulan lampau).
- **Weekly (`weekly`):** 4 blok tanggal tetap dalam bulan terpilih: `W1` (1-7), `W2` (8-14), `W3` (15-21), dan `W4` (22 hingga akhir bulan).
- **Monthly (`monthly`):** 6 bulan terakhir yang berakhir pada bulan terpilih.
- **Keterbatasan:** Pembagian mingguan memakai rentang tanggal tetap (bukan minggu ISO Senin-Minggu), sehingga blok `W4` bisa berisi 7 sampai 10 hari tergantung panjang bulan.

### 2. Proyeksi Pengeluaran Akhir Bulan (`compute_spending_forecast`)
- **Rumus aktual:**
  - `elapsed_days`: `max(1, tanggal_hari_ini)` untuk bulan berjalan; `days_in_month` untuk bulan lampau; `1` untuk bulan mendatang.
  - `remaining_days`: `max(0, days_in_month - tanggal_hari_ini)` untuk bulan berjalan; `0` untuk bulan lampau.
  - `daily_average_rp = round(monthly_expense_rp / elapsed_days)`
  - `projected_expense_rp = monthly_expense_rp + (daily_average_rp * remaining_days)` (jika `remaining_days > 0`, selain itu sama dengan `monthly_expense_rp`).
- **Asumsi & keterbatasan:** Mengasumsikan rata-rata pengeluaran harian bersifat linear/konstan hingga akhir bulan. Pengeluaran besar satu kali di awal bulan (seperti bayar kos atau UKT) dapat membuat proyeksi akhir bulan terlihat jauh lebih tinggi dari realisasi sebenarnya.

### 3. Batas Belanja Harian Aman (`safe_daily_spend_rp`)
- **Rumus aktual:**
  - `budget_remaining_rp = max(0, budget_limit_rp - monthly_expense_rp)`
  - Jika `budget_limit_rp > 0` dan `remaining_days > 0`: `safe_daily_spend_rp = budget_remaining_rp // max(1, remaining_days)` (pembagian bulat ke bawah).
  - Selain kondisi tersebut: `safe_daily_spend_rp = budget_remaining_rp`.
- **Asumsi & keterbatasan:** Bergantung pada nilai batas budget bulanan (`budget_limit_rp > 0`). Sisa hari dihitung dari `days_in_month - tanggal_hari_ini` (tidak termasuk hari ini); pada hari terakhir bulan (`remaining_days = 0`), nilainya sama dengan sisa budget.

### 4. Skor Kesehatan Finansial (`health_score`, rentang `0-100`)
- **Rumus aktual:**
  - Nilai dasar: `70`.
  - **Komponen rasio tabungan** (hanya dihitung bila `monthly_income_rp > 0`), dengan `savings_ratio = (monthly_income_rp - monthly_expense_rp) / monthly_income_rp`:
    - `>= 30%`: `+20`
    - `10%` sampai `< 30%`: `+10`
    - `0%` sampai `< 10%`: `+0`
    - `< 0%` (defisit): `-25`
  - **Komponen disiplin budget** (hanya dihitung bila `budget_limit_rp > 0`), dengan `usage = monthly_expense_rp / budget_limit_rp`:
    - `<= 75%`: `+10`
    - `> 75%` sampai `<= 100%`: `-5`
    - `> 100%` (melebihi budget): `-25`
  - Skor akhir dibatasi pada rentang `0..100` dengan kategori: `>= 80` **Excellent** (Sangat Baik), `>= 60` **Healthy** (Sehat), `>= 40` **Watchlist** (Perlu Perhatian), `< 40` **Critical** (Kritis).
- **Asumsi & keterbatasan:** Hanya mengevaluasi arus kas dan budget pada bulan terpilih. Jika belum ada pemasukan atau batas budget belum diatur, skor tetap berada di sekitar nilai dasar `70` dan tidak merepresentasikan kondisi aset, utang, atau dana darurat pengguna.

### 5. Insight Otomatis (`generate_smart_insight`)
- **Cara kerja:** Evaluasi aturan deterministik (`if/elif`) berdasarkan surplus/defisit bulanan (`net_cashflow_rp`), kategori pengeluaran terbesar (`category_breakdown[0]`), sisa hari, dan batas budget. Saat terjadi defisit, sistem menghitung contoh penghematan `15%` dari kategori pengeluaran terbesar.
- **Keterbatasan:** Bukan model *machine learning* atau penasihat keuangan profesional, melainkan ringkasan berbasis aturan dari transaksi bulan terpilih.

### 6. Rekap Lintas Bulan (`compute_cross_month_recap`)
- **Cara kerja:** Mengagregasi pemasukan, pengeluaran, arus kas bersih (`income - expense`), dan rasio tabungan untuk 6 bulan terakhir (atau 2-12 bulan), lalu membandingkan bulan terpilih dengan bulan sebelumnya (*Month-over-Month*). Persentase perubahan bernilai `null` jika nilai bulan sebelumnya `<= 0`.

---

## Ringkasan Endpoint API Python

Semua endpoint selain `/api/health` dan rute `/api/auth/*` (kecuali `/api/auth/logout`) memerlukan header `Authorization: Bearer <token>`.

- `GET  /api/health`: Status server Python dan SQLite.
- `POST /api/auth/register`, `POST /api/auth/login`, `POST /api/auth/logout`: Registrasi, masuk, dan cabut sesi bearer token.
- `POST /api/auth/change-password`: Ubah sandi akun yang sedang masuk (memerlukan `current_password` dan `new_password`; sesi lain otomatis dicabut).
- `POST /api/auth/delete-account`: Hapus akun beserta seluruh datanya secara permanen (memerlukan `password`).
- `POST /api/auth/forgot-password`, `POST /api/auth/reset-password`: Endpoint pemulihan sandi. Secara default mengembalikan `recovery_available: false` karena pengiriman email belum tersedia. Mode kode lokal (`PINOT_DEMO_RECOVERY_CODES=1`) hanya untuk pengujian lokal terisolasi dan tidak diaktifkan pada penggunaan normal.
- `GET  /api/bootstrap?year=2026&month=12&period=weekly`: Snapshot profil, preferensi, target tabungan, transaksi, kategori, dan analitik.
- `GET/POST /api/profile`: Baca/ubah nama pengguna, budget, ambang batas alert, dan preferensi.
- `GET/POST /api/categories`: Daftar dan tambah kategori kustom.
- `PUT/DELETE /api/categories/<id>`: Ubah nama atau hapus kategori kustom. Jika kategori dipakai transaksi, `DELETE` memerlukan `?reassign_to=<id kategori lain bertipe sama>`.
- `GET/POST /api/savings-goals`, `PUT/DELETE /api/savings-goals/<id>`, `POST /api/savings-goals/<id>/contribute`: CRUD target tabungan dan kontribusi saldo.
- `GET/POST /api/transactions`, `PUT/DELETE /api/transactions/<id>`: Daftar, filter, pencarian, tambah, ubah, dan hapus transaksi.
- `POST /api/budget`: Perbarui batas budget bulanan.
- `GET  /api/summary`, `GET /api/analytics`: Ringkasan bulanan, tren, rekap lintas bulan, proyeksi, batas harian aman, dan skor kesehatan.
- `GET  /api/analytics/insights-pro`, `GET /api/analytics/streak`, `POST /api/analytics/what-if`: Analitik perilaku lanjutan (7-day streak, no-spend days, simulasi penghematan What-If, deteksi transaksi berulang/anomali, dan alokasi 50/30/20).
- `POST /api/parse-qris`: Ekstraksi merchant, nominal, metode pembayaran, dan kategori dari teks struk.
- `POST /api/scan-receipt`: OCR gambar/PDF struk (base64) + parsing draft.
- `GET  /api/export.csv`, `GET /api/export.xlsx`, `GET /api/report.txt`: Ekspor laporan CSV tersanitasi, Excel multi-sheet, dan laporan teks bulanan.

---

## Menjalankan Pengujian Otomatis

**Pengujian Backend Python (`unittest`):**
```bash
python3 -m unittest backend.test_cashflow_api backend.test_insights_engine backend.test_account_settings -v
```

**Pengujian Antarmuka & Store Flutter:**
```bash
cd frontend/pinot_app
flutter test
```

---

## Struktur Repositori

```text
PINOT/
├── README.md                                 # Dokumentasi utama proyek
├── Dockerfile                                # Container backend Python 3.12 + tesseract-ocr
├── render.yaml                               # Konfigurasi deployment backend di Render
├── vercel.json                               # Konfigurasi build statis Flutter Web di Vercel
├── .vercelignore                             # Mengecualikan berkas non-web saat build Vercel
├── scripts/vercel_build.sh                   # Script instalasi Flutter & build web untuk Vercel
├── docs/assets/                              # Logo PINOT, foto tim, dan tangkapan layar UI untuk README
├── app.py                                    # Aplikasi Flask opsional (rute web & auth blueprint)
├── requirements.txt                          # Dependensi Flask opsional
├── backend/                                  # Mesin utama Python (API, Auth, OCR, Analitik, SQLite)
│   ├── __init__.py
│   ├── cashflow_api.py                       # Server REST API, SQLite Repository & ekspor CSV/XLSX
│   ├── analytics_engine.py                   # Kalkulator tren, rekap lintas bulan, proyeksi & insight
│   ├── insights_engine.py                    # 7-day streak, What-If simulator, recurring/anomali & 50/30/20
│   ├── auth_engine.py                        # Autentikasi PBKDF2-SHA256, sesi bearer, ganti sandi & hapus akun
│   ├── auth_routes.py                        # Blueprint autentikasi Flask (/api/auth)
│   ├── db.py                                 # Helper SQLite lama (tidak dipakai route auth aktif)
│   ├── qris_parser.py                        # Parser teks struk QRIS/transfer/kasir & klasifikasi kategori
│   ├── ocr_engine.py                         # Mesin OCR gambar & PDF (Apple Vision / Windows WinRT / Tesseract)
│   ├── macos_ocr.swift                       # Script Swift Apple Vision & PDFKit untuk OCR macOS
│   ├── windows_ocr.ps1                       # Script PowerShell Windows Native OCR (WinRT) untuk Windows 10/11
│   ├── sound_synth.py                        # Synthesizer efek suara .wav murni Python (math/wave)
│   ├── cli.py                                # CLI Python murni untuk laporan, insights & manajemen kas
│   ├── test_cashflow_api.py                  # Unit test API, CRUD, OCR, parser & ekspor Python
│   ├── test_insights_engine.py               # Unit test insights pro, streak, what-if, parser & sound synth
│   └── test_account_settings.py              # Unit test ganti sandi, hapus akun & kelola kategori kustom
└── frontend/
    └── pinot_app/                            # Aplikasi Flutter lintas platform
        ├── pubspec.yaml
        ├── lib/
        │   ├── main.dart                     # Entry point, tema Material Dark Mode & Welcome Page
        │   ├── app_locale.dart               # Pengaturan bahasa (ID/EN), format tanggal & label kategori
        │   ├── login_page.dart               # Halaman Masuk & Daftar (terhubung ke Python Auth)
        │   ├── forgot_password.dart          # Informasi status pemulihan kata sandi (jujur sesuai backend)
        │   ├── main_shell.dart               # Navigasi dock 3-tab, Pengaturan, Onboarding & Banner Sinkronisasi
        │   ├── settings_account_tools.dart   # Dialog ubah sandi, hapus akun & kelola kategori kustom
        │   ├── settings_information_page.dart# Halaman informasi aplikasi & privasi di Pengaturan
        │   ├── home_page.dart                # Beranda, Privacy Eye, Streak, What-If, Donut Chart & Savings Goals
        │   ├── cash_flow_page.dart           # Buku kas bulanan, pencarian, filter, sort, swipe actions & ekspor
        │   ├── transaction_sheets.dart       # Form Transaksi (kalkulator mini), Scanner Struk OCR/QRIS & Ekspor
        │   ├── cashflow_store.dart           # State management, antrean sinkronisasi persisten FIFO & API
        │   ├── sync_storage_io.dart          # HTTP, file picker & persistensi antrean untuk Desktop/Mobile
        │   ├── sync_storage_web.dart         # Fetch HTTP, Web Audio synth, download & localStorage untuk Web
        │   ├── sync_storage_stub.dart        # Stub adapter lintas platform
        │   ├── pinot_motion.dart             # Komponen animasi & transisi GPU-friendly
        │   ├── pinot_toast.dart              # Notifikasi toast melayang minimalis dengan Undo & auto-dismiss
        │   ├── pinot_icons.dart              # Ikon vektor kustom
        │   └── pinot_logo.dart               # Komponen logo PINOT
        └── test/
            ├── home_cashflow_test.dart       # Unit test format Rupiah, store & analitik
            ├── quick_presets_and_advice_test.dart # Test 1-Tap kustom persisten, scroll Smart Advice & sync banner
            ├── sync_queue_test.dart          # Unit test antrean sinkronisasi persisten FIFO
            ├── settings_account_tools_test.dart # Unit/widget test ubah sandi, hapus akun & kelola kategori
            ├── settings_information_test.dart# Widget test halaman informasi pengaturan
            └── widget_test.dart              # Widget test tampilan awal, Dark Mode, pemulihan & scanner struk
```

---

## Catatan Privasi Data
Seluruh contoh transaksi, akun demo, dan contoh struk QRIS di dalam dokumentasi maupun pengujian repositori ini merupakan 100% data sintetis. Tidak ada data demo yang dimasukkan otomatis ke akun pengguna nyata saat registrasi.
