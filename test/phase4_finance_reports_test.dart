import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/core/utils/tax_calculator.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/data/models/company_settings.dart';
import 'package:sunurja_solar/data/models/customer.dart';
import 'package:sunurja_solar/data/models/customer_site.dart';
import 'package:sunurja_solar/data/models/finance_models.dart';
import 'package:sunurja_solar/data/models/invoice.dart';
import 'package:sunurja_solar/data/services/pdf_service.dart';
import 'package:sunurja_solar/data/services/xlsx_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('siya_phase4_test_');
    db = DatabaseHelper.forTest(
      p.join(tempDir.path, 'phase4_test.db'),
      vendorId: 'vendor-p4-1',
    );
    await db.database;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Site Payments, Expenses, Supplier Ledger & Site P&L calculate exact financials',
      () async {
    final custId = await db.insertCustomer(
      const Customer(name: 'Meera Industries', mobile: '9876501234'),
    );
    final siteId = await db.saveCustomerSite(
      CustomerSite(
        customerId: custId,
        siteName: 'Meera Roof Plant',
        panelWattage: 550,
        panelQuantity: 10,
        totalDcKw: 5.5,
        materialCost: 130000,
        labourCost: 15000,
        totalSiteCost: 145000,
        agreedAmount: 210000,
        siteStatus: 'Running',
      ),
    );

    // Linked GST invoice with Rs 10,000 GST so Net Revenue ex-GST = 210,000 - 10,000 = 200,000
    await db.saveInvoice(
      Invoice(
        invoiceNumber: 'SS-INV-2026-0050',
        invoiceDate: '2026-12-05',
        customerId: custId,
        siteId: siteId,
        customerName: 'Meera Industries',
        customerMobile: '9876501234',
        isGstInvoice: true,
        gstPercentage: 5,
        supplyType: GstSupplyType.intraState,
        subtotal: 200000,
        taxableAmount: 200000,
        cgst: 5000,
        sgst: 5000,
        grandTotal: 210000,
        items: const [
          InvoiceItem(
            description: '5.5 kW Solar Plant',
            quantity: 1,
            unit: 'Set',
            rate: 200000,
            amount: 200000,
          ),
        ],
      ),
    );

    // Payments: 50,000 + 80,000 = 130,000 received; 210,000 - 130,000 = 80,000 outstanding
    await db.saveSitePayment(
      SitePayment(
        customerId: custId,
        siteId: siteId,
        category: 'Booking Advance',
        amount: 50000,
        paymentDate: '2026-12-06',
        paymentMode: 'UPI',
      ),
    );
    await db.saveSitePayment(
      SitePayment(
        customerId: custId,
        siteId: siteId,
        category: 'Material Payment',
        amount: 80000,
        paymentDate: '2026-12-10',
        paymentMode: 'Bank',
      ),
    );

    // Supplier with opening 5,000, purchase 100,000 (on credit for this site), paid 60,000 -> out 45,000
    final suppId = await db.saveSupplier(
      const Supplier(
        name: 'Kiran Solar Distributors',
        openingBalance: 5000,
      ),
    );
    await db.saveSupplierTransaction(
      SupplierTransaction(
        supplierId: suppId,
        siteId: siteId,
        txnType: SupplierTransaction.typePurchase,
        amount: 100000,
        txnDate: '2026-12-07',
        description: 'Panels & Inverter Bill',
      ),
    );
    await db.saveSupplierTransaction(
      SupplierTransaction(
        supplierId: suppId,
        siteId: siteId,
        txnType: SupplierTransaction.typePayment,
        amount: 60000,
        txnDate: '2026-12-08',
        paymentMode: 'Bank',
      ),
    );

    final sups = await db.getSuppliersWithBalances();
    expect(sups.length, 1);
    expect(sups.first.totalPurchases, 100000);
    expect(sups.first.totalPaid, 60000);
    expect(sups.first.outstandingBalance, 45000);

    // Expenses:
    // 1) Supplier-linked pending bill (100,000 + 5,000 GST separated) -> unpaid bill NOT cash paid!
    await db.saveSiteExpense(
      SiteExpense(
        siteId: siteId,
        supplierId: suppId,
        expenseDate: '2026-12-07',
        category: 'Solar Panel Purchase',
        amount: 100000,
        gstAmount: 5000,
        paymentStatus: 'Pending',
      ),
    );
    // 2) Direct paid labour (12,000) & direct pending transport (3,000)
    await db.saveSiteExpense(
      const SiteExpense(
        siteId: null, // unassigned? Test assigned to site!
        expenseDate: '2026-12-11',
        category: 'Labour',
        amount: 0,
      ),
    );
    await db.saveSiteExpense(
      SiteExpense(
        siteId: siteId,
        expenseDate: '2026-12-11',
        category: 'Labour',
        amount: 12000,
        paymentStatus: 'Paid',
      ),
    );
    await db.saveSiteExpense(
      SiteExpense(
        siteId: siteId,
        expenseDate: '2026-12-11',
        category: 'Transportation',
        amount: 3000,
        paymentStatus: 'Pending',
      ),
    );

    // Duplicate expense check detects identical site + date + category + amount
    expect(
      await db.hasDuplicateSiteExpense(
        siteId: siteId,
        expenseDate: '2026-12-11',
        category: 'Labour',
        amount: 12000,
      ),
      true,
    );

    final pls = await db.getSiteProfitLossSummaries(siteId: siteId);
    expect(pls.length, 1);
    final pl = pls.first;

    expect(pl.agreedAmount, 210000);
    expect(pl.netRevenue, 200000); // Excludes 10,000 GST
    expect(pl.customerReceived, 130000);
    expect(pl.customerOutstanding, 80000);
    expect(pl.materialCost, 100000);
    expect(pl.labourCost, 12000);
    expect(pl.transportCost, 3000);
    expect(pl.totalSiteExpenses, 115000); // Excludes GST
    expect(pl.paidExpenses, 12000);
    expect(pl.unpaidExpenses, 103000);
    expect(pl.estimatedCost, 145000);
    expect(pl.estimatedProfit, 55000); // 200,000 - 145,000
    expect(pl.actualProfit, 85000); // 200,000 - 115,000
    // Cash made = 12,000 direct paid labour + 60,000 paid to supplier = 72,000
    expect(pl.cashPaymentsMade, 72000);
    expect(pl.netCashPosition, 58000); // 130,000 - 72,000

    final stats = await db.getDashboardStats();
    expect(stats.totalCustomers, 1);
    expect(stats.totalSites, 1);
    expect(stats.runningSites, 1);
    expect(stats.completedSites, 0);
    expect(stats.totalInvoices, 1);
    expect(stats.customerPaymentsReceived, 130000);
    expect(stats.customerOutstanding, 80000);
    expect(stats.totalSiteExpenses, 115000);
    expect(stats.supplierOutstanding, 45000);
    expect(stats.estimatedProfit, 55000);
    expect(stats.actualProfit, 85000);
  });

  test('PDF & Excel (.xlsx) exports generate valid outputs with Sub Vendor branding',
      () async {
    final company = CompanySettings.defaults().copyWith(
      companyName: 'Alpha Green Energy Surat',
      authorizedPersonName: 'Maheshbhai',
    );

    final xlsxBytes = XlsxExportService.buildWorkbook(
      sheetName: 'Profit & Loss',
      title: 'Site-wise Profit & Loss',
      subtitle: 'Actual Profit: Rs 85,000',
      headers: const ['Site', 'Revenue', 'Expenses', 'Profit'],
      rows: const [
        ['Meera Roof Plant', '200000', '115000', '85000'],
      ],
    );
    expect(xlsxBytes.length, greaterThan(200));
    final decodedZip = ZipDecoder().decodeBytes(xlsxBytes);
    final sheetFile = decodedZip.findFile('xl/worksheets/sheet1.xml');
    expect(sheetFile, isNotNull);
    final xmlText = utf8.decode(sheetFile!.content as List<int>);
    expect(xmlText, contains('Meera Roof Plant'));
    expect(xmlText, contains('85000'));

    final receiptPdf = await PdfService.instance.generatePaymentReceiptPdf(
      payment: const SitePayment(
        id: 1,
        customerName: 'Meera Industries',
        siteName: 'Meera Roof Plant',
        category: 'Booking Advance',
        amount: 50000,
        paymentDate: '2026-12-06',
        paymentMode: 'UPI',
      ),
      company: company,
      totalAgreed: 210000,
      totalReceived: 50000,
    );
    expect(utf8.decode(receiptPdf.sublist(0, 5)), '%PDF-');

    final reportPdf = await PdfService.instance.generateReportTablePdf(
      title: 'Site-wise Profit & Loss',
      headers: const ['Site', 'Revenue', 'Expenses', 'Profit'],
      rows: const [
        ['Meera Roof Plant', '200000', '115000', '85000'],
      ],
      company: company,
    );
    expect(utf8.decode(reportPdf.sublist(0, 5)), '%PDF-');
  });
}
