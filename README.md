# Republik Casual — AI-Powered E-Commerce Mobile & Web App

Flutter-based **Cloud-Synced (Supabase + Hive)** e-commerce application with dual-mode (**Customer + Admin Panel**), monochrome streetwear aesthetic, **Google Gemini AI** suite, **Real Gmail OTP**, **Smart Packaging QR & 7-Day Warranty Verification**, and **Multi-Tab Google Sheets Financial Sync**.

---

## ✨ Key Features

### 👤 Customer Experience
- **Auth & Real Gmail OTP:** Login, Register, and Forgot Password with real 6-digit email OTP verification via Google Apps Script + Supabase.
- **Product Catalog & AI Visual Search (Pinterest Lens Style):** Search by keyword, category filter, or upload/snap an outfit photo (`AI Lens`) — Gemini Vision matches similar items in the store or suggests style alternatives.
- **AI Stylist (Mix & Match):** Personalized outfit & size recommendations based on gender, body measurements, fit preference, budget, and occasion using real-time store stock.
- **AI Shop Assistant (24/7) & Live Admin Chat:** Context-aware AI assistant in Chat that checks real-time product stock, active vouchers, wallet/points balance, and user order tracking, with 1-tap escalation to human Admin CS.
- **Cart & Checkout:** Supports **Dompet Digital RC** (Digital Wallet + Points) and **COD (Cash on Delivery)** with automatic voucher detection.
- **Smart Packaging QR & 7-Day Warranty Activation:**
  - Customer confirms delivery by scanning the package sticker QR via **Live Camera** (`mobile_scanner`), **Gallery Photo** (pure Dart `zxing2` cross-platform decoder), or **Manual Code** (`VERIF-XXXX`).
  - Activates a **7-day return warranty** countdown upon verification; supports fallback completion without warranty if packaging was discarded.
- **AI-Assisted Complaints & Reviews:** Submit complaints with photo evidence analyzed automatically by **Gemini Vision Auto-Triage**, plus product ratings & reviews.
- **Digital Wallet, Points & Vouchers:** Top-up balance, redeem points for discount vouchers, and push notifications with sound.
- **Dual Language:** Seamless **English / Indonesian (EN/ID)** switching.

### 🛠️ Admin Panel
- **Executive Dashboard:** Revenue charts, top-selling products, payment method breakdown (**Dompet RC vs COD**), and recent orders.
- **Order & Smart Label Management:** Auto-generated tracking numbers on shipment and **100×150mm Thermal PDF Shipping Labels** with Code-128 barcode + verification QR sticker.
- **AI Business & Financial Analyst:** One-click **AI Analysis** in Reports generating executive summaries, low-stock alerts, return rate insights, and actionable promo strategies.
- **Multi-Tab Google Sheets Sync:** Push filtered sales data with animated progress and smart anti-duplicate upsert to **3 structured tabs** (*Executive Dashboard, Transaction Details, QR Warranty Monitoring*) and auto-open the spreadsheet upon completion.
- **AI Auto-Triage Complaint Review:** View AI visual verification score, recommendation badge, and defect summary before approving refunds or rejecting complaints.
- **Full Store Management:** Products, categories, users, vouchers, wallet top-up approvals, reviews, live customer chat, PDF report exports, and activity logs.

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Dart 3.11+) — Android, iOS & Web |
| **Cloud Backend** | Supabase (`supabase_flutter`) + Hive local cache (two-way sync) |
| **Generative AI** | Google Gemini API (`gemini-2.5-flash` Text, JSON & Multimodal Vision) |
| **QR & Barcode** | `mobile_scanner` (live camera) + `zxing2` & `image` (cross-platform gallery decode) |
| **Reporting & Export** | `pdf` + `printing` (Thermal Labels & Reports) + Google Apps Script Webhook (Sheets & Gmail OTP) |
| **Charts & UI** | `fl_chart`, Google Fonts (`League Spartan`), `url_launcher` |
| **State & Media** | `provider`, `image_picker`, `audioplayers`, `geolocator`, `geocoding` |

---

## 📁 Project Structure

```text
lib/
├── core/
│   ├── constants/         # App-wide constants
│   ├── database/          # Hive setup, TypeAdapters & demo seeders
│   ├── localization/      # EN/ID translations
│   ├── services/          # Supabase, Gemini AI, Email OTP & QR Decoder services
│   ├── theme/             # Monochrome design tokens & typography
│   └── widgets/           # Shared UI components
├── data/                  # Indonesia region & shipping data
├── features/
│   ├── admin/             # Admin dashboard, orders, reports, Google Sheets & PDF services
│   ├── auth/              # Login, register, OTP verification & forgot password
│   ├── home/              # Catalog, AI Stylist, AI Visual Search, Chat AI, QR Scanner, History
│   ├── main_navigation/   # Bottom navigation & profile
│   ├── notifications/     # Notification center
│   └── splash/            # Animated splash screen
└── routes/                # Named route configuration
```

---

## ☁️ Cloud Backend & Live Integrations

- **Supabase Project URL:** `https://auyclavwhmlpwbixgrrs.supabase.co`
- **Supabase Dashboard:** https://supabase.com/dashboard/project/auyclavwhmlpwbixgrrs
- **Database Tables:**
  - `categories` — Product categories synced two-way with Hive
  - `products` — Catalog items, stock per size, pricing & metadata
  - `orders` — Transactions, shipping tracking, QR tokens (`qr_token`, `manual_code`), 7-day warranty (`is_verified`, `warranty_expires_at`), and return status
  - `otp_codes` — 6-digit Gmail OTP verification codes with 5-minute expiry
- **Google Sheets Live Report:** [Laporan Penjualan Republik Casual](https://docs.google.com/spreadsheets/d/1aU_Lad9XILvsKVVLuQ6HXnVC9wv8u_OXGJMECI27Nkk/edit?usp=sharing) (Multi-tab auto-sync via Google Apps Script)

---

## 🚀 Quick Start

```bash
git clone https://github.com/Dreancula/rc-mobile.git
cd rc_mobile_v2
flutter pub get
flutter run --dart-define=GEMINI_API_KEY=your_gemini_api_key
```

> **Security Note:** Never commit private API keys (`GEMINI_API_KEY`) or Supabase `service_role` keys to GitHub. Pass `GEMINI_API_KEY` via `--dart-define` when running or building releases.

---

## 📦 Download APK (GitHub Releases)

Pre-built Android APKs are available on the [Releases Page](https://github.com/Dreancula/rc-mobile/releases):

| File | Size | Description |
|---|---|---|
| **`app-arm64-v8a-release.apk`** | 39.1 MB | **Recommended** — For 99% of modern Android smartphones (Samsung, Xiaomi, OPPO, Vivo, Realme, POCO, etc.) |
| `app-armeabi-v7a-release.apk` | 36.0 MB | *(Optional)* — For older 32-bit Android devices |
| `app-x86_64-release.apk` | 41.5 MB | *(Optional)* — For PC/Laptop Android emulators |

---

## 🔐 Demo Accounts (Auto-Seeded)

| Role | Email | Password | Notes |
|---|---|---|---|
| **Admin** | `admin@admin.com` | `admin123` | Full admin panel, reports, AI analyst & Google Sheets sync |
| **Customer 1** | `dean@user.com` | `user123` | Pre-seeded wallet balance, points & demo orders (`VERIF-102B`) |
| **Customer 2** | `siti@user.com` | `user123` | Pre-seeded orders & AI-triaged complaint sample |

---

## 📄 License

Private — all rights reserved.
