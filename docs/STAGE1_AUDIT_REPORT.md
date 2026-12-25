# Stage 1 – Existing Sunurja Solar App Audit Report

**Audit Date:** 2026-12-01  
**Project:** `sunurja_solar` (`com.sunurjasolar.sunurja_solar`)

## 1. Existing Architecture & Strengths
- **UI & Theme (`lib/app/theme.dart`, `lib/ui/`)**: Material 3 Dark Navy Blue (`#0D2B52`), Green (`#1B8E3E`), and White theme. Responsive grid layout verified across `360x780` and `412x915`.
- **Offline SQLite Storage (`lib/data/db/database_helper.dart`)**: Schema v1 with `company_settings`, `customers`, `proposals`, `proposal_items`, `invoices`, `invoice_items`, `payments`, and `drafts`. Item-wise rates are saved as independent snapshots in `proposal_items` and `invoice_items`.
- **PDF Engine (`lib/data/services/pdf_service.dart`)**: A4 PDF generation using offline bundled `Roboto` TTF fonts supporting `₹`, company logo, signature image, bank/UPI details, and Indian Lakhs/Crores amount-in-words.
- **WhatsApp Sharing (`MainActivity.kt`, `share_service.dart`, `whatsapp_share_dialog.dart`)**: Native Android `FileProvider` + `ACTION_SEND` (`application/pdf`) supporting WhatsApp, WhatsApp Business, and Android Share Sheet with editable default message.

## 2. Identified Gaps & Bugs to Fix in Upgrade
1. **Database Migration (`v1 -> v2`)**: No `onUpgrade` path exists yet. Must add non-destructive migration preserving all existing `customers`, `proposals`, `proposal_items`, `invoices`, `invoice_items`, `payments`, and `company_settings`.
2. **Dashboard Modules**: Missing dedicated **Component Master** and **Backup & Restore** tiles on the Dashboard (Section 3 specifies 8 modules).
3. **Hardcoded Presets vs Dynamic Component Master**: `SolarPresets` (`lib/core/constants/solar_presets.dart`) provides static brand/structure/unit lists instead of SQLite-backed Dynamic Component Master with Categories, Brands, Models, Specifications, Units, Purchase/Selling Rates, GST Rates, duplicate prevention, and inline `+ Add New`.
4. **Proposal Generator Gaps**:
   - Missing `Panel Model`, `Inverter Model`, and optional `Estimated Generation`.
   - Missing automatic `Total DC Capacity (kW) = Panel Wattage × Panel Quantity ÷ 1000` calculation.
   - Missing `Manual Final Price` entry mode alongside component-wise pricing.
   - Missing configurable Goods & Services GST allocation (e.g., 70% Goods @ 5% + 30% Services @ 18% on GST-inclusive price).
   - Missing **Proposal Clone / Duplicate**.
5. **Invoice Generator Gaps & Payment History Bug**:
   - Missing **Invoice Clone / Duplicate** (must reset invoice number, date, received = 0, balance = grand total, and copy zero payment transactions).
   - `InvoiceFormScreen` / `InvoicesScreen` lacks an in-screen **Payment History** viewer listing individual `payments` rows with date, mode, amount, and reference note.
6. **PDF Details**:
   - Proposal PDF needs `Panel Model`, `Inverter Model`, `Total DC Capacity (kW)`, optional `Estimated Generation`, item `Brand / Model / Spec`, and Goods vs Services GST allocation breakdown when enabled.
