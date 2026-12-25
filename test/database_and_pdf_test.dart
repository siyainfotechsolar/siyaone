import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/core/utils/tax_calculator.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/data/models/company_settings.dart';
import 'package:sunurja_solar/data/models/component_master.dart';
import 'package:sunurja_solar/data/models/customer.dart';
import 'package:sunurja_solar/data/models/invoice.dart';
import 'package:sunurja_solar/data/models/proposal.dart';
import 'package:sunurja_solar/data/services/pdf_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sunurja_test_');
    db = DatabaseHelper.forTest(p.join(tempDir.path, 'sunurja_test.db'));
    await db.database;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Company settings persist across database close & reopen', () async {
    final settings = CompanySettings(
      companyName: 'Sunurja Solar Energy Pvt Ltd',
      address: 'Nashik, Maharashtra',
      mobile: '9876543210',
      whatsappNumber: '9876543210',
      email: 'sales@sunurjasolar.in',
      gstNumber: '27AABCS1234F1Z5',
      panNumber: 'AABCS1234F',
      bankName: 'SBI',
      accountNumber: '12345678901',
      ifscCode: 'SBIN0001234',
      upiId: 'sunurja@sbi',
      authorizedPersonName: 'Rajesh Patil',
      termsAndConditions: 'Custom Terms',
    );
    await db.saveCompanySettings(settings);

    await db.close();
    final reloaded = await db.getCompanySettings();
    expect(reloaded.companyName, 'Sunurja Solar Energy Pvt Ltd');
    expect(reloaded.gstNumber, '27AABCS1234F1Z5');
    expect(reloaded.upiId, 'sunurja@sbi');
  });

  test(
      'Dynamic Component Master: categories, Add New, duplicate prevention, price history & snapshot isolation',
      () async {
    final cats = await db.getCategories();
    expect(cats.length, greaterThanOrEqualTo(7));
    expect(cats.map((c) => c.name), containsAll(['Solar Panels', 'Inverters', 'Services']));

    // Duplicate prevention on Brand (case-insensitive)
    final b1 = await db.upsertBrand('Adani Solar');
    final b2 = await db.upsertBrand('  adani solar  ');
    expect(b1.id, b2.id);

    // Add New Model, Specification, Unit
    final model = await db.upsertModel('Bifacial 600W', brandId: b1.id);
    final spec = await db.upsertSpecification('600 Wp TOPCon Dual Glass');
    final unit = await db.upsertUnit('Panel');
    expect(model.name, 'Bifacial 600W');

    final panelCat = cats.firstWhere((c) => c.name == 'Solar Panels');
    final compId = await db.saveComponent(
      SolarComponent(
        categoryId: panelCat.id,
        componentName: 'Adani TOPCon 600W',
        brandId: b1.id,
        modelId: model.id,
        specificationId: spec.id,
        unitId: unit.id,
        wattageCapacity: '600 Wp',
        purchaseRate: 13000,
        sellingRate: 16500,
        gstRate: 5,
      ),
    );
    expect(compId, greaterThan(0));

    // Duplicate component should throw StateError
    await expectLater(
      () => db.saveComponent(
        SolarComponent(
          categoryId: panelCat.id,
          componentName: 'adani topcon 600w',
          brandId: b1.id,
          modelId: model.id,
          specificationId: spec.id,
          unitId: unit.id,
          purchaseRate: 13000,
          sellingRate: 16500,
        ),
      ),
      throwsStateError,
    );

    // Save a Proposal using this component rate (16500)
    final propId = await db.saveProposal(
      Proposal(
        proposalNumber: 'SS-PROP-2026-0001',
        proposalDate: '2026-12-01',
        validityDate: '2026-12-16',
        customerName: 'Ramesh Patil',
        customerMobile: '9876543210',
        subtotal: 82500,
        grandTotal: 82500,
        items: [
          ProposalItem(
            componentId: compId,
            description: 'Adani TOPCon 600W',
            brandName: 'Adani Solar',
            modelName: 'Bifacial 600W',
            specification: '600 Wp TOPCon Dual Glass',
            quantity: 5,
            unit: 'Panel',
            purchaseRate: 13000,
            rate: 16500,
            amount: 82500,
          ),
        ],
      ),
    );

    // Update component selling rate to 18000 -> price history logs 2 rows, saved proposal remains 16500!
    final loadedComp = (await db.getComponents()).firstWhere((c) => c.id == compId);
    await db.saveComponent(loadedComp.copyWith(sellingRate: 18000));
    final history = await db.getComponentPriceHistory(compId);
    expect(history.length, 2);
    expect(history.first.sellingRate, 18000);
    expect(history.first.isCurrent, true);

    final savedProp = await db.getProposalById(propId);
    expect(savedProp!.items.first.rate, 16500);
    expect(savedProp.items.first.amount, 82500);
  });

  test('Proposal Clone & Invoice Clone preserve originals and reset invoice payments',
      () async {
    final originalPropId = await db.saveProposal(
      const Proposal(
        proposalNumber: 'SS-PROP-2026-0001',
        proposalDate: '2026-11-01',
        validityDate: '2026-11-16',
        customerName: 'Vikram Joshi',
        customerMobile: '9811122233',
        panelBrand: 'Waaree Solar',
        panelModel: 'Bi-55',
        panelWattage: 550,
        panelQuantity: 6,
        systemCapacityKw: 3.3,
        inverterBrand: 'Growatt',
        inverterModel: 'MIN 3000TL-X',
        inverterCapacity: '3 kW',
        subtotal: 180000,
        grandTotal: 180000,
        advanceAmount: 50000,
        balanceAmount: 130000,
        items: [
          ProposalItem(
            description: 'Waaree 550W Panel',
            brandName: 'Waaree Solar',
            modelName: 'Bi-55',
            quantity: 6,
            unit: 'Nos',
            rate: 15000,
            amount: 90000,
          ),
        ],
      ),
    );
    final originalProp = (await db.getProposalById(originalPropId))!;
    final clonedDraft = await db.prepareClonedProposal(
      originalProp,
      now: DateTime(2026, 12, 1),
    );
    expect(clonedDraft.id, isNull);
    expect(clonedDraft.proposalNumber, 'SS-PROP-2026-0002');
    expect(clonedDraft.proposalDate, '2026-12-01');
    expect(clonedDraft.validityDate, '2026-12-16');
    expect(clonedDraft.items.length, 1);

    final clonedPropId = await db.saveProposal(
      clonedDraft.copyWith(customerName: 'Vikram Joshi (Site 2)'),
    );
    expect(clonedPropId, isNot(originalPropId));
    expect((await db.getProposalById(originalPropId))!.customerName, 'Vikram Joshi');

    // Invoice with partial payment -> Clone must reset received=0, balance=grandTotal, payments=[]
    final origInvId = await db.saveInvoice(
      const Invoice(
        invoiceNumber: 'SS-INV-2026-0001',
        invoiceDate: '2026-11-10',
        customerName: 'Vikram Joshi',
        customerMobile: '9811122233',
        isGstInvoice: true,
        gstPercentage: 5,
        subtotal: 100000,
        taxableAmount: 100000,
        cgst: 2500,
        sgst: 2500,
        grandTotal: 105000,
        receivedAmount: 40000,
        balanceAmount: 65000,
        paymentStatus: PaymentStatus.partial,
        items: [
          InvoiceItem(
            description: 'Solar Kit',
            brandName: 'Waaree',
            modelName: 'Bi-55',
            specification: '550 Wp Mono PERC',
            quantity: 1,
            unit: 'Set',
            rate: 100000,
            amount: 100000,
          ),
        ],
      ),
    );
    final origInv = (await db.getInvoiceById(origInvId))!;
    expect(origInv.payments.length, 1);
    expect(origInv.items.first.brandName, 'Waaree');

    final clonedInvDraft = await db.prepareClonedInvoice(
      origInv,
      now: DateTime(2026, 12, 1),
    );
    expect(clonedInvDraft.id, isNull);
    expect(clonedInvDraft.invoiceNumber, 'SS-INV-2026-0002');
    expect(clonedInvDraft.invoiceDate, '2026-12-01');
    expect(clonedInvDraft.receivedAmount, 0);
    expect(clonedInvDraft.balanceAmount, 105000);
    expect(clonedInvDraft.paymentStatus, PaymentStatus.unpaid);
    expect(clonedInvDraft.payments, isEmpty);
    expect(clonedInvDraft.items.first.brandName, 'Waaree');
    expect(clonedInvDraft.items.first.specification, '550 Wp Mono PERC');

    final clonedInvId = await db.saveInvoice(clonedInvDraft);
    final savedClonedInv = (await db.getInvoiceById(clonedInvId))!;
    expect(savedClonedInv.payments, isEmpty);
    expect((await db.getInvoiceById(origInvId))!.receivedAmount, 40000);
  });

  test('Non-destructive v1 to v2 SQLite migration preserves existing data',
      () async {
    final v1Path = p.join(tempDir.path, 'legacy_v1.db');
    final rawV1 = await openDatabase(
      v1Path,
      version: 1,
      onCreate: (rawDb, _) async {
        await rawDb.execute(
          'CREATE TABLE company_settings (id INTEGER PRIMARY KEY, company_name TEXT NOT NULL, logo_path TEXT NOT NULL DEFAULT "", address TEXT NOT NULL DEFAULT "", mobile TEXT NOT NULL DEFAULT "", whatsapp_number TEXT NOT NULL DEFAULT "", email TEXT NOT NULL DEFAULT "", gst_number TEXT NOT NULL DEFAULT "", pan_number TEXT NOT NULL DEFAULT "", bank_name TEXT NOT NULL DEFAULT "", account_number TEXT NOT NULL DEFAULT "", ifsc_code TEXT NOT NULL DEFAULT "", upi_id TEXT NOT NULL DEFAULT "", authorized_person_name TEXT NOT NULL DEFAULT "", signature_path TEXT NOT NULL DEFAULT "", terms_and_conditions TEXT NOT NULL DEFAULT "", updated_at TEXT NOT NULL DEFAULT "")',
        );
        await rawDb.execute(
          'CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, mobile TEXT NOT NULL, address TEXT NOT NULL DEFAULT "", village_city TEXT NOT NULL DEFAULT "", district TEXT NOT NULL DEFAULT "", consumer_number TEXT NOT NULL DEFAULT "", gst_number TEXT NOT NULL DEFAULT "", created_at TEXT NOT NULL, updated_at TEXT NOT NULL)',
        );
        await rawDb.execute(
          'CREATE TABLE proposals (id INTEGER PRIMARY KEY AUTOINCREMENT, proposal_number TEXT NOT NULL UNIQUE, proposal_date TEXT NOT NULL, validity_date TEXT NOT NULL, customer_id INTEGER, customer_name TEXT NOT NULL, customer_mobile TEXT NOT NULL, customer_address TEXT NOT NULL DEFAULT "", consumer_number TEXT NOT NULL DEFAULT "", system_capacity_kw REAL NOT NULL DEFAULT 0, panel_brand TEXT NOT NULL DEFAULT "", panel_wattage REAL NOT NULL DEFAULT 0, panel_quantity INTEGER NOT NULL DEFAULT 0, inverter_brand TEXT NOT NULL DEFAULT "", inverter_capacity TEXT NOT NULL DEFAULT "", structure_type TEXT NOT NULL DEFAULT "", system_type TEXT NOT NULL DEFAULT "On-grid", subtotal REAL NOT NULL DEFAULT 0, discount REAL NOT NULL DEFAULT 0, discount_is_percent INTEGER NOT NULL DEFAULT 0, gst_enabled INTEGER NOT NULL DEFAULT 0, gst_rate REAL NOT NULL DEFAULT 0, supply_type TEXT NOT NULL DEFAULT "intra", cgst REAL NOT NULL DEFAULT 0, sgst REAL NOT NULL DEFAULT 0, igst REAL NOT NULL DEFAULT 0, apply_round_off INTEGER NOT NULL DEFAULT 1, round_off REAL NOT NULL DEFAULT 0, grand_total REAL NOT NULL DEFAULT 0, advance_amount REAL NOT NULL DEFAULT 0, balance_amount REAL NOT NULL DEFAULT 0, terms_and_conditions TEXT NOT NULL DEFAULT "", created_at TEXT NOT NULL, updated_at TEXT NOT NULL)',
        );
        await rawDb.execute(
          'CREATE TABLE proposal_items (id INTEGER PRIMARY KEY AUTOINCREMENT, proposal_id INTEGER NOT NULL, description TEXT NOT NULL, quantity REAL NOT NULL DEFAULT 1, unit TEXT NOT NULL DEFAULT "Nos", rate REAL NOT NULL DEFAULT 0, amount REAL NOT NULL DEFAULT 0, sort_order INTEGER NOT NULL DEFAULT 0)',
        );
        await rawDb.insert('company_settings', {'id': 1, 'company_name': 'Sunurja Solar'});
        await rawDb.insert('customers', {
          'name': 'Legacy Customer',
          'mobile': '9988776655',
          'created_at': '2026-01-01',
          'updated_at': '2026-01-01',
        });
        await rawDb.insert('proposals', {
          'proposal_number': 'SS-PROP-2026-0099',
          'proposal_date': '2026-01-05',
          'validity_date': '2026-01-20',
          'customer_id': 1,
          'customer_name': 'Legacy Customer',
          'customer_mobile': '9988776655',
          'grand_total': 150000,
          'created_at': '2026-01-05',
          'updated_at': '2026-01-05',
        });
      },
    );
    await rawV1.close();

    final upgradedDb = DatabaseHelper.forTest(v1Path);
    final customers = await upgradedDb.getCustomers();
    final proposals = await upgradedDb.getProposals();
    final categories = await upgradedDb.getCategories();
    expect(customers.length, 1);
    expect(customers.first.name, 'Legacy Customer');
    expect(proposals.length, 1);
    expect(proposals.first.proposalNumber, 'SS-PROP-2026-0099');
    expect(categories.length, greaterThanOrEqualTo(7));
    await upgradedDb.close();
  });

  test('Backup & restore SQLite database and reject invalid files', () async {
    await db.insertCustomer(
      const Customer(name: 'Backup Customer', mobile: '9000000001'),
    );
    final backupPath = p.join(tempDir.path, 'backup.db');
    await db.copyDatabaseToFile(backupPath);
    expect(await File(backupPath).exists(), true);

    await db.insertCustomer(
      const Customer(name: 'Post-Backup Customer', mobile: '9000000002'),
    );
    expect((await db.getCustomers()).length, 2);

    await db.restoreDatabaseFromFile(backupPath);
    final restored = await db.getCustomers();
    expect(restored.length, 1);
    expect(restored.first.name, 'Backup Customer');

    final badFile = File(p.join(tempDir.path, 'not_a_db.txt'));
    await badFile.writeAsString('not sqlite');
    expect(
      () => db.restoreDatabaseFromFile(badFile.path),
      throwsFormatException,
    );
  });

  test(
      'Proposal (with Goods/Services GST allocation) and Invoice A4 PDFs generate valid PDF bytes',
      () async {
    ByteData loadAssetFont(String fileName) {
      final bytes = File(p.join('assets', 'fonts', fileName)).readAsBytesSync();
      return ByteData.sublistView(bytes);
    }

    PdfService.instance.setFontsForTest(
      regular: loadAssetFont('Roboto-Regular.ttf'),
      bold: loadAssetFont('Roboto-Bold.ttf'),
      italic: loadAssetFont('Roboto-Italic.ttf'),
    );

    final company = CompanySettings.defaults().copyWith(
      address: 'Pune, Maharashtra',
      mobile: '9876543210',
      gstNumber: '27ABCDE1234F1Z5',
      bankName: 'HDFC Bank',
      accountNumber: '50200012345678',
      ifscCode: 'HDFC0001234',
      upiId: 'sunurja@hdfcbank',
      authorizedPersonName: 'Sunurja Director',
    );

    final proposalBytes = await PdfService.instance.generateProposalPdf(
      company: company,
      proposal: Proposal(
        proposalNumber: 'SS-PROP-2026-0001',
        proposalDate: '2026-12-01',
        validityDate: '2026-12-16',
        customerName: 'Ramesh Shinde',
        customerMobile: '9823001122',
        customerAddress: 'Satara, Maharashtra',
        consumerNumber: '1700123456',
        systemCapacityKw: 3.0,
        panelBrand: 'Adani Solar',
        panelModel: 'TOPCon 600',
        panelWattage: 600,
        panelQuantity: 5,
        inverterBrand: 'Growatt',
        inverterModel: 'MIN 3000',
        inverterCapacity: '3 kW',
        structureType: 'GI Hot-Dip Elevated',
        systemType: 'On-grid',
        estimatedGeneration: '~12 Units / Day',
        pricingMode: 'manual_final',
        manualFinalPrice: 108900,
        gstAllocationEnabled: true,
        goodsAllocationPct: 70,
        goodsGstRate: 5,
        servicesAllocationPct: 30,
        servicesGstRate: 18,
        goodsTaxable: 70000,
        goodsGstAmount: 3500,
        servicesTaxable: 30000,
        servicesGstAmount: 5400,
        subtotal: 108900,
        gstEnabled: true,
        supplyType: GstSupplyType.intraState,
        cgst: 4450,
        sgst: 4450,
        grandTotal: 108900,
        subsidyEnabled: true,
        subsidyAmount: 78000,
        advanceAmount: 30000,
        balanceAmount: 78900,
        items: List.generate(
          10,
          (i) => ProposalItem(
            description: 'Solar Component Item ${i + 1}',
            brandName: 'Adani Solar',
            modelName: 'TOPCon 600',
            specification: '600 Wp Bifacial',
            quantity: 1,
            unit: 'Nos',
            rate: 8000,
            amount: 8000,
          ),
        ),
      ),
    );

    expect(proposalBytes.length, greaterThan(2000));
    expect(String.fromCharCodes(proposalBytes.take(5)), '%PDF-');

    // Also verify PDF generation succeeds cleanly when logo is explicitly removed
    final noLogoPdf = await PdfService.instance.generateProposalPdf(
      company: company.copyWith(logoPath: CompanySettings.noLogoSentinel),
      proposal: const Proposal(
        proposalNumber: 'SS-PROP-2026-0002',
        proposalDate: '2026-12-01',
        validityDate: '2026-12-16',
        customerName: 'No Logo Test',
        customerMobile: '9800000000',
        panelWattage: 550,
        panelQuantity: 6,
        inverterCapacity: '3.00 kW',
        systemCapacityKw: 3.3,
        grandTotal: 150000,
      ),
    );
    expect(String.fromCharCodes(noLogoPdf.take(5)), '%PDF-');

    final invoiceBytes = await PdfService.instance.generateInvoicePdf(
      company: company,
      invoice: const Invoice(
        invoiceNumber: 'SS-INV-2026-0001',
        invoiceDate: '2026-12-01',
        customerName: 'Ramesh Shinde',
        customerMobile: '9823001122',
        customerAddress: 'Satara, Maharashtra',
        customerGstNumber: '27AAAAA0000A1Z5',
        isGstInvoice: true,
        gstPercentage: 5,
        supplyType: GstSupplyType.intraState,
        subtotal: 260000,
        discount: 10000,
        taxableAmount: 250000,
        cgst: 6250,
        sgst: 6250,
        grandTotal: 262500,
        receivedAmount: 150000,
        balanceAmount: 112500,
        paymentStatus: PaymentStatus.partial,
        items: [
          InvoiceItem(
            description: '5 kW Solar PV Complete System',
            hsnCode: '8541',
            quantity: 1,
            unit: 'Set',
            rate: 260000,
            discount: 10000,
            amount: 250000,
          ),
        ],
      ),
    );

    expect(invoiceBytes.length, greaterThan(2000));
    expect(String.fromCharCodes(invoiceBytes.take(5)), '%PDF-');

    // Default CompanySettings keeps independent generic defaults (no hardcoded vendor data)
    expect(CompanySettings.defaults().companyName, 'My Solar Business');
    expect(CompanySettings.defaults().mobile, '');

    // Verify PNG Stamp / Signature embeds cleanly into Proposal & Invoice PDFs
    final stampImg = img.Image(width: 60, height: 60);
    img.fill(stampImg, color: img.ColorRgb8(13, 43, 82));
    final stampFile = File(p.join(tempDir.path, 'stamp.png'));
    await stampFile.writeAsBytes(img.encodePng(stampImg));

    const stampTestInvoice = Invoice(
      invoiceNumber: 'SS-INV-2026-0002',
      invoiceDate: '2026-12-01',
      customerName: 'Stamp Test',
      customerMobile: '9800000000',
      grandTotal: 100000,
    );
    final withoutStampBytes = await PdfService.instance.generateInvoicePdf(
      company: company.copyWith(signaturePath: ''),
      invoice: stampTestInvoice,
    );
    final withStampBytes = await PdfService.instance.generateInvoicePdf(
      company: company.copyWith(signaturePath: stampFile.path),
      invoice: stampTestInvoice,
    );
    expect(String.fromCharCodes(withStampBytes.take(5)), '%PDF-');
    expect(withStampBytes.length, greaterThan(withoutStampBytes.length));
  });

  test('Invoice item HSN code persists across save and reload', () async {
    final invId = await db.saveInvoice(
      const Invoice(
        invoiceNumber: 'SS-INV-2026-0099',
        invoiceDate: '2026-12-02',
        customerName: 'HSN Test Customer',
        customerMobile: '9876543210',
        isGstInvoice: true,
        gstPercentage: 5,
        subtotal: 185000,
        taxableAmount: 185000,
        cgst: 4625,
        sgst: 4625,
        grandTotal: 194250,
        items: [
          InvoiceItem(
            description: 'Solar PV Modules',
            hsnCode: '8541',
            quantity: 6,
            unit: 'Nos',
            rate: 16500,
            amount: 99000,
          ),
          InvoiceItem(
            description: 'Grid-Tied Inverter',
            hsnCode: '8504',
            quantity: 1,
            unit: 'Nos',
            rate: 86000,
            amount: 86000,
          ),
        ],
      ),
    );
    final loaded = await db.getInvoiceById(invId);
    expect(loaded, isNotNull);
    expect(loaded!.items.length, 2);
    expect(loaded.items[0].hsnCode, '8541');
    expect(loaded.items[1].hsnCode, '8504');
  });

  test('Fresh database seeds default solar components and As Required cable units',
      () async {
    final components = await db.getComponents();
    expect(components.length, greaterThanOrEqualTo(10));

    final names = components.map((c) => c.componentName).toList();
    expect(names, containsAll(['Solar PV Modules', 'DC Cable', 'AC Cable']));

    final dcCable = components.firstWhere((c) => c.componentName == 'DC Cable');
    final acCable = components.firstWhere((c) => c.componentName == 'AC Cable');
    final acdbDcdb =
        components.firstWhere((c) => c.componentName == 'ACDB & DCDB');
    expect(dcCable.brandName, 'Polycab');
    expect(dcCable.unitName, 'As Required');
    expect(acCable.brandName, 'Polycab');
    expect(acCable.unitName, 'As Required');
    expect(acdbDcdb.brandName, 'L&T');
    expect(acdbDcdb.unitName, 'Set');
  });

  test(
      'Duplicate proposal or invoice number on new insert auto-assigns next unique number',
      () async {
    const p1 = Proposal(
      proposalNumber: 'SS-PROP-2026-0001',
      proposalDate: '2026-12-02',
      validityDate: '2026-12-17',
      customerName: 'First',
      customerMobile: '9800000001',
      grandTotal: 150000,
    );
    final id1 = await db.saveProposal(p1);
    final id2 = await db.saveProposal(p1);
    expect(id2, isNot(id1));
    final saved2 = await db.getProposalById(id2);
    expect(saved2!.proposalNumber, 'SS-PROP-2026-0002');

    const inv1 = Invoice(
      invoiceNumber: 'SS-INV-2026-0001',
      invoiceDate: '2026-12-02',
      customerName: 'First Inv',
      customerMobile: '9800000001',
      grandTotal: 150000,
    );
    final invId1 = await db.saveInvoice(inv1);
    final invId2 = await db.saveInvoice(inv1);
    expect(invId2, isNot(invId1));
    final savedInv2 = await db.getInvoiceById(invId2);
    expect(savedInv2!.invoiceNumber, 'SS-INV-2026-0002');
  });
}
