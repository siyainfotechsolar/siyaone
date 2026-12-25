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
import 'package:sunurja_solar/data/services/supabase_sync_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sunurja_sync_test_');
    db = DatabaseHelper.forTest(p.join(tempDir.path, 'sync_test.db'));
    await db.database;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('SupabaseConfig provides project URL and publishable key', () {
    expect(SupabaseConfig.isConfigured, true);
    expect(SupabaseConfig.url, 'https://ldrvghqibwlzfxvvignu.supabase.co');
    expect(SupabaseConfig.publishableKey, startsWith('sb_publishable_'));
  });

  test('Cloud row mappers round-trip booleans, timestamps, and foreign keys', () {
    const userId = '00000000-0000-0000-0000-000000000001';
    final localProposal = <String, Object?>{
      'id': 12,
      'proposal_number': 'SS-PROP-2026-0012',
      'proposal_date': '2026-12-02',
      'validity_date': '2026-12-17',
      'customer_id': 4,
      'customer_name': 'Asha Patel',
      'customer_mobile': '9876543210',
      'gst_allocation_enabled': 1,
      'discount_is_percent': 0,
      'gst_enabled': 1,
      'apply_round_off': 1,
      'subsidy_enabled': 1,
      'created_at': '2026-12-02T10:00:00.000',
      'updated_at': '',
    };

    final cloudProposal = SupabaseSyncService.mapLocalRowToCloud(
      table: 'proposals',
      localRow: localProposal,
      userId: userId,
      fallbackTimestamp: '2026-12-02T06:30:00.000Z',
    );

    expect(cloudProposal['user_id'], userId);
    expect(cloudProposal['local_id'], 12);
    expect(cloudProposal['local_customer_id'], 4);
    expect(cloudProposal.containsKey('id'), false);
    expect(cloudProposal['gst_allocation_enabled'], true);
    expect(cloudProposal['discount_is_percent'], false);
    expect(cloudProposal['updated_at'], '2026-12-02T06:30:00.000Z');

    final restoredLocal = SupabaseSyncService.mapCloudRowToLocal(
      table: 'proposals',
      cloudRow: {
        'id': 'uuid-prop-12',
        ...cloudProposal,
      },
    );

    expect(restoredLocal['id'], 12);
    expect(restoredLocal['customer_id'], 4);
    expect(restoredLocal['gst_allocation_enabled'], 1);
    expect(restoredLocal['discount_is_percent'], 0);
    expect(restoredLocal['proposal_number'], 'SS-PROP-2026-0012');
  });

  test('exportAllTablesForSync & replaceAllFromCloudSnapshot round-trip full DB',
      () async {
    await db.saveCompanySettings(
      CompanySettings.defaults().copyWith(
        companyName: 'Cloud Synced Solar Co',
        upiId: 'cloud@upi',
      ),
    );
    final custId = await db.insertCustomer(
      const Customer(
        name: 'Cloud Customer',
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
        customerName: 'Cloud Customer',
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
        customerName: 'Cloud Customer',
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

    final exported = await db.exportAllTablesForSync();
    expect(exported.keys, containsAll(DatabaseHelper.syncTableOrder));
    expect(exported['customers']!.length, 1);
    expect(exported['proposals']!.length, 1);
    expect(exported['proposal_items']!.length, 1);
    expect(exported['invoices']!.length, 1);
    expect(exported['invoice_items']!.length, 1);
    expect(exported['payments']!.length, 1);

    // Simulate cloud transform & restore into a brand new empty SQLite DB
    const userId = '00000000-0000-0000-0000-000000000002';
    final simulatedCloudSnapshot = <String, List<Map<String, Object?>>>{};
    for (final table in DatabaseHelper.syncTableOrder) {
      simulatedCloudSnapshot[table] = exported[table]!
          .map(
            (r) => SupabaseSyncService.mapLocalRowToCloud(
              table: table,
              localRow: r,
              userId: userId,
            ),
          )
          .map(
            (c) => SupabaseSyncService.mapCloudRowToLocal(
              table: table,
              cloudRow: c,
            ),
          )
          .toList();
    }

    final restoreDb = DatabaseHelper.forTest(
      p.join(tempDir.path, 'restored_from_cloud.db'),
    );
    addTearDown(() async => restoreDb.close());
    await restoreDb.replaceAllFromCloudSnapshot(simulatedCloudSnapshot);

    final settings = await restoreDb.getCompanySettings();
    final customers = await restoreDb.getCustomers();
    final proposals = await restoreDb.getProposals();
    final invoices = await restoreDb.getInvoices();

    expect(settings.companyName, 'Cloud Synced Solar Co');
    expect(settings.upiId, 'cloud@upi');
    expect(customers.length, 1);
    expect(customers.first.name, 'Cloud Customer');
    expect(proposals.length, 1);
    expect(proposals.first.items.length, 1);
    expect(proposals.first.subsidyEnabled, true);
    expect(invoices.length, 1);
    expect(invoices.first.payments.length, 1);
    expect(invoices.first.items.first.hsnCode, '8541');
  });
}
