# 📋 Blueprint Perencanaan Aplikasi: Republik Casual (Semester 5)

Dokumen ini memuat arsitektur, rencana fitur, dan roadmap implementasi untuk pengembangan aplikasi **Republik Casual Mobile v2** berbasis Flutter dan Supabase Cloud Database.

---

## 🎯 Fokus Utama Pengembangan

1. **Sistem Phygital Proof of Delivery & Digital Warranty (QR Code Paket):**
   * Mengonfirmasi penerimaan fisik barang dengan scan QR code khusus pada kemasan paket.
   * Hanya akun pemesan (verifikasi akun login) yang berhak melakukan scan & konfirmasi penerimaan.
   * Aktivasi garansi 7 hari otomatis sejak paket di-scan.
   * Syarat pengajuan retur/komplain wajib melampirkan video unboxing sebelum garansi 7 hari berakhir.
   * Akses cetak/unduh Digital Invoice langsung melalui QR tersebut.
2. **Real Gmail OTP Verification (100% Gratis):**
   * Mengganti verifikasi mockup/gimmick menjadi pengiriman kode OTP 6-digit ke inbox Gmail asli pengguna.
   * Digunakan untuk registrasi, verifikasi nomor/akun, dan reset password.
3. **Sinkronisasi Laporan Keuangan ke Google Sheets:**
   * Fitur di panel Admin untuk mendorong (*push*) data transaksi dan rekap pendapatan langsung ke spreadsheet Google Sheets secara real-time / on-demand.
   * Format otomatis tersusun rapi: Tanggal, No Order, Customer, Item, Omset/Total, Metode Bayar, dan Status Transaksi.

---

## 🔐 Bagian 1: Solusi Real Gmail OTP (100% Gratis)

Untuk mengirim kode OTP ke email Gmail asli tanpa biaya langganan, ada **2 alternatif gratis terbaik**:

### Alternatif A: Supabase Auth Email OTP + Resend / Gmail SMTP (Rekomendasi Utama)
* **Mekanisme:** Menggunakan API bawaan `supabase.auth.signInWithOtp(email: ...)` dan `supabase.auth.verifyOTP(...)`.
* **Biaya:** **Gratis Rp 0,-**.
* **Penyedia SMTP:**
  * **Pilihan 1: Google App Password (SMTP Gmail Gratis):** Menggunakan akun Gmail toko (misal `republikcasual.store@gmail.com`) dengan App Password 16 digit. Kuota: **500 email per hari**.
  * **Pilihan 2: Resend Free Tier:** Layanan pengiriman email modern, gratis **3.000 email/bulan** (100 email/hari), delivery super cepat (< 2 detik).
* **Keuntungan:** Tidak perlu buat backend terpisah, token generation dan rate-limiting sudah di-handle aman oleh Supabase.

### Alternatif B: Direct SMTP via Dart Package (`mailer`)
* Menggunakan package `mailer` di Flutter untuk mengirim email langsung lewat server Google SMTP `smtp.gmail.com:587`.
* Generator 6-digit angka diacak dari aplikasi dan diverifikasi ke database Supabase.

---

## 📦 Bagian 2: Arsitektur Fitur QR Code Kemasan & Garansi

### 1. Alur Pemesanan & Cetak Stiker QR (Sisi Admin)
```
Order Masuk -> Admin Memproses -> Generate Unique QR Token -> Cetak Label Paket (A6 PDF)
```
* Saat order dibuat, sistem meng-generate `qr_token` acak (contoh: `RC-SEC-9f8a2b3c4d`).
* Admin membuka pesanan -> Klik **"Cetak Label Pengiriman"**.
* Format Label Cetak (PDF via thermal/kertas stiker):
  * **Header:** Logo Republik Casual & Resi Pengiriman.
  * **Body:** Detail Produk (Nama item, Size, Qty, Catatan).
  * **Footer:** 
    * **QR Code Khusus** (berisi payload terenkripsi `rcapp://order-verify?id=...&token=...`).
    * **Manual Fallback Code** (contoh: `KODE: RC-77821`) jika stiker QR lecet atau kamera pembeli bermasalah.
    * Instruksi: *"Scan QR ini melalui aplikasi Republik Casual untuk aktivasi garansi 7 hari & unduh invoice."*

---

### 2. Alur Penerimaan Barang & Scan QR (Sisi Customer)
```
Paket Sampai -> Buka Scanner di Aplikasi -> Scan Stiker di Paket -> Validasi Hak Akses
```
* Customer membuka menu **"Scan Verifikasi Paket"** di aplikasi.
* Scanner membaca data dari QR code:
  * **Validasi 1:** Apakah user saat ini sudah login?
  * **Validasi 2:** Apakah `user.id` / `user.email` sama persis dengan pemilik pesanan?
    * ❌ **Jika Beda Akun:** Tampilkan pesan: *"Gagal! QR Code ini terdaftar untuk pesanan akun lain."*
    * ✅ **Jika Cocok:**
      * Status order di Supabase otomatis update ke **`delivered` / `completed`**.
      * `is_verified` diset ke `true`.
      * `verified_at` diisi waktu saat ini (`NOW()`).
      * `warranty_expires_at` diset otomatis ke `NOW() + INTERVAL '7 days'`.

---

### 3. Halaman Digital Invoice & Garansi
Setelah berhasil diverifikasi:
* Customer diarahkan ke halaman **Detail Garansi & Invoice**.
* **Fitur di halaman ini:**
  * **Live Countdown Timer:** *"Sisa Masa Garansi Retur: 6 Hari 14 Jam 32 Menit"*.
  * **Tombol "Cetak / Unduh Invoice PDF"** resmi dari Republik Casual.
  * **Tombol "Ajukan Retur / Komplain":**
    * Hanya aktif jika sisa masa garansi > 0 hari.
    * Jika sudah lewat 7 hari, tombol terkunci otomatis dengan status: *"Masa garansi pengembalian telah berakhir."*

---

### 4. Alur Pengajuan Retur & Wajib Video Unboxing
Jika customer menemukan cacat produk / salah ukuran dan ingin retur:
1. Customer mengisi form:
   * Alasan retur (Cacat pabrik, Salah kirim barang, Ukuran tidak sesuai).
   * Keterangan detail kendala.
   * **Wajib Upload Video Unboxing:** File video dari HP pembeli yang di-upload ke **Supabase Storage Bucket (`return_videos`)**.
2. Status order berubah menjadi `return_requested`.
3. Admin menerima notifikasi & dapat meninjau video unboxing di Dashboard Admin untuk menyetujui (`return_approved`) atau menolak (`return_rejected`).

---

## 🗄️ Bagian 3: Skema Database Supabase Baru

Perubahan skema pada tabel `orders` yang akan dijalankan di Supabase:

```sql
-- Penambahan Kolom untuk Fitur QR & Garansi
ALTER TABLE public.orders
ADD COLUMN IF NOT EXISTS qr_token TEXT,
ADD COLUMN IF NOT EXISTS manual_code TEXT,
ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS warranty_expires_at TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS return_status TEXT DEFAULT 'none', -- none, requested, approved, rejected
ADD COLUMN IF NOT EXISTS return_reason TEXT,
ADD COLUMN IF NOT EXISTS unboxing_video_url TEXT;

-- Buat Storage Bucket untuk Video Unboxing & Bukti Retur
INSERT INTO storage.buckets (id, name, public) 
VALUES ('return-proofs', 'return-proofs', true)
ON CONFLICT (id) DO NOTHING;
```

---

## 🗓️ Bagian 4: Roadmap & Tahapan Implementasi

| Fase | Fokus Pekerjaan | Estimasi Deliverables |
| :--- | :--- | :--- |
| **Fase 1** | **Real Gmail OTP** | Setup Google SMTP / Resend di Supabase, update halaman Register & Lupa Password agar mengirim OTP sungguhan ke Gmail. |
| **Fase 2** | **Database & QR Token Generation** | Update skema Supabase `orders`, buat generator `qr_token` & `manual_code` saat checkout order baru. |
| **Fase 3** | **Admin Packing Slip & QR Print** | Buat template cetak A6 PDF di panel Admin memuat resi, detail item pesanan, dan stiker QR Code verifikasi. |
| **Fase 4** | **In-App Scanner & Auth Verification** | Integrasi camera/QR scanner di aplikasi pembeli, validasi akun Gmail penerima, update status pesanan. |
| **Fase 5** | **Digital Invoice & 7-Day Warranty Timer** | Tampilan countdown garansi 7 hari, generator invoice PDF digital pembeli. |
| **Fase 6** | **Form Retur & Video Unboxing Upload** | Form retur, upload video ke Supabase Storage, panel approval retur di sisi Admin. |
| **Fase 7** | **Integrasi Google Sheets Laporan Keuangan** | Buat webhook Google Apps Script & tombol *"Export / Push ke Google Sheets"* di panel Laporan Admin. |

---

## 📊 Bagian 5: Integrasi Laporan Keuangan ke Google Sheets

### 1. Cara Kerja (100% Gratis & Tanpa Ribet OAUTH):
* **Menggunakan Google Apps Script Webhook:**
  1. Admin membuat 1 file Google Sheets: *"Laporan Keuangan Republik Casual"*.
  2. Buka menu `Extensions > Apps Script`, tempel skrip listener penerima data (`doPost`).
  3. Deploy sebagai **Web App** -> Dapatkan 1 URL Webhook gratis (`https://script.google.com/macros/s/.../exec`).
  4. Di aplikasi Flutter (Admin Panel > Laporan Keuangan), dibuat tombol **"Sinkronkan ke Google Sheets"** atau auto-push setiap order selesai (`paid`/`delivered`).

### 2. Struktur Kolom yang Dihasilkan di Google Sheets:
| Timestamp / Tanggal | No. Order | Nama Customer | Ringkasan Item | Total Omset (Rp) | Ongkir (Rp) | Metode Bayar | Status Transaksi |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2026-11-26 14:30 | RC-001 | Budi Santoso | T-Shirt (L) x2, Topi x1 | Rp 397.000 | Rp 20.000 | QRIS | Selesai (Delivered) |

### 3. Keunggulan Sistem Ini:
* **Real-time:** Data otomatis nambah baris baru di spreadsheet tanpa admin harus download/upload file CSV manual.
* **Kolaborasi Tim:** Owner / dosen penguji bisa langsung memantau omset toko dari Google Sheets di laptop atau HP tanpa perlu install aplikasi.
* **Bisa Bikin Chart Otomatis:** Di Google Sheets tinggal pasang rumus `=SUM()` atau Pivot Chart untuk grafik omset harian/bulanan.

---

*Dokumen ini dibuat otomatis sebagai panduan pengerjaan project Republik Casual v2.*
