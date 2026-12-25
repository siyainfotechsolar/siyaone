# Stage 7 – Final Testing & Verification Report

**Application:** Sunurja Solar (Upgraded v2 Database & Feature Suite)  
**Test Date:** 2026-12-01  

## 1. Automated Verification Summary
- **Static Analysis (`flutter analyze --no-pub`)**: **Passed (0 issues)**
- **Automated Test Suite (`flutter test`)**: **18 / 18 tests passed**

### Tested Areas
1. **Solar DC Capacity Calculator (`test/tax_calculator_test.dart`)**
   - Verified `600 W × 5 panels = 3.00 kW DC` and `550 W × 9 panels = 4.95 kW DC`.
2. **GST, Discounts, Round-off & Payment Status (`test/tax_calculator_test.dart`)**
   - Verified Intra-State (`CGST + SGST` split evenly without double-counting), Inter-State (`IGST`), Non-GST (`0` tax), item-level + percentage discounts before GST, signed round-off, and `Unpaid` / `Partial` / `Paid` derivation.
3. **Configurable Goods & Services GST Allocation (`test/tax_calculator_test.dart`)**
   - Verified GST-inclusive `₹108,900` split (`70%` Goods @ `5%` + `30%` Services @ `18%` => `₹100,000` taxable base, `₹70,000` Goods + `₹3,500` GST, `₹30,000` Services + `₹5,400` GST, `₹4,450 CGST + ₹4,450 SGST` or `₹8,900 IGST`).
4. **Dynamic Component Master (`test/database_and_pdf_test.dart`)**
   - Verified default 7 categories, case-insensitive duplicate prevention on Brands, Add New Model / Specification / Unit / Component, `component_prices` history tracking, and snapshot isolation (updating master selling rate does not alter saved proposals).
5. **Proposal Clone & Invoice Clone (`test/database_and_pdf_test.dart`)**
   - Verified Proposal Clone generates a new proposal number, current date, new validity date, independent record, and leaves original proposal unchanged.
   - Verified Invoice Clone generates a new invoice number, current date, resets `receivedAmount = 0`, sets `balanceAmount = grandTotal`, sets `paymentStatus = Unpaid`, copies zero old payment records, and leaves original invoice and its payments untouched.
6. **Non-Destructive Database Migration (`test/database_and_pdf_test.dart`)**
   - Verified SQLite v1 -> v2 `onUpgrade` preserves existing `customers`, `proposals`, and `company_settings` while initializing Component Master tables.
7. **Database Backup & Restore (`test/database_and_pdf_test.dart`)**
   - Verified `.db` export, full restore, and rejection of non-SQLite files (`FormatException`).
8. **A4 PDF Generation (`test/database_and_pdf_test.dart`)**
   - Verified Proposal PDF (with Panel/Inverter models, DC/AC capacities, item brand/model/spec, and Goods/Services GST allocation) and Invoice PDF produce valid `%PDF-` bytes offline using bundled `Roboto` TTF fonts (`₹` support).
9. **Responsive Dashboard UI (`test/widget_test.dart`)**
   - Verified all 4 stat cards and 8 module tiles (`New Proposal`, `New Invoice`, `Customers`, `Component Master`, `Proposal History`, `Invoice History`, `Company Settings`, `Backup & Restore`) render with zero overflow on `360x780` and `412x915`.

## 2. Manual On-Device Check Recommended
- Install `build/app/outputs/flutter-apk/app-release.apk` on an Android phone to verify interactive WhatsApp / WhatsApp Business `ACTION_SEND` PDF attachment picker and system SAF file picker dialogs on device.
