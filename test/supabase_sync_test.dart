import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/core/config/supabase_config.dart';
import 'package:sunurja_solar/core/utils/tax_calculator.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/data/models/company_settings.dart';
import 'package:sunurja_solar/data/models/customer.dart';
import 'package:sunurja_solar/data/models/invoice.dart';
import 'package:sunurja_solar/data/models/proposal.dart';
import 'package:sunurja_solar/data/services/offline_sync_engine.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('siya_sync_test_');
    db = DatabaseHelper.forTest(
      p.join(tempDir.path, 'sync_test.db'),
      vendorId: 'test-vendor-1',
    );
    await db.database;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('SupabaseConfig targets SIYA SOLARONE Supabase project', () {
    expect(SupabaseConfig.isConfigured, true);
    expect(SupabaseConfig.url, 'https://ldrvghqibwlzfxvvignu.supabase.co');
    expect(SupabaseConfig.publishableKey, startsWith('sb_publishable_'));
  });

  test('SyncStatusSnapshot formats status labels accurately', () {
    expect(const SyncStatusSnapshot().label, 'Synced');
    expect(
      const SyncStatusSnapshot(
        state: SyncVisualState.pending,
        pendingCount: 3,
      ).label,
      'Pending (3)',
    );
    expect(
      const SyncStatusSnapshot(state: SyncVisualState.syncing).label,
      'Syncing...',
    );
    expect(
      const SyncStatusSnapshot(
        state: SyncVisualState.failed,
        failedCount: 2,
      ).label,
      'Sync Failed (2)',
    );
  });

  test('SchemaV10 non-destructively upgrades v9 database and preserves rows',
      () async {
    final legacyPath = p.join(tempDir.path, 'legacy_v9.db');
    final rawDb = await openDatabase(
      legacyPath,
      version: 9,
      onCreate: (d, v) async {
        await d.execute('''
          CREATE TABLE company_settings (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            company_name TEXT NOT NULL DEFAULT 'Sunurja Solar',
            address TEXT NOT NULL DEFAULT '',
            mobile TEXT NOT NULL DEFAULT '',
            whatsapp_number TEXT NOT NULL DEFAULT '',
            email TEXT NOT NULL DEFAULT '',
            gst_number TEXT NOT NULL DEFAULT '',
            logo_path TEXT NOT NULL DEFAULT '',
            signature_path TEXT NOT NULL DEFAULT '',
            bank_details TEXT NOT NULL DEFAULT '',
            upi_id TEXT NOT NULL DEFAULT '',
            proposal_terms TEXT NOT NULL DEFAULT '',
            invoice_terms TEXT NOT NULL DEFAULT ''
          )
        ''');
        await d.execute('''
          CREATE TABLE customers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            mobile TEXT NOT NULL,
            address TEXT NOT NULL DEFAULT '',
            village_city TEXT NOT NULL DEFAULT '',
            district TEXT NOT NULL DEFAULT '',
            consumer_number TEXT NOT NULL DEFAULT '',
            gst_number TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE proposals (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            proposal_number TEXT NOT NULL UNIQUE,
            proposal_date TEXT NOT NULL,
            validity_date TEXT NOT NULL,
            customer_id INTEGER,
            customer_name TEXT NOT NULL,
            customer_mobile TEXT NOT NULL,
            customer_address TEXT NOT NULL DEFAULT '',
            consumer_number TEXT NOT NULL DEFAULT '',
            system_type TEXT NOT NULL DEFAULT 'On-Grid',
            capacity_kw TEXT NOT NULL DEFAULT '3 kW',
            panel_brand TEXT NOT NULL DEFAULT '',
            panel_wattage TEXT NOT NULL DEFAULT '',
            panel_quantity INTEGER NOT NULL DEFAULT 0,
            inverter_brand TEXT NOT NULL DEFAULT '',
            inverter_capacity TEXT NOT NULL DEFAULT '',
            structure_type TEXT NOT NULL DEFAULT '',
            battery_brand TEXT NOT NULL DEFAULT '',
            gst_allocation_enabled INTEGER NOT NULL DEFAULT 0,
            discount REAL NOT NULL DEFAULT 0,
            discount_is_percent INTEGER NOT NULL DEFAULT 0,
            gst_enabled INTEGER NOT NULL DEFAULT 1,
            gst_percentage REAL NOT NULL DEFAULT 13.8,
            apply_round_off INTEGER NOT NULL DEFAULT 1,
            round_off_amount REAL NOT NULL DEFAULT 0,
            subsidy_enabled INTEGER NOT NULL DEFAULT 0,
            subsidy_amount REAL NOT NULL DEFAULT 0,
            grand_total REAL NOT NULL DEFAULT 0,
            effective_cost REAL NOT NULL DEFAULT 0,
            payment_terms TEXT NOT NULL DEFAULT '',
            terms_and_conditions TEXT NOT NULL DEFAULT '',
            status TEXT NOT NULL DEFAULT 'Draft',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE proposal_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            proposal_id INTEGER NOT NULL,
            component_id INTEGER,
            description TEXT NOT NULL,
            brand TEXT NOT NULL DEFAULT '',
            model TEXT NOT NULL DEFAULT '',
            specification TEXT NOT NULL DEFAULT '',
            quantity REAL NOT NULL DEFAULT 1,
            unit TEXT NOT NULL DEFAULT 'Nos',
            rate REAL NOT NULL DEFAULT 0,
            amount REAL NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 0,
            item_type TEXT NOT NULL DEFAULT 'Material',
            gst_rate REAL NOT NULL DEFAULT 5
          )
        ''');
        await d.execute('''
          CREATE TABLE invoices (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            invoice_number TEXT NOT NULL UNIQUE,
            invoice_date TEXT NOT NULL,
            proposal_id INTEGER,
            customer_id INTEGER,
            customer_name TEXT NOT NULL,
            customer_mobile TEXT NOT NULL,
            customer_address TEXT NOT NULL DEFAULT '',
            customer_gst TEXT NOT NULL DEFAULT '',
            is_gst_invoice INTEGER NOT NULL DEFAULT 1,
            gst_percentage REAL NOT NULL DEFAULT 13.8,
            supply_type TEXT NOT NULL DEFAULT 'Intra-State',
            discount REAL NOT NULL DEFAULT 0,
            discount_is_percent INTEGER NOT NULL DEFAULT 0,
            apply_round_off INTEGER NOT NULL DEFAULT 1,
            round_off_amount REAL NOT NULL DEFAULT 0,
            grand_total REAL NOT NULL DEFAULT 0,
            received_amount REAL NOT NULL DEFAULT 0,
            balance_amount REAL NOT NULL DEFAULT 0,
            payment_status TEXT NOT NULL DEFAULT 'Unpaid',
            terms_and_conditions TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE invoice_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            invoice_id INTEGER NOT NULL,
            component_id INTEGER,
            description TEXT NOT NULL,
            hsn_code TEXT NOT NULL DEFAULT '',
            quantity REAL NOT NULL DEFAULT 1,
            unit TEXT NOT NULL DEFAULT 'Nos',
            rate REAL NOT NULL DEFAULT 0,
            amount REAL NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await d.execute('''
          CREATE TABLE payments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            invoice_id INTEGER NOT NULL,
            amount REAL NOT NULL,
            payment_date TEXT NOT NULL,
            payment_mode TEXT NOT NULL DEFAULT 'Cash',
            reference TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE component_categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            sort_order INTEGER NOT NULL DEFAULT 0,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE brands (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE models (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            brand_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE specifications (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            spec_text TEXT NOT NULL UNIQUE,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE units (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE components (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category_id INTEGER NOT NULL,
            brand_id INTEGER,
            model_id INTEGER,
            spec_id INTEGER,
            unit_id INTEGER,
            name TEXT NOT NULL,
            default_item_type TEXT NOT NULL DEFAULT 'Material',
            default_gst_rate REAL NOT NULL DEFAULT 5,
            hsn_code TEXT NOT NULL DEFAULT '',
            is_active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await d.execute('''
          CREATE TABLE component_prices (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            component_id INTEGER NOT NULL,
            rate REAL NOT NULL,
            effective_from TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await d.insert('customers', {
          'name': 'Legacy Sub Vendor Customer',
          'mobile': '9898989898',
          'village_city': 'Anand',
          'district': 'Anand',
          'created_at': '2026-01-10T10:00:00.000Z',
        });
      },
    );
    await rawDb.close();

    final upgradedHelper = DatabaseHelper.forTest(legacyPath);
    addTearDown(() async => upgradedHelper.close());

    final upgradedDb = await upgradedHelper.database;
    final customers = await upgradedHelper.getCustomers();
    expect(customers.length, 1);
    expect(customers.first.name, 'Legacy Sub Vendor Customer');

    final rawCustomers = await upgradedDb.query('customers');
    expect((rawCustomers.first['sync_id'] as String).isNotEmpty, true);
    expect(rawCustomers.first['village'], 'Anand');

    final tables = (await upgradedDb.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    ))
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      tables,
      containsAll([
        'customer_sites',
        'site_payments',
        'suppliers',
        'site_expenses',
        'supplier_transactions',
        'sync_queue',
      ]),
    );
  });

  test('Per-vendor SQLite switching isolates vendor databases cleanly', () async {
    final helper = DatabaseHelper.instance;
    final dirA = p.join(tempDir.path, 'vendor_isolation');
    await Directory(dirA).create(recursive: true);

    final helperA = DatabaseHelper.forTest(p.join(dirA, 'siya_solarone_va.db'));
    final helperB = DatabaseHelper.forTest(p.join(dirA, 'siya_solarone_vb.db'));
    addTearDown(() async {
      await helperA.close();
      await helperB.close();
    });

    await helperA.insertCustomer(
      const Customer(name: 'Customer A', mobile: '9111111111'),
    );
    await helperB.insertCustomer(
      const Customer(name: 'Customer B', mobile: '9222222222'),
    );

    final listA = await helperA.getCustomers();
    final listB = await helperB.getCustomers();
    expect(listA.map((c) => c.name).toList(), ['Customer A']);
    expect(listB.map((c) => c.name).toList(), ['Customer B']);

    // Verify switchVendorDatabase sets active vendor path formatting without throw.
    await helper.switchVendorDatabase('vendor-test-id');
    expect(
      await helper.getDatabaseFilePath(),
      endsWith('siya_solarone_vendor-test-id.db'),
    );
    await helper.switchVendorDatabase('');
  });

  test('Mutations enqueue sync_queue items and handle fail/retry/synced transitions',
      () async {
    await db.saveCompanySettings(
      CompanySettings.defaults().copyWith(companyName: 'Sunrise Solar Vendor'),
    );
    final custId = await db.insertCustomer(
      const Customer(
        name: 'Queue Customer',
        mobile: '9988776655',
        address: 'Surat',
      ),
    );
    await db.saveProposal(
      Proposal(
        proposalNumber: 'SS-PROP-2026-0101',
        proposalDate: '2026-12-02',
        validityDate: '2026-12-17',
        customerId: custId,
        customerName: 'Queue Customer',
        customerMobile: '9988776655',
        grandTotal: 175000,
        subsidyEnabled: true,
        items: const [
          ProposalItem(
            description: '550W Solar Panel',
            quantity: 6,
            unit: 'Nos',
            rate: 15000,
            amount: 90000,
          ),
        ],
      ),
    );
    await db.saveInvoice(
      Invoice(
        invoiceNumber: 'SS-INV-2026-0101',
        invoiceDate: '2026-12-02',
        customerId: custId,
        customerName: 'Queue Customer',
        customerMobile: '9988776655',
        isGstInvoice: true,
        gstPercentage: 5,
        supplyType: GstSupplyType.intraState,
        grandTotal: 105000,
        receivedAmount: 25000,
        balanceAmount: 80000,
        paymentStatus: PaymentStatus.partial,
        items: const [
          InvoiceItem(
            description: 'Solar Kit',
            hsnCode: '8541',
            quantity: 1,
            unit: 'Set',
            rate: 100000,
            amount: 100000,
          ),
        ],
      ),
    );

    final countsBefore = await db.getSyncQueueCounts('test-vendor-1');
    expect(countsBefore.pending, greaterThanOrEqualTo(4));
    expect(countsBefore.failed, 0);

    final items = await db.getSyncQueueItems('test-vendor-1');
    final first = items.first;
    final qId = first['id'] as int;
    final table = first['table_name'] as String;
    final syncId = first['record_sync_id'] as String;

    // Mark failed -> verify failed count increments
    await db.markSyncItemFailed(
      queueId: qId,
      table: table,
      syncId: syncId,
      error: 'Simulated offline timeout',
    );
    final countsFailed = await db.getSyncQueueCounts('test-vendor-1');
    expect(countsFailed.failed, 1);

    // Retry failed -> returns to pending
    await db.retryFailedSyncItems('test-vendor-1');
    final countsRetry = await db.getSyncQueueCounts('test-vendor-1');
    expect(countsRetry.failed, 0);

    // Mark synced -> removes from queue and sets row sync_status='synced'
    await db.markSyncItemSynced(
      queueId: qId,
      table: table,
      syncId: syncId,
      isDelete: false,
    );
    final rowAfter = await db.getLocalRowBySyncId(table, syncId);
    expect(rowAfter?['sync_status'], 'synced');
  });

  test('applyPulledCloudRow protects pending local edits against overwrite',
      () async {
    final custId = await db.insertCustomer(
      const Customer(name: 'Local Pending Name', mobile: '9000011111'),
    );
    final syncId = await db.getSyncIdForLocalId('customers', custId);
    expect(syncId, isNotNull);

    // Local row is currently sync_status='pending': pulled cloud update must NOT overwrite.
    final appliedWhilePending = await db.applyPulledCloudRow(
      table: 'customers',
      syncId: syncId!,
      localRow: {
        'vendor_id': 'v1',
        'name': 'Cloud Old Name',
        'mobile': '9000011111',
        'address': 'Vadodara',
        'village': 'Vadodara',
        'village_city': 'Vadodara',
        'district': 'Vadodara',
        'consumer_number': '',
        'gst_number': '',
        'created_at': '2026-12-01T10:00:00.000Z',
        'updated_at': '2026-12-01T10:00:00.000Z',
      },
    );
    expect(appliedWhilePending, false);
    final customersStillLocal = await db.getCustomers();
    expect(customersStillLocal.first.name, 'Local Pending Name');

    // Clear pending status (mark synced) and pull cloud update -> now applies!
    final items = await db.getSyncQueueItems('test-vendor-1');
    final custQueue = items.firstWhere((e) => e['record_sync_id'] == syncId);
    await db.markSyncItemSynced(
      queueId: custQueue['id'] as int,
      table: 'customers',
      syncId: syncId,
      isDelete: false,
    );

    final appliedWhenSynced = await db.applyPulledCloudRow(
      table: 'customers',
      syncId: syncId,
      localRow: {
        'vendor_id': 'v1',
        'name': 'Cloud Authoritative Name',
        'mobile': '9000011111',
        'address': 'Vadodara',
        'village': 'Vadodara',
        'village_city': 'Vadodara',
        'district': 'Vadodara',
        'consumer_number': '',
        'gst_number': '',
        'created_at': '2026-12-01T10:00:00.000Z',
        'updated_at': '2026-12-02T10:00:00.000Z',
      },
    );
    expect(appliedWhenSynced, true);
    final updatedCustomers = await db.getCustomers();
    expect(updatedCustomers.first.name, 'Cloud Authoritative Name');
  });
}
