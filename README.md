# TradeLedger (ትሬድሌጀር)

An offline-first **native Flutter** trading management app built for Ethiopian local trading, centered on **3-party loan & debt control** with instant **English ↔ አማርኛ (Amharic)** language switching and **ETB** currency.

---

## Core Accounting Model (3-Party Debt Engine)

Designed around traders who receive goods from **importers** on credit, resell to **customers**, and have customers transfer bulk payments **directly to the importer** while smaller balances are sometimes paid directly to the trader:

| Payment Path | Customer Receivable | Importer Payable | Cash on Hand |
| :--- | :---: | :---: | :---: |
| **1. Direct to Importer** *(Confirmed)* | `− amount` | `− amount` | `0 ETB` *(unchanged)* |
| **2. Paid to Me** *(Customer → Trader)* | `− amount` | `0 ETB` | `+ amount` |
| **3. I Pay Importer** *(Trader → Importer)* | `0 ETB` | `− amount` | `− amount` |

Every **Direct to Importer** pass-through tracks its payment channel (**CBE, Telebirr, Awash, Abyssinia, Cash, Other**), reference number, and verification status (**Pending Confirmation · Confirmed · Disputed**). Pending and disputed transfers never prematurely wipe official debt—instead they display expected post-confirmation balances until verified.

---

## Phase 1 Features (Implemented)

- **Home Overview**: Net Position hero card, Cash on Hand, Pending Verifications, Receivable/Payable KPIs, Quick Actions, Transfers Waiting Confirmation queue, Overdue Follow-Ups, and Recent Activity.
- **3-Tab Debt Ledger**: `Customers` · `Importers` · `Transfers` (`ዝውውር`) with search, status filters, FIFO overdue detection, and one-tap **Confirm / Dispute / Set Pending**.
- **Contacts & Timeline**: Importers & Customers directory with bank/Telebirr details (copyable), credit limit utilization bars, full transaction history, and copyable bilingual account statements & SMS/Telegram reminder messages.
- **Bilingual UI & Local Persistence**: Instant `EN` ↔ `አማ` toggle, ETB tabular formatting, offline `SharedPreferences` JSON storage, JSON backup export, Load Demo Data, and Clear All & Start Fresh.

### Roadmap

- **Phase 2 (Next)**: New Stock Materials (auto-linked to Importer payable), Quick Sales/Dispatch (auto-linked to Customer receivable), and Finished/Low-Stock alerts with one-tap restock.
- **Phase 3 (Later)**: Trending Materials velocity & gross margin analytics, Cashbook & Expenses, Receipt screenshot attachments, and optional cloud sync.

---

## Automatic Android APK & Live Web Preview (GitHub Actions)

Every push to `main` automatically runs [`.github/workflows/build_and_preview.yml`](.github/workflows/build_and_preview.yml):

1. **Verify**: `flutter analyze` + `flutter test`
2. **Android APK**: Uploads downloadable **`TradeLedger-Android-Debug-APK`** (and split release APKs when available) under the **Actions** tab → latest run → **Artifacts**.
3. **Live Web Preview**: Builds Flutter Web with the correct repository base path and deploys to **GitHub Pages**.

### One-Time GitHub Pages Setup
1. In your repository, go to **Settings → Pages**.
2. Under **Build and deployment → Source**, choose **GitHub Actions**.
3. *(Note: GitHub Pages on **private** repositories requires GitHub Pro/Enterprise on personal accounts. Making the repo **public** enables free GitHub Pages immediately; Android APK artifacts work on both private and public repos.)*

---

## Local Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run                # run on connected Android device or emulator
flutter build apk --debug  # build installable debug APK locally
```
