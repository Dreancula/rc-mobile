# LAPORAN PROYEK SEMESTER 5

**JUDUL PROYEK:**  
**PENGEMBANGAN APLIKASI E-COMMERCE "REPUBLIK CASUAL" BERBASIS FLUTTER DENGAN INTEGRASI CLOUD SUPABASE, SISTEM GARANSI QR CODE, GOOGLE GEMINI AI, DAN SINKRONISASI GOOGLE SHEETS**

---

**Disusun Oleh:**  
Nama : [Isi Nama Lengkap Anda]  
NIM : [Isi NIM Anda]  
Kelas : [Isi Kelas Anda]  
Program Studi : [Isi Program Studi Anda]  
Universitas : [Isi Nama Kampus Anda]  

**Tahun Akademik 2026**

---

## DAFTAR ISI

- **BAB I: PENDAHULUAN**
- **BAB II: LANDASAN TEORI & TEKNOLOGI**
- **BAB III: ANALISIS DAN PERANCANGAN SISTEM**
- **BAB IV: IMPLEMENTASI DAN PENGUJIAN**
- **BAB V: PENUTUP**

---

# BAB I: PENDAHULUAN

## 1.1 Latar Belakang
Perkembangan industri *e-commerce* di Indonesia mendorong pelaku usaha mikro, kecil, dan menengah (UMKM), khususnya di sektor fesyen *streetwear* dan *casual*, untuk memiliki platform penjualan digital yang terintegrasi. Dalam praktiknya, pengelolaan toko daring masih sering menghadapi beberapa kendala operasional, antara lain:
1. **Ketergantungan pada pencatatan manual atau penyimpanan lokal**, sehingga data transaksi, stok, dan akun pelanggan sulit disinkronkan secara *real-time* antar perangkat Admin dan Pembeli.
2. **Risiko kecurangan klaim retur/komplain**, karena tidak adanya mekanisme verifikasi fisik saat paket diterima oleh pembeli, serta admin harus memeriksa foto bukti kerusakan secara manual satu per satu.
3. **Keterbatasan layanan pelanggan dan rekomendasi gaya**, di mana pembeli sering menanyakan ketersediaan stok per ukuran atau meminta rekomendasi padu padan pakaian di luar jam kerja admin.
4. **Proses rekapitulasi laporan keuangan**, yang masih membutuhkan penyalinan manual ke spreadsheet untuk kebutuhan analisis penjualan.

Untuk menjawab permasalahan tersebut, dikembangkan aplikasi **Republik Casual Mobile v2** berbasis Flutter yang berjalan di platform Android maupun Web/Desktop. Aplikasi ini mengintegrasikan basis data cloud **Supabase**, sistem verifikasi email **Real Gmail OTP**, fitur **Smart Packaging QR & Garansi Retur 7 Hari**, **5 modul Kecerdasan Buatan (Google Gemini AI)**, sistem **Referral Code**, serta sinkronisasi laporan keuangan otomatis ke **Google Sheets**.

## 1.2 Rumusan Masalah
1. Bagaimana merancang dan membangun aplikasi *e-commerce* lintas perangkat (*multi-device*) yang terhubung ke basis data cloud Supabase secara *real-time*?
2. Bagaimana mengimplementasikan sistem verifikasi penerimaan paket fisik menggunakan stiker QR Code untuk mengaktifkan garansi retur 7 hari?
3. Bagaimana memanfaatkan Google Gemini AI untuk membantu pembeli (*AI Stylist*, *AI Shop Assistant 24/7*, *AI Visual Search*) dan membantu admin (*AI Business Analyst*, *AI Auto-Triage Komplain*)?
4. Bagaimana mengotomatisasi pengiriman kode OTP ke Gmail asli serta mendorong laporan keuangan admin ke Google Sheets tanpa duplikasi data?

## 1.3 Tujuan Proyek
1. Menghasilkan aplikasi *e-commerce* **Republik Casual** dengan mode ganda (**Customer** dan **Admin Panel**) yang siap digunakan pada perangkat Android (`.apk`) maupun Web/Desktop.
2. Menerapkan sistem keamanan akun berbasis **Real Gmail OTP** serta sistem **Kode Referral** lintas perangkat yang memberikan notifikasi dan reward otomatis kepada pengundang maupun pengguna baru.
3. Mengoptimalkan proses pengiriman dan purnajual melalui cetak label thermal PDF (100×150 mm), pemindaian QR Code kemasan (kamera langsung & foto galeri), serta validasi keluhan otomatis berbasis **Gemini Vision**.
4. Mempermudah pelaporan bisnis admin melalui fitur **Analisa AI** dan sinkronisasi **3 Tab Google Sheets** (*Ringkasan Eksekutif, Rincian Transaksi, Garansi & Kemasan QR*).

## 1.4 Batasan Masalah
1. Metode pembayaran yang didukung pada proses *checkout* adalah **Dompet Digital RC** (Saldo & Poin) dan **COD (Bayar di Tempat)**.
2. Kecerdasan buatan menggunakan **Google Gemini API (`gemini-2.5-flash`)** dengan metode *text generation*, *structured JSON output*, dan *multimodal vision*.
3. Pengiriman email OTP dan sinkronisasi Google Sheets memanfaatkan **Google Apps Script Web App** sebagai *webhook* tanpa biaya server tambahan.

---

# BAB II: LANDASAN TEORI & TEKNOLOGI

## 2.1 Flutter & Dart
Flutter adalah *framework* pengembangan antarmuka pengguna (*UI toolkit*) sumber terbuka dari Google menggunakan bahasa pemrograman **Dart**. Dengan satu basis kode (*single codebase*), aplikasi Republik Casual dapat dikompilasi menjadi aplikasi Android (`.apk`) maupun aplikasi Web.

## 2.2 Supabase (Cloud PostgreSQL) & Hive
- **Supabase** digunakan sebagai *backend-as-a-service* berbasis PostgreSQL untuk menyimpan data secara terpusat (*cloud*), sehingga akun, produk, pesanan, voucher, referral, komplain, dan notifikasi dapat diakses secara sinkron dari berbagai perangkat berbeda.
- **Hive** digunakan sebagai *local cache* ringan di perangkat untuk menyimpan sesi login aktif dan mempercepat pemuatan antarmuka.

## 2.3 Google Gemini AI (`gemini-2.5-flash`)
Google Gemini API dimanfaatkan untuk memproses pemahaman bahasa alami dan analisis visual gambar (*multimodal*). Pada aplikasi ini, Gemini berperan dalam lima fitur utama: peracik gaya pakaian (*AI Stylist*), asisten toko 24/7 (*AI Shop Assistant*), pencarian visual mirip *Pinterest Lens* (*AI Visual Search*), analis laporan keuangan (*AI Business Analyst*), serta pemeriksa bukti foto komplain (*AI Auto-Triage*).

## 2.4 QR Code, PDF Thermal, & Google Apps Script
- **`mobile_scanner` & `zxing2`**: Digunakan untuk membaca kode QR pada stiker kemasan paket baik melalui kamera *real-time* maupun pemindaian file foto dari galeri secara lintas platform.
- **`pdf` & `printing`**: Digunakan admin untuk mencetak label pengiriman ukuran thermal standar **100×150 mm** yang memuat barcode Code-128 nomor resi dan QR Code aktivasi garansi.
- **Google Apps Script**: Berfungsi sebagai *webhook* gratis untuk mengirimkan email HTML OTP 6 digit ke Gmail pengguna serta melakukan operasi *upsert* (anti-duplikat) data transaksi ke Google Sheets.

---

# BAB III: ANALISIS DAN PERANCANGAN SISTEM

## 3.1 Arsitektur Sistem

```text
+-----------------------------------+       +-----------------------------------+
|     Aplikasi Flutter (HP User)    |       |   Aplikasi Flutter (Admin/Web)    |
|  - Katalog, Checkout, Referral    |       |  - Manajemen Order & Label PDF    |
|  - Scan QR Garansi & Komplain     |       |  - Laporan Keuangan & Komplain    |
|  - AI Stylist, Chat AI, AI Lens   |       |  - AI Business Analyst            |
+-----------------+-----------------+       +-----------------+-----------------+
                  |                                           |
                  +---------------------+---------------------+
                                        |
         +------------------------------+------------------------------+
         |                              |                              |
         v                              v                              v
+------------------+         +---------------------+       +-----------------------+
|  Supabase Cloud  |         |  Google Gemini API  |       |  Google Apps Script   |
|  (PostgreSQL)    |         | (gemini-2.5-flash)  |       | - Webhook Gmail OTP   |
| - app_users      |         | - Text & JSON Gen   |       | - Webhook Google      |
| - products/cats  |         | - Vision Analysis   |       |   Sheets (3 Tab Sync) |
| - orders         |         +---------------------+       +-----------------------+
| - complaints     |
| - vouchers       |
| - referral_claims|
| - notifications  |
+------------------+
```

## 3.2 Perancangan Basis Data (Supabase)

| Nama Tabel | Kolom Utama | Fungsi |
| :--- | :--- | :--- |
| `app_users` | `email` (PK), `id`, `name`, `password`, `role`, `wallet_balance`, `points`, `referral_code`, `referred_by`, `redeemed_vouchers` | Menyimpan akun pengguna/admin, saldo dompet, poin, dan kode referral unik. |
| `categories` | `id` (PK), `name`, `icon_path` | Menyimpan daftar kategori produk fesyen toko. |
| `products` | `id` (PK), `name`, `price`, `category`, `description`, `available_sizes`, `stock_per_size`, `is_active` | Menyimpan katalog produk beserta stok detail per ukuran (`S`, `M`, `L`, `XL`). |
| `orders` | `id` (PK), `order_number`, `user_id`, `items`, `total_price`, `payment_method`, `status`, `tracking_number`, `qr_token`, `manual_code`, `is_verified`, `warranty_expires_at`, `return_status` | Menyimpan transaksi, resi otomatis, token verifikasi QR, dan masa berlaku garansi 7 hari. |
| `complaints` | `id` (PK), `order_id`, `order_number`, `user_email`, `description`, `photos`, `ai_triage`, `status`, `refund_amount` | Menyimpan pengajuan komplain pembeli beserta hasil analisa **AI Auto-Triage**. |
| `vouchers` | `id` (PK), `name`, `discount_percent`, `is_active`, `is_point_exchange`, `point_cost`, `owner_email` | Menyimpan voucher promo toko, voucher tukar poin, dan voucher reward referral. |
| `referral_claims` | `id` (PK), `referral_code`, `owner_email`, `claimer_email` | Mencatat riwayat klaim referral antar pengguna dan mencegah klaim berulang. |
| `notifications` | `id` (PK), `title`, `body`, `type`, `order_id`, `recipient`, `is_read`, `created_at` | Menyimpan notifikasi pesanan dan notifikasi reward referral lintas perangkat. |
| `otp_codes` | `email`, `code`, `expires_at` | Menyimpan kode OTP 6 digit sementara (berlaku 5 menit) untuk verifikasi email. |

### 3.2.1 Diagram Entity Relationship (ERD)

```mermaid
erDiagram
    app_users ||--o{ orders : "melakukan (user_id)"
    app_users ||--o{ complaints : "mengajukan (user_email)"
    app_users ||--o{ vouchers : "memiliki (owner_email)"
    app_users ||--o{ notifications : "menerima (recipient)"
    app_users ||--o{ otp_codes : "verifikasi (email)"
    app_users ||--o{ referral_claims : "mengundang (owner_email)"
    app_users ||--o| referral_claims : "mengklaim (claimer_email)"

    categories ||--o{ products : "mengelompokkan (category)"
    orders ||--o{ complaints : "dikomplain (order_id)"
    orders }o--|{ products : "memuat item (items JSONB)"

    app_users {
        text email PK
        text id
        text name
        text password
        text role
        boolean is_active
        boolean is_email_verified
        double wallet_balance
        int points
        text referral_code UK
        text referred_by
        jsonb redeemed_vouchers
    }

    categories {
        text id PK
        text name
        text icon_path
    }

    products {
        text id PK
        text name
        double price
        text category
        text description
        jsonb available_sizes
        jsonb stock_per_size
        boolean is_active
    }

    orders {
        text id PK
        text order_number
        text user_id FK
        jsonb items
        double total_price
        text payment_method
        text status
        text tracking_number
        text qr_token
        text manual_code
        boolean is_verified
        timestamptz warranty_expires_at
        text return_status
    }

    complaints {
        text id PK
        text order_id FK
        text order_number
        text user_email FK
        text description
        jsonb photos
        jsonb ai_triage
        text status
        double refund_amount
    }

    vouchers {
        text id PK
        text name
        double discount_percent
        boolean is_active
        boolean is_point_exchange
        int point_cost
        text owner_email FK
    }

    referral_claims {
        text id PK
        text referral_code
        text owner_email FK
        text claimer_email UK
        timestamptz created_at
    }

    notifications {
        text id PK
        text title
        text body
        text type
        text order_id
        text recipient
        boolean is_read
        timestamptz created_at
    }

    otp_codes {
        text email
        text code
        timestamptz expires_at
    }
```

### 3.2.2 Alur Pergerakan Data Database
1. **Registrasi & OTP (`app_users` ↔ `otp_codes`):** Saat pengguna mendaftar, data disimpan ke `app_users` (beserta `referral_code` unik otomatis), lalu kode OTP 6 digit disimpan di `otp_codes` (berlaku 5 menit) sebelum diverifikasi.
2. **Referral & Reward (`app_users` ↔ `referral_claims` ↔ `vouchers` ↔ `notifications`):** Ketika pengguna baru mengklaim kode referral, sistem mencatat relasi di `referral_claims` (`claimer_email` unik agar tidak bisa klaim 2x), menambah `+50 points` pada pemilik kode di `app_users`, membuat voucher 15% di `vouchers` untuk kedua pihak, serta mengirim notifikasi dua arah ke tabel `notifications`.
3. **Katalog & Transaksi (`categories` → `products` → `orders`):** Produk dikelompokkan berdasarkan `categories`. Saat *checkout*, sistem membuat baris baru di `orders` lengkap dengan `qr_token` dan `manual_code`, serta memotong `wallet_balance` pada `app_users` jika pembayaran menggunakan Dompet Digital RC.
4. **Garansi QR & Komplain AI (`orders` → `complaints`):** Setelah pembeli memindai QR stiker kemasan, kolom `is_verified` dan `warranty_expires_at` (+7 hari) pada `orders` diperbarui. Jika pembeli mengajukan komplain dalam masa garansi, data beserta `ai_triage` dari Gemini Vision disimpan di `complaints` yang terhubung ke `orders.id` dan `app_users.email`.

## 3.3 Alur Bisnis Utama

### A. Alur Verifikasi Penerimaan Paket & Garansi 7 Hari
1. Pembeli melakukan *checkout* menggunakan **Dompet Digital RC** atau **COD**. Sistem otomatis membuat `qr_token` dan `manual_code` (`VERIF-XXXX`).
2. Admin memproses pesanan dan menekan tombol **Kirim** -> nomor resi dibuat otomatis (`RC-TRK-...`) dan Admin dapat mencetak **Label Pengiriman Thermal PDF (100×150 mm)** yang berisi Barcode Resi dan Stiker QR.
3. Admin tidak diperbolehkan menandai pesanan sebagai *Selesai*; konfirmasi penerimaan wajib dilakukan oleh pembeli.
4. Saat paket tiba, pembeli membuka **Riwayat Pesanan** -> klik **Konfirmasi & Garansi** -> memindai QR stiker paket (**Kamera** / **Foto Galeri** / **Kode Manual**).
5. Jika kode cocok, pesanan berstatus **Selesai** dan **Garansi Retur 7 Hari aktif**. Jika bungkus paket terlanjur dibuang, pembeli tetap dapat menyelesaikan pesanan namun hak komplain/retur dinonaktifkan.

### B. Alur Kode Referral & Notifikasi Dua Arah
1. Setiap akun memiliki kode referral unik (contoh: `RC-DEAN7791`).
2. Pengguna baru di perangkat lain dapat memasukkan kode tersebut saat **Register** atau melalui menu **Voucher -> Klaim 15%**.
3. Sistem memvalidasi kode di Supabase:
   - **Pemakai Kode** langsung mendapat **Voucher Diskon 15% (`PROMO REFERRAL 15%`)** dan popup konfirmasi.
   - **Pemilik Kode** otomatis mendapat **+50 Poin RC**, **Voucher Diskon 15% (`REWARD AJAK TEMAN 15%`)**, serta notifikasi rincian reward yang tersinkron ke perangkatnya.

---

# BAB IV: IMPLEMENTASI DAN PENGUJIAN

## 4.1 Implementasi Antarmuka Pengguna (User)

### 1. Autentikasi, Real Gmail OTP, & Kode Referral
Aplikasi menerapkan registrasi dengan validasi email nyata menggunakan OTP 6 digit yang dikirim langsung ke kotak masuk Gmail pengguna, serta dukungan klaim kode referral antar perangkat.

> **[TEMPEL SCREENSHOT: Halaman Register (dengan kolom Kode Referral) + Halaman Input OTP + Email OTP yang masuk di Inbox Gmail]**

> **[TEMPEL SCREENSHOT: Halaman Voucher & Referral pada HP 1 dan HP 2 + Popup Reward & Notifikasi Referral]**

### 2. Katalog, Keranjang, & Checkout (Dompet RC & COD)
Pembeli dapat menjelajahi produk, memilih ukuran, menggunakan voucher diskon (termasuk voucher referral 15%), serta membayar menggunakan **Dompet Digital RC** atau **COD**.

> **[TEMPEL SCREENSHOT: Halaman Home, Detail Produk, & Halaman Checkout (menunjukkan Dompet Digital RC dan COD)]**

### 3. Pemindaian QR Kemasan & Garansi Retur 7 Hari
Pembeli mengonfirmasi penerimaan paket menggunakan fitur kamera pemindai QR (*hanya membaca format QR Code di dalam kotak bidik*), pembacaan foto galeri, atau input kode manual.

> **[TEMPEL SCREENSHOT: Layar Scan Kamera QR Stiker Paket + Modal Konfirmasi Penerimaan + Kartu Pesanan dengan Badge Garansi 7 Hari Aktif]**

---

## 4.2 Implementasi 5 Fitur Kecerdasan Buatan (Google Gemini AI)

### 1. AI Stylist (Mix & Match Outfit)
Pembeli memasukkan jenis kelamin, berat badan, gaya (*Casual, Formal, Sporty, Streetwear*), serta opsi tambahan (tinggi badan, preferensi fit, budget, dan acara). Gemini AI meracik kombinasi produk yang tersedia stoknya beserta rekomendasi ukuran.

> **[TEMPEL SCREENSHOT: Halaman AI Stylist (Input & Hasil Rekomendasi Mix & Match Gemini AI)]**

### 2. AI Shop Assistant 24/7 (Chat)
Asisten virtual pada menu Chat terhubung ke data katalog, stok per ukuran, voucher aktif, saldo dompet/poin, dan riwayat pesanan pembeli secara *real-time*, dengan tombol beralih ke **Chat Admin** kapan saja.

> **[TEMPEL SCREENSHOT: Halaman Chat Asisten AI 24/7 menjawab pertanyaan stok & status pesanan]**

### 3. AI Visual Search (Pinterest Lens Style)
Pembeli dapat memfoto atau mengunggah foto referensi pakaian di kolom pencarian (**AI Lens**). Gemini Vision mendeteksi jenis pakaian dan mencocokkannya dengan produk di toko, atau memberi tahu secara jujur jika belum tersedia beserta alternatif gayanya.

> **[TEMPEL SCREENSHOT: Halaman Search AI Lens (Upload Foto Referensi & Hasil Pencocokan Produk)]**

### 4. AI Business & Financial Analyst (Admin)
Pada menu Laporan Admin, tombol **AI** menganalisis omset, metode pembayaran, produk terlaris, stok kritis, dan tingkat retur untuk menghasilkan ringkasan eksekutif serta 3 rekomendasi strategi bisnis.

> **[TEMPEL SCREENSHOT: Halaman Laporan Admin & Sheet Hasil Analisa AI Business Analyst]**

### 5. AI Auto-Triage Foto Komplain/Retur
Saat pembeli mengajukan komplain dengan foto bukti, Gemini Vision mengecek kesesuaian foto terhadap produk yang dibeli dan keluhan yang ditulis, lalu menampilkan skor (%) serta rekomendasi (*Layak Disetujui / Perlu Tinjauan Manual / Kurang Bukti*) di panel Admin.

> **[TEMPEL SCREENSHOT: Form Komplain User + Tampilan Kartu "Hasil Analisa AI Auto-Triage" di Panel Admin]**

---

## 4.3 Implementasi Panel Admin, Label PDF, Google Sheets, & Supabase

### 1. Manajemen Pesanan & Label Pengiriman Thermal PDF
Admin memproses pesanan dan mencetak label pengiriman ukuran 100×150 mm yang memuat Barcode Resi otomatis serta Stiker QR Verifikasi Paket.

> **[TEMPEL SCREENSHOT: Halaman Manajemen Transaksi Admin + Hasil PDF Label Pengiriman QR]**

### 2. Sinkronisasi Laporan Keuangan ke Google Sheets (3 Tab Anti-Duplikat)
Dengan satu klik tombol **Sheets -> Push Sekarang**, aplikasi menampilkan animasi progress, mengirim data transaksi dengan metode *Smart Upsert* (anti-duplikat) ke **3 Tab** (*Ringkasan Eksekutif, Rincian Transaksi, Garansi & Kemasan QR*), lalu otomatis membuka spreadsheet.

> **[TEMPEL SCREENSHOT: Dialog Push Google Sheets (Animasi Loading) + Tampilan 3 Tab di Google Spreadsheet]**

### 3. Basis Data Cloud Supabase
Seluruh data transaksi, akun pengguna, komplain, voucher, dan notifikasi tersimpan dan tersinkronisasi secara langsung di Supabase.

> **[TEMPEL SCREENSHOT: Supabase Table Editor (`orders`, `app_users`, `complaints`, `vouchers`, `notifications`)]**

---

## 4.4 Tabel Pengujian Sistem (*Black-Box Testing*)

| No | Skenario Pengujian | Hasil yang Diharapkan | Status |
| :-: | :--- | :--- | :-: |
| 1 | Registrasi user baru & verifikasi OTP Gmail | Email berisi 6-digit OTP masuk ke inbox Gmail asli; akun terverifikasi di Supabase. | ✅ Berhasil |
| 2 | Klaim kode referral antar 2 perangkat berbeda | Pemakai kode mendapat Voucher 15% & popup; pemilik kode mendapat +50 Poin, Voucher 15%, & notifikasi reward. | ✅ Berhasil |
| 3 | Checkout menggunakan Dompet Digital RC / COD | Pesanan tersimpan di Supabase, saldo terpotong (jika Dompet RC), dan `qr_token` + `manual_code` terbentuk. | ✅ Berhasil |
| 4 | Admin kirim pesanan & cetak Label PDF | Nomor resi terbentuk otomatis (`RC-TRK-...`); PDF label 100×150 mm menampilkan barcode resi & QR paket. | ✅ Berhasil |
| 5 | User scan QR kemasan (Kamera / Galeri / Manual) | Scanner hanya membaca QR Code; jika sesuai, status berubah *Selesai* dan garansi retur 7 hari aktif. | ✅ Berhasil |
| 6 | Pengajuan komplain + AI Auto-Triage | Foto bukti dianalisa Gemini Vision; skor & rekomendasi AI tampil di halaman Komplain Admin. | ✅ Berhasil |
| 7 | Pengujian AI Stylist, AI Chat 24/7, & AI Visual Search | AI memberikan rekomendasi outfit stok aktif, menjawab stok/resi asli, dan mencocokkan foto referensi. | ✅ Berhasil |
| 8 | Analisa AI Laporan & Push ke Google Sheets | AI menampilkan ringkasan strategi bisnis; Push Sheets menyinkronkan 3 Tab tanpa duplikasi lalu membuka link spreadsheet. | ✅ Berhasil |

---

# BAB V: PENUTUP

## 5.1 Kesimpulan
1. Aplikasi *e-commerce* **Republik Casual Mobile v2** berhasil dibangun menggunakan Flutter dengan integrasi penuh ke **Supabase Cloud**, sehingga seluruh data akun, katalog, pesanan, komplain, voucher, referral, dan notifikasi dapat berjalan sinkron antar perangkat Android dan Web/Desktop.
2. Sistem **Smart Packaging QR & Garansi 7 Hari** beserta **AI Auto-Triage Komplain** memberikan perlindungan transaksi yang lebih adil bagi penjual maupun pembeli melalui verifikasi fisik paket dan analisis bukti foto otomatis.
3. Integrasi **Google Gemini AI** pada 5 fitur utama serta otomatisasi **Real Gmail OTP** dan **Multi-Tab Google Sheets** terbukti meningkatkan efisiensi operasional admin dan pengalaman berbelanja pengguna.

## 5.2 Saran Pengembangan
1. Menambahkan integrasi *payment gateway* otomatis (seperti Midtrans atau Xendit) untuk memperluas metode pembayaran instan di masa mendatang.
2. Mengaktifkan unggah bukti **video unboxing** ke *Supabase Storage Bucket* (`return-proofs`) beserta pemutar video di panel Admin sebagai penguat bukti retur barang.
3. Mengoptimalkan manajemen API key di sisi *backend/edge function* apabila aplikasi dipublikasikan secara komersial ke Play Store.
