# 🤖 Blueprint Pengembangan Fitur AI: Republik Casual (`aiplan.md`)

Dokumen ini berisi rencana bertahap implementasi **5 Fitur Artificial Intelligence (AI)** berbasis **Google Gemini API** (Multimodal: Teks & Vision) ke dalam aplikasi **Republik Casual Mobile v2**.

---

## 🏗️ Arsitektur Inti: `GeminiAiService` (Fondasi Bersama)

Sebelum masuk ke masing-masing fitur, kita akan membangun 1 layanan terpusat di `lib/core/services/gemini_ai_service.dart` yang menangani:
* Koneksi HTTP ke Gemini API (mendukung **Text Generation**, **Structured JSON Output**, dan **Vision / Image Analysis**).
* Manajemen API Key yang aman (disimpan di konfigurasi aplikasi / dapat diperbarui via Admin Settings jika perlu).
* Fallback & Error Handling yang ramah pengguna (jika kuota habis atau koneksi offline).
* Konteks real-time toko: mengambil daftar produk aktif, stok per ukuran, dan harga langsung dari `HiveDb` / `SupabaseService`.

---

## 🗓️ Roadmap Implementasi Bertahap (5 Fase)

### 🔹 Fase AI-1: Upgrade `AI Stylist` ke Real Generative AI + Mix & Match
* **Target File:** `lib/features/home/presentation/screens/ai_stylist_screen.dart`
* **Kondisi Saat Ini:** Masih menggunakan logika statis (*if-else* berat badan & pemetaan kategori tetap).
* **Target Upgrade:**
  * Tambah input **Tinggi Badan (cm)**, **Berat Badan (kg)**, **Preferensi Fit** (*Slim / Regular / Oversize*), **Budget Maksimal (Rp)**, dan **Prompt Acara Bebas** (contoh: *"Outfit nongkrong malam di kafe yang santai tapi rapi"*).
  * AI membaca seluruh katalog aktif + stok ukuran real-time di toko, lalu menghasilkan JSON terstruktur:
    1. **Rekomendasi Ukuran Paling Akurat** beserta alasannya.
    2. **Paket Mix & Match Outfit** (Atasan + Bawahan/Aksesoris yang stoknya tersedia).
    3. **Alasan Styling Personal** kenapa kombinasi tersebut cocok untuk postur & acara user.
  * Tombol **"Tambah Semua ke Keranjang"** langsung memasukkan paket outfit hasil racikan AI dengan ukuran yang direkomendasikan.

---

### 🔹 Fase AI-2: AI Shop Assistant 24/7 di Menu Chat
* **Target File:** `lib/features/home/presentation/screens/chat_screen.dart`
* **Konsep:** Menambahkan mode **"Tanya Asisten AI"** (toggle/tab atau quick-mode di halaman chat) sebelum user perlu menunggu balasan Admin manusia.
* **Kemampuan AI (Context-Aware):**
  * **Cek Katalog & Stok:** *"Hoodie hitam size L masih ada?"* -> AI menjawab berdasarkan data stok real-time.
  * **Lacak Pesanan User:** AI membaca riwayat pesanan akun yang sedang login (status, nomor resi, tanggal kirim).
  * **Bantuan Fitur Toko:** Menjelaskan cara pembayaran QRIS/Wallet/COD, cara scan QR stiker paket, dan syarat garansi retur 7 hari.
  * Tombol eskalasi **"Hubungkan ke Admin"** jika user butuh bantuan manusia secara langsung.

---

### 🔹 Fase AI-3: AI Business & Financial Analyst di Laporan Admin
* **Target File:** `lib/features/admin/presentation/screens/admin_report_screen.dart`
* **Konsep:** Menambahkan tombol **"Analisa AI"** di header Laporan Admin (berdampingan dengan tombol `Sheets` dan `PDF`).
* **Kemampuan AI:**
  * Mengambil ringkasan `FinancialReport`, `ProductReport`, dan `TransactionReport` pada rentang tanggal yang sedang difilter Admin.
  * Menghasilkan laporan eksekutif otomatis berisi:
    1. **Ringkasan Performa Omset & Metode Bayar.**
    2. **Peringatan Stok Kritis & Produk Terlaris** (rekomendasi restock).
    3. **Analisa Tingkat Retur/Komplain** & saran perbaikan kualitas/layanan.
    4. **Rekomendasi Promo / Bundling** berbasis data transaksi nyata.

---

### 🔹 Fase AI-4: AI Visual Search ala Pinterest Lens (Cari Produk Lewat Foto)
* **Target File:** `lib/features/home/presentation/screens/search_screen.dart`
* **Konsep:** Scanner visual ala Pinterest Lens di halaman Pencarian (bisa **Kamera Langsung** maupun **Pilih dari Galeri**).
* **Alur Kerja (Gemini Vision):**
  1. User memfoto atau mengunggah foto outfit referensi (jaket, kaos, hoodie, celana, topi, atau inspirasi gaya dari media sosial).
  2. Gemini Vision menganalisis gambar secara menyeluruh: mendeteksi **jenis pakaian**, **warna dominan**, **gaya**, serta mencocokkan langsung dengan **katalog produk aktif di toko**.
  3. **Hasil Cerdas & Jujur:**
     * **Jika Ada Produk Mirip:** Menampilkan daftar produk paling relevan lengkap dengan alasan AI, bisa langsung klik ke Detail Produk.
     * **Jika Tidak Ada di Toko:** Menginformasikan secara jujur bahwa produk tersebut belum tersedia, lalu memberikan **rekomendasi alternatif/padanan gaya** yang tersedia di toko beserta tips styling singkat.

---

### 🔹 Fase AI-5: AI Auto-Triage & Verifikasi Foto Komplain/Retur
* **Target File:**
  * `lib/features/home/presentation/screens/complaint_screen.dart`
  * `lib/features/admin/presentation/screens/admin_complaint_screen.dart`
* **Konsep:** Membantu Admin menyaring pengajuan komplain/retur barang secara objektif menggunakan Gemini Vision.
* **Alur Kerja:**
  1. Saat pembeli mengunggah foto bukti kerusakan barang & mengisi deskripsi komplain, AI menganalisis kesesuaian foto dengan keluhan (misal: mendeteksi apakah benar terlihat cacat jahitan, noda, sobek, atau salah kirim barang).
  2. AI menyertakan **Ringkasan Analisa & Skor Kelayakan Retur** (Contoh: *"Terlihat noda/kerusakan pada kain — Rekomendasi: Layak Ditinjau / Approve"*) di data komplain yang masuk ke Dashboard Admin.
  3. Keputusan akhir (*Approve/Reject*) tetap berada di tangan Admin.

---

## ✅ Checklist Eksekusi

| Fase | Fitur AI | Status | Target Layar |
| :--- | :--- | :---: | :--- |
| **Setup** | `GeminiAiService` (Text + Vision + JSON) | ✅ Selesai | `core/services/gemini_ai_service.dart` |
| **Fase AI-1** | Real AI Stylist + Mix & Match | ✅ Selesai | `ai_stylist_screen.dart` |
| **Fase AI-2** | AI Shop Assistant 24/7 | ✅ Selesai | `chat_screen.dart` |
| **Fase AI-3** | AI Business Analyst Admin | ✅ Selesai | `admin_report_screen.dart` |
| **Fase AI-4** | AI Visual Search (Foto ke Produk) | ✅ Selesai | `search_screen.dart` |
| **Fase AI-5** | AI Auto-Triage Komplain/Retur | ✅ Selesai | `complaint_screen.dart` & `admin_complaint_screen.dart` |
