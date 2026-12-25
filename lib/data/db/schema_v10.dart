import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class SchemaV10 {
  SchemaV10._();

  static const _uuid = Uuid();

  static const List<String> syncableTables = [
    'company_settings',
    'component_categories',
    'brands',
    'models',
    'specifications',
    'units',
    'components',
    'component_prices',
    'customers',
    'customer_sites',
    'proposals',
    'proposal_items',
    'invoices',
    'invoice_items',
    'payments',
    'site_payments',
    'suppliers',
    'site_expenses',
    'supplier_transactions',
  ];

  static Future<void> apply(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customer_sites (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        sync_id TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
        site_name TEXT NOT NULL,
        site_address TEXT NOT NULL DEFAULT '',
        gps_lat REAL,
        gps_lng REAL,
        gps_address TEXT NOT NULL DEFAULT '',
        roof_type TEXT NOT NULL DEFAULT 'RCC',
        roof_length REAL NOT NULL DEFAULT 0,
        roof_width REAL NOT NULL DEFAULT 0,
        photo_urls TEXT NOT NULL DEFAULT '[]',
        proposed_capacity_kw REAL NOT NULL DEFAULT 0,
        panel_brand TEXT NOT NULL DEFAULT '',
        panel_model TEXT NOT NULL DEFAULT '',
        panel_wattage REAL NOT NULL DEFAULT 0,
        panel_quantity INTEGER NOT NULL DEFAULT 0,
        total_dc_kw REAL NOT NULL DEFAULT 0,
        inverter_brand TEXT NOT NULL DEFAULT '',
        inverter_model TEXT NOT NULL DEFAULT '',
        inverter_ac_kw TEXT NOT NULL DEFAULT '',
        inverter_quantity INTEGER NOT NULL DEFAULT 1,
        gi_pipe_40x40 REAL NOT NULL DEFAULT 0,
        gi_pipe_80x40 REAL NOT NULL DEFAULT 0,
        rafter_length REAL NOT NULL DEFAULT 0,
        purlin_length REAL NOT NULL DEFAULT 0,
        purlin_qty INTEGER NOT NULL DEFAULT 0,
        structure_height REAL NOT NULL DEFAULT 0,
        panel_gap REAL NOT NULL DEFAULT 0,
        total_pipe_qty REAL NOT NULL DEFAULT 0,
        estimated_pipe_weight REAL NOT NULL DEFAULT 0,
        structure_cost REAL NOT NULL DEFAULT 0,
        electrical_materials TEXT NOT NULL DEFAULT '[]',
        material_cost REAL NOT NULL DEFAULT 0,
        labour_cost REAL NOT NULL DEFAULT 0,
        transport_cost REAL NOT NULL DEFAULT 0,
        installation_cost REAL NOT NULL DEFAULT 0,
        other_cost REAL NOT NULL DEFAULT 0,
        total_site_cost REAL NOT NULL DEFAULT 0,
        agreed_amount REAL NOT NULL DEFAULT 0,
        site_status TEXT NOT NULL DEFAULT 'Running',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS site_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        sync_id TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        customer_id INTEGER REFERENCES customers(id) ON DELETE SET NULL,
        site_id INTEGER REFERENCES customer_sites(id) ON DELETE SET NULL,
        invoice_id INTEGER REFERENCES invoices(id) ON DELETE SET NULL,
        category TEXT NOT NULL DEFAULT 'Partial Payment',
        amount REAL NOT NULL DEFAULT 0,
        payment_date TEXT NOT NULL,
        payment_mode TEXT NOT NULL DEFAULT 'Cash',
        transaction_ref TEXT NOT NULL DEFAULT '',
        received_by TEXT NOT NULL DEFAULT '',
        remarks TEXT NOT NULL DEFAULT '',
        receipt_url TEXT NOT NULL DEFAULT '',
        is_confirmed INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS suppliers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        sync_id TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        name TEXT NOT NULL,
        mobile TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        gstin TEXT NOT NULL DEFAULT '',
        opening_balance REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS site_expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        sync_id TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        site_id INTEGER REFERENCES customer_sites(id) ON DELETE SET NULL,
        supplier_id INTEGER REFERENCES suppliers(id) ON DELETE SET NULL,
        expense_date TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL DEFAULT 0,
        gst_amount REAL NOT NULL DEFAULT 0,
        payment_status TEXT NOT NULL DEFAULT 'Paid',
        payment_mode TEXT NOT NULL DEFAULT 'Cash',
        supplier_or_person TEXT NOT NULL DEFAULT '',
        bill_url TEXT NOT NULL DEFAULT '',
        remarks TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        sync_id TEXT NOT NULL DEFAULT '',
        sync_status TEXT NOT NULL DEFAULT 'pending',
        supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE CASCADE,
        site_id INTEGER REFERENCES customer_sites(id) ON DELETE SET NULL,
        txn_type TEXT NOT NULL DEFAULT 'purchase',
        amount REAL NOT NULL DEFAULT 0,
        txn_date TEXT NOT NULL,
        payment_mode TEXT NOT NULL DEFAULT '',
        transaction_ref TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vendor_id TEXT NOT NULL DEFAULT '',
        table_name TEXT NOT NULL,
        record_sync_id TEXT NOT NULL,
        operation TEXT NOT NULL DEFAULT 'upsert',
        payload TEXT NOT NULL DEFAULT '{}',
        status TEXT NOT NULL DEFAULT 'pending',
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(vendor_id, table_name, record_sync_id)
      )
    ''');

    // Extend existing tables with multi-tenant & sync columns
    for (final table in syncableTables) {
      await _addCol(db, table, 'vendor_id', "TEXT NOT NULL DEFAULT ''");
      await _addCol(db, table, 'sync_id', "TEXT NOT NULL DEFAULT ''");
      await _addCol(db, table, 'sync_status', "TEXT NOT NULL DEFAULT 'pending'");
      await _addCol(db, table, 'updated_at', "TEXT NOT NULL DEFAULT ''");
      await _addCol(db, table, 'deleted_at', "TEXT NOT NULL DEFAULT ''");
    }

    // Extend customers with full SIYA SOLARONE fields
    await _addCol(db, 'customers', 'alternate_mobile', "TEXT NOT NULL DEFAULT ''");
    await _addCol(db, 'customers', 'village', "TEXT NOT NULL DEFAULT ''");
    await _addCol(db, 'customers', 'taluka', "TEXT NOT NULL DEFAULT ''");
    await _addCol(db, 'customers', 'sanction_load', "TEXT NOT NULL DEFAULT ''");
    await _addCol(db, 'customers', 'monthly_units', 'REAL NOT NULL DEFAULT 0');
    await _addCol(db, 'customers', 'customer_type', "TEXT NOT NULL DEFAULT 'Residential'");
    await _addCol(db, 'customers', 'remarks', "TEXT NOT NULL DEFAULT ''");

    // Link proposals & invoices to sites and copy lineage
    await _addCol(db, 'proposals', 'site_id', 'INTEGER');
    await _addCol(db, 'proposals', 'copied_from_proposal_id', 'INTEGER');
    await _addCol(
      db,
      'proposal_items',
      'item_category',
      "TEXT NOT NULL DEFAULT 'Other Components'",
    );
    await _addCol(db, 'invoices', 'site_id', 'INTEGER');

    // Indexes for new tables & sync lookup
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_customer_sites_customer ON customer_sites(customer_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_payments_site ON site_payments(site_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_site_expenses_site ON site_expenses(site_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_supplier_txns_supp ON supplier_transactions(supplier_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_queue_status ON sync_queue(vendor_id, status)',
    );

    // Backfill village from legacy village_city if empty
    final custCols = await db.rawQuery('PRAGMA table_info(customers)');
    if (custCols.any((c) => c['name'] == 'village_city') &&
        custCols.any((c) => c['name'] == 'village')) {
      await db.execute('''
        UPDATE customers
        SET village = village_city
        WHERE (village = '' OR village IS NULL) AND village_city != ''
      ''');
    }

    // Backfill sync_id UUIDs for any existing rows created prior to v10
    final now = DateTime.now().toIso8601String();
    for (final table in syncableTables) {
      final cols = await db.rawQuery('PRAGMA table_info($table)');
      if (cols.isEmpty) continue;
      final rows = await db.query(
        table,
        columns: ['id', 'sync_id', 'updated_at'],
        where: "sync_id = '' OR sync_id IS NULL",
      );
      for (final row in rows) {
        final id = row['id'];
        if (id == null) continue;
        final existingUpdated = (row['updated_at'] as String?) ?? '';
        await db.update(
          table,
          {
            'sync_id': _uuid.v4(),
            if (existingUpdated.isEmpty) 'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
  }

  static Future<void> _addCol(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.isEmpty) return;
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }
}
