# Sunurja Solar – Android Application

Offline-first Flutter Android application for **SUNURJA ELECTRICAL AND SOLAR** (`Sunurja Solar`) to manage customers, maintain a dynamic solar Component Master, calculate DC capacity and configurable GST, generate Solar Proposals & Invoices, clone documents, export A4 PDFs, and share PDFs directly via **WhatsApp**, **WhatsApp Business**, and Android Share Sheet.

## Features
- **Dashboard (8 Modules + 4 Live Stats)**: Total Customers, Total Proposals, Total Invoices, Pending Payments, plus New Proposal, New Invoice, Customers, Component Master, Proposal History, Invoice History, Company Settings, and Backup & Restore.
- **Dynamic Component Master**: Categories (Solar Panels, Inverters, Mounting Structure, Electrical, Cables & Connectors, Safety, Services), searchable Brands, Models, Specifications, Units, inline `+ Add New`, duplicate prevention, deactivate/reactivate, Purchase/Selling/GST rates, and `component_prices` rate history.
- **Solar Proposal Generator**:
  - Automatic Proposal Number (`SS-PROP-YYYY-NNNN`), Dates, Customer Picker
  - Automatic DC Capacity (`Panel Wattage × Panel Qty ÷ 1000`) + separate Inverter AC Capacity + Panel/Inverter Model & Estimated Generation
  - Unlimited items from Component Master or Custom Items with independent snapshot pricing
  - Manual Final Price mode + Configurable Goods/Services GST Allocation (e.g., 70% Goods @ 5% + 30% Services @ 18%) or standard itemized GST
  - **Proposal Clone / Duplicate** from History or Editor
- **Invoice Generator**:
  - GST & Non-GST Invoices, Intra-State (`CGST + SGST`) & Inter-State (`IGST`), item & invoice discounts, round-off
  - Partial/Multiple Payments & full **Payment History**
  - **Invoice Clone / Duplicate** (new number/date, `Received = 0`, `Balance = Grand Total`, zero copied payments)
- **A4 PDF & WhatsApp Sharing**:
  - Offline bundled `Roboto` fonts (`₹` symbol), company logo, signature image, bank/UPI details, amount in Indian words
  - Native Android `FileProvider` + `Intent.ACTION_SEND` attaching actual PDFs to WhatsApp, WhatsApp Business, or other apps with editable message text
- **Company Settings & Offline Backup/Restore**:
  - Pre-configured defaults from GST Registration & Bank details (fully editable)
  - Create local `.db` backups, export/share, and restore with SQLite validation

## Build & Installation Instructions

### Prerequisites
- Flutter SDK (`3.41.x` stable or newer)
- Android SDK & JDK 17

### 1. Run Analysis & Automated Tests
```bash
flutter pub get
flutter analyze
flutter test
```

### 2. Build Release APK
```bash
flutter build apk --release
```
Output APK: `build/app/outputs/flutter-apk/app-release.apk`

### 3. Install APK on Android Device
1. Copy `build/app/outputs/flutter-apk/app-release.apk` to your Android phone (or run `adb install -r build/app/outputs/flutter-apk/app-release.apk`).
2. Allow **Install from Unknown Sources** if prompted, then tap **Install**.
3. Open **Sunurja Solar** and verify Company Settings (add your Company Logo & Signature Image if desired).
