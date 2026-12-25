import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/solar_presets.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/tax_calculator.dart';
import '../models/company_settings.dart';
import '../models/component_master.dart';
import '../models/customer.dart';
import '../models/customer_site.dart';
import '../models/finance_models.dart';
import '../models/invoice.dart';
import '../models/proposal.dart';
import 'schema_v10.dart';

class DashboardStats {
  final int totalProposals;
  final int totalInvoices;
  final int totalCustomers;
  final double pendingPaymentsAmount;
  final int pendingInvoicesCount;
  final int totalSites;
  final int runningSites;
  final int completedSites;
  final double customerPaymentsReceived;
  final double customerOutstanding;
  final double totalSiteExpenses;
  final double supplierOutstanding;
  final double estimatedProfit;
  final double actualProfit;

  const DashboardStats({
    this.totalProposals = 0,
    this.totalInvoices = 0,
    this.totalCustomers = 0,
    this.pendingPaymentsAmount = 0,
    this.pendingInvoicesCount = 0,
    this.totalSites = 0,
    this.runningSites = 0,
    this.completedSites = 0,
    this.customerPaymentsReceived = 0,
    this.customerOutstanding = 0,
    this.totalSiteExpenses = 0,
    this.supplierOutstanding = 0,
    this.estimatedProfit = 0,
    this.actualProfit = 0,
  });
}

class DatabaseHelper {
  static const String dbFileName = 'sunurja_solar.db';
  static const int dbVersion = 10;
  static const _uuid = Uuid();

  static final DatabaseHelper instance = DatabaseHelper._();

  DatabaseHelper._({this.customPath, String activeVendorId = ''})
      : _activeVendorId = activeVendorId;

  /// Creates an isolated [DatabaseHelper] instance for automated tests.
  factory DatabaseHelper.forTest(String path, {String vendorId = ''}) =>
      DatabaseHelper._(customPath: path, activeVendorId: vendorId);

  final String? customPath;
  Database? _db;
  String _activeVendorId = '';
  VoidCallback? onLocalMutation;

  String get activeVendorId => _activeVendorId;

  Future<void> switchVendorDatabase(String vendorId) async {
    final trimmed = vendorId.trim();
    if (_activeVendorId == trimmed && _db != null && _db!.isOpen) return;
    await close();
    _activeVendorId = trimmed;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<String> getDatabaseFilePath() async {
    if (customPath != null) return customPath!;
    final dbDir = await getDatabasesPath();
    final fileName = _activeVendorId.isEmpty
        ? dbFileName
        : 'siya_solarone_$_activeVendorId.db';
    return p.join(dbDir, fileName);
  }

  Future<Database> _initDb() async {
    final path = await getDatabaseFilePath();
    return openDatabase(
      path,
      version: dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE company_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        company_name TEXT NOT NULL,
        tagline TEXT NOT NULL DEFAULT 'Clean Solar Power • Smart Energy Solutions',
        logo_path TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        mobile TEXT NOT NULL DEFAULT '',
        whatsapp_number TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        gst_number TEXT NOT NULL DEFAULT '',
        pan_number TEXT NOT NULL DEFAULT '',
        bank_name TEXT NOT NULL DEFAULT '',
        account_number TEXT NOT NULL DEFAULT '',
        ifsc_code TEXT NOT NULL DEFAULT '',
        upi_id TEXT NOT NULL DEFAULT '',
        authorized_person_name TEXT NOT NULL DEFAULT '',
        signature_path TEXT NOT NULL DEFAULT '',
        terms_and_conditions TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        mobile TEXT NOT NULL,
        address TEXT NOT NULL DEFAULT '',
        village_city TEXT NOT NULL DEFAULT '',
        district TEXT NOT NULL DEFAULT '',
        consumer_number TEXT NOT NULL DEFAULT '',
        gst_number TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE proposals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        proposal_number TEXT NOT NULL UNIQUE,
        proposal_date TEXT NOT NULL,
        validity_date TEXT NOT NULL,
        customer_id INTEGER REFERENCES customers(id) ON DELETE SET NULL,
        customer_name TEXT NOT NULL,
        customer_mobile TEXT NOT NULL,
        customer_address TEXT NOT NULL DEFAULT '',
        consumer_number TEXT NOT NULL DEFAULT '',
        system_capacity_kw REAL NOT NULL DEFAULT 0,
        panel_brand TEXT NOT NULL DEFAULT '',
        panel_model TEXT NOT NULL DEFAULT '',
        panel_wattage REAL NOT NULL DEFAULT 0,
        panel_quantity INTEGER NOT NULL DEFAULT 0,
        inverter_brand TEXT NOT NULL DEFAULT '',
        inverter_model TEXT NOT NULL DEFAULT '',
        inverter_capacity TEXT NOT NULL DEFAULT '',
        structure_type TEXT NOT NULL DEFAULT '',
        system_type TEXT NOT NULL DEFAULT 'On-grid',
        estimated_generation TEXT NOT NULL DEFAULT '',
        pricing_mode TEXT NOT NULL DEFAULT 'itemized',
        manual_final_price REAL NOT NULL DEFAULT 0,
        gst_allocation_enabled INTEGER NOT NULL DEFAULT 0,
        goods_allocation_pct REAL NOT NULL DEFAULT 70,
        goods_gst_rate REAL NOT NULL DEFAULT 5,
        services_allocation_pct REAL NOT NULL DEFAULT 30,
        services_gst_rate REAL NOT NULL DEFAULT 18,
        goods_taxable REAL NOT NULL DEFAULT 0,
        goods_gst_amount REAL NOT NULL DEFAULT 0,
        services_taxable REAL NOT NULL DEFAULT 0,
        services_gst_amount REAL NOT NULL DEFAULT 0,
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        discount_is_percent INTEGER NOT NULL DEFAULT 0,
        gst_enabled INTEGER NOT NULL DEFAULT 0,
        gst_rate REAL NOT NULL DEFAULT 0,
        supply_type TEXT NOT NULL DEFAULT 'intra',
        cgst REAL NOT NULL DEFAULT 0,
        sgst REAL NOT NULL DEFAULT 0,
        igst REAL NOT NULL DEFAULT 0,
        apply_round_off INTEGER NOT NULL DEFAULT 1,
        round_off REAL NOT NULL DEFAULT 0,
        grand_total REAL NOT NULL DEFAULT 0,
        subsidy_enabled INTEGER NOT NULL DEFAULT 0,
        subsidy_amount REAL NOT NULL DEFAULT 78000,
        advance_amount REAL NOT NULL DEFAULT 0,
        balance_amount REAL NOT NULL DEFAULT 0,
        terms_and_conditions TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE proposal_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        proposal_id INTEGER NOT NULL REFERENCES proposals(id) ON DELETE CASCADE,
        component_id INTEGER,
        description TEXT NOT NULL,
        brand_name TEXT NOT NULL DEFAULT '',
        model_name TEXT NOT NULL DEFAULT '',
        specification TEXT NOT NULL DEFAULT '',
        quantity REAL NOT NULL DEFAULT 1,
        unit TEXT NOT NULL DEFAULT 'Nos',
        purchase_rate REAL NOT NULL DEFAULT 0,
        rate REAL NOT NULL DEFAULT 0,
        amount REAL NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL UNIQUE,
        invoice_date TEXT NOT NULL,
        customer_id INTEGER REFERENCES customers(id) ON DELETE SET NULL,
        customer_name TEXT NOT NULL,
        customer_mobile TEXT NOT NULL,
        customer_address TEXT NOT NULL DEFAULT '',
        customer_gst_number TEXT NOT NULL DEFAULT '',
        consumer_number TEXT NOT NULL DEFAULT '',
        is_gst_invoice INTEGER NOT NULL DEFAULT 1,
        gst_percentage REAL NOT NULL DEFAULT 5,
        supply_type TEXT NOT NULL DEFAULT 'intra',
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        taxable_amount REAL NOT NULL DEFAULT 0,
        cgst REAL NOT NULL DEFAULT 0,
        sgst REAL NOT NULL DEFAULT 0,
        igst REAL NOT NULL DEFAULT 0,
        apply_round_off INTEGER NOT NULL DEFAULT 1,
        round_off REAL NOT NULL DEFAULT 0,
        grand_total REAL NOT NULL DEFAULT 0,
        received_amount REAL NOT NULL DEFAULT 0,
        balance_amount REAL NOT NULL DEFAULT 0,
        payment_status TEXT NOT NULL DEFAULT 'Unpaid',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
        component_id INTEGER,
        description TEXT NOT NULL,
        brand_name TEXT NOT NULL DEFAULT '',
        model_name TEXT NOT NULL DEFAULT '',
        specification TEXT NOT NULL DEFAULT '',
        hsn_code TEXT NOT NULL DEFAULT '',
        quantity REAL NOT NULL DEFAULT 1,
        unit TEXT NOT NULL DEFAULT 'Nos',
        rate REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        amount REAL NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
        amount REAL NOT NULL DEFAULT 0,
        payment_date TEXT NOT NULL,
        payment_mode TEXT NOT NULL DEFAULT 'Cash / UPI',
        reference_note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE drafts (
        draft_key TEXT PRIMARY KEY,
        payload TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await _createV2ComponentTables(db);

    await db.execute('CREATE INDEX idx_customers_name ON customers(name)');
    await db.execute('CREATE INDEX idx_customers_mobile ON customers(mobile)');
    await db.execute('CREATE INDEX idx_proposals_customer ON proposals(customer_id)');
    await db.execute('CREATE INDEX idx_invoices_customer ON invoices(customer_id)');
    await db.execute('CREATE INDEX idx_payments_invoice ON payments(invoice_id)');

    // Seed default Company Settings row
    await db.insert(
      'company_settings',
      CompanySettings.defaults().toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await _seedComponentMasterDefaults(db);
    await SchemaV10.apply(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'panel_model',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'inverter_model',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'estimated_generation',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'pricing_mode',
        definition: "TEXT NOT NULL DEFAULT 'itemized'",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'manual_final_price',
        definition: 'REAL NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'gst_allocation_enabled',
        definition: 'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'goods_allocation_pct',
        definition: 'REAL NOT NULL DEFAULT 70',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'goods_gst_rate',
        definition: 'REAL NOT NULL DEFAULT 5',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'services_allocation_pct',
        definition: 'REAL NOT NULL DEFAULT 30',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'services_gst_rate',
        definition: 'REAL NOT NULL DEFAULT 18',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'goods_taxable',
        definition: 'REAL NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'goods_gst_amount',
        definition: 'REAL NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'services_taxable',
        definition: 'REAL NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'services_gst_amount',
        definition: 'REAL NOT NULL DEFAULT 0',
      );

      await _addColumnIfMissing(
        db,
        table: 'proposal_items',
        column: 'component_id',
        definition: 'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposal_items',
        column: 'brand_name',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposal_items',
        column: 'model_name',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposal_items',
        column: 'specification',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'proposal_items',
        column: 'purchase_rate',
        definition: 'REAL NOT NULL DEFAULT 0',
      );

      await _createV2ComponentTables(db);
      await _seedComponentMasterDefaults(db);

      // Populate verified GST/Bank defaults only if company_settings is still untouched
      final existingSettings = await db.query(
        'company_settings',
        where: 'id = 1',
        limit: 1,
      );
      if (existingSettings.isNotEmpty) {
        final row = existingSettings.first;
        final curName = ((row['company_name'] as String?) ?? '').trim();
        final curGst = ((row['gst_number'] as String?) ?? '').trim();
        if (curName == 'Sunurja Solar' && curGst.isEmpty) {
          final defaults = CompanySettings.defaults();
          await db.update(
            'company_settings',
            {
              'company_name': defaults.companyName,
              'address': defaults.address,
              'gst_number': defaults.gstNumber,
              'pan_number': defaults.panNumber,
              'bank_name': defaults.bankName,
              'account_number': defaults.accountNumber,
              'ifsc_code': defaults.ifscCode,
              'authorized_person_name': defaults.authorizedPersonName,
            },
            where: 'id = 1',
          );
        }
      }
    }

    if (oldVersion < 3) {
      await _addColumnIfMissing(
        db,
        table: 'company_settings',
        column: 'tagline',
        definition:
            "TEXT NOT NULL DEFAULT 'Clean Solar Power • Smart Energy Solutions'",
      );
    }

    if (oldVersion < 4) {
      await _addColumnIfMissing(
        db,
        table: 'invoice_items',
        column: 'component_id',
        definition: 'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        table: 'invoice_items',
        column: 'brand_name',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'invoice_items',
        column: 'model_name',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'invoice_items',
        column: 'specification',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _seedBrandsOnly(db);
    }

    if (oldVersion < 5) {
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'subsidy_enabled',
        definition: 'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        table: 'proposals',
        column: 'subsidy_amount',
        definition: 'REAL NOT NULL DEFAULT 78000',
      );
    }

    if (oldVersion < 6) {
      const oldDefaultTerms =
          '1. Quotation validity is 15 days from the date of issue.\n'
          '2. 50% advance payment along with confirmed order; 40% upon material delivery; 10% after commissioning.\n'
          '3. Standard panel performance warranty as per manufacturer terms (25 years).\n'
          '4. Net metering / DISCOM statutory charges, if applicable, are extra at actuals unless specified.\n'
          '5. Delivery & installation timeline: 7 to 15 working days from site readiness and advance receipt.';
      final rows = await db.query(
        'company_settings',
        columns: ['terms_and_conditions'],
        where: 'id = 1',
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final cur = ((rows.first['terms_and_conditions'] as String?) ?? '').trim();
        if (cur == oldDefaultTerms.trim() || cur.isEmpty) {
          await db.update(
            'company_settings',
            {'terms_and_conditions': SolarPresets.defaultTermsAndConditions},
            where: 'id = 1',
          );
        }
      }
    }

    if (oldVersion < 7) {
      await db.insert(
        'units',
        {
          'name': 'As Required',
          'is_active': 1,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    if (oldVersion < 8) {
      await _seedBrandsOnly(db);
      await _seedDefaultComponentsIfEmpty(db);
    }

    if (oldVersion < 9) {
      await _addColumnIfMissing(
        db,
        table: 'invoice_items',
        column: 'hsn_code',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
    }

    if (oldVersion < 10) {
      await SchemaV10.apply(db);
    }
  }

  Future<void> _addColumnIfMissing(
    Database db, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.isEmpty) return;
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _createV2ComponentTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS component_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS brands (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS models (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        brand_id INTEGER REFERENCES brands(id) ON DELETE SET NULL,
        name TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS specifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS units (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS components (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL REFERENCES component_categories(id),
        component_name TEXT NOT NULL,
        brand_id INTEGER REFERENCES brands(id) ON DELETE SET NULL,
        model_id INTEGER REFERENCES models(id) ON DELETE SET NULL,
        specification_id INTEGER REFERENCES specifications(id) ON DELETE SET NULL,
        unit_id INTEGER REFERENCES units(id) ON DELETE SET NULL,
        wattage_capacity TEXT NOT NULL DEFAULT '',
        purchase_rate REAL NOT NULL DEFAULT 0,
        selling_rate REAL NOT NULL DEFAULT 0,
        gst_rate REAL NOT NULL DEFAULT 5,
        description TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS component_prices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        component_id INTEGER NOT NULL REFERENCES components(id) ON DELETE CASCADE,
        purchase_rate REAL NOT NULL DEFAULT 0,
        selling_rate REAL NOT NULL DEFAULT 0,
        gst_rate REAL NOT NULL DEFAULT 0,
        effective_from TEXT NOT NULL,
        is_current INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_components_category ON components(category_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_component_prices_comp ON component_prices(component_id)',
    );
  }

  Future<void> _seedComponentMasterDefaults(Database db) async {
    final now = DateTime.now().toIso8601String();

    const categories = [
      'Solar Panels',
      'Inverters',
      'Structure',
      'ACDB / DCDB',
      'Cables',
      'Earthing',
      'Electrical Accessories',
      'Installation',
      'Other Components',
      'Mounting Structure',
      'Electrical Components',
      'Cables & Connectors',
      'Safety Components',
      'Services',
    ];
    for (var i = 0; i < categories.length; i++) {
      await db.insert(
        'component_categories',
        {
          'name': categories[i],
          'sort_order': i,
          'is_active': 1,
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await _seedBrandsOnly(db);

    const units = [
      'Nos',
      'Set',
      'kW',
      'Watt',
      'Meter',
      'Lot',
      'Box',
      'Unit',
      'As Required',
    ];
    for (final u in units) {
      await db.insert(
        'units',
        {'name': u, 'is_active': 1, 'created_at': now},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    const specs = [
      '540 Wp Mono PERC',
      '550 Wp Bifacial',
      '600 Wp TOPCon',
      'GI Hot-Dip Standard',
      'GI Hot-Dip Elevated',
      'Aluminium Rail Structure',
      '4 sq.mm DC Solar Cable',
      'IP65 ACDB / DCDB Protection',
    ];
    for (final s in specs) {
      await db.insert(
        'specifications',
        {'name': s, 'is_active': 1, 'created_at': now},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await _seedDefaultComponentsIfEmpty(db);
  }

  Future<int?> _findMasterIdByName(
    Database db,
    String table,
    String name,
  ) async {
    final rows = await db.query(
      table,
      columns: ['id'],
      where: 'LOWER(TRIM(name)) = LOWER(?)',
      whereArgs: [name.trim()],
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first['id'] as int?;
    return null;
  }

  Future<int> _ensureMasterOptionId(
    Database db,
    String table,
    String name,
    String now,
  ) async {
    final existingId = await _findMasterIdByName(db, table, name);
    if (existingId != null) return existingId;
    return db.insert(table, {
      'name': name.trim(),
      'is_active': 1,
      'created_at': now,
    });
  }

  /// Seeds a practical starter catalog of solar components & materials ONLY when
  /// the `components` table has zero rows, preserving any existing user records.
  Future<void> _seedDefaultComponentsIfEmpty(Database db) async {
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM components'),
        ) ??
        0;
    if (count > 0) return;

    final now = DateTime.now().toIso8601String();
    final presets = <Map<String, Object?>>[
      {
        'category': 'Solar Panels',
        'name': 'Solar PV Modules',
        'brand': 'Waaree',
        'spec': '550 Wp Bifacial',
        'unit': 'Nos',
        'wattage': '550 Wp',
        'gst': 5.0,
        'desc': 'DCR / Non-DCR Mono PERC / TOPCon Solar PV Module',
      },
      {
        'category': 'Solar Panels',
        'name': 'Solar PV Modules',
        'brand': 'Adani',
        'spec': '550 Wp Bifacial',
        'unit': 'Nos',
        'wattage': '550 Wp',
        'gst': 5.0,
        'desc': 'High-efficiency Solar PV Module',
      },
      {
        'category': 'Solar Panels',
        'name': 'Solar PV Modules',
        'brand': 'Tata',
        'spec': '540 Wp Mono PERC',
        'unit': 'Nos',
        'wattage': '540 Wp',
        'gst': 5.0,
        'desc': 'Mono PERC Solar PV Module',
      },
      {
        'category': 'Solar Panels',
        'name': 'Solar PV Modules',
        'brand': 'Goldi',
        'spec': '600 Wp TOPCon',
        'unit': 'Nos',
        'wattage': '600 Wp',
        'gst': 5.0,
        'desc': 'High-output TOPCon Solar PV Module',
      },
      {
        'category': 'Inverters',
        'name': 'Grid-Tied Solar Inverter',
        'brand': 'Growatt',
        'spec': 'MPPT IP65 Grid-Tied Inverter',
        'unit': 'Nos',
        'wattage': '3 kW / 5 kW',
        'gst': 5.0,
        'desc': 'On-Grid WiFi Monitoring Solar Inverter',
      },
      {
        'category': 'Inverters',
        'name': 'Grid-Tied Solar Inverter',
        'brand': 'Sungrow',
        'spec': 'MPPT IP65 Grid-Tied Inverter',
        'unit': 'Nos',
        'wattage': '3 kW / 5 kW',
        'gst': 5.0,
        'desc': 'On-Grid Smart String Solar Inverter',
      },
      {
        'category': 'Inverters',
        'name': 'Grid-Tied Solar Inverter',
        'brand': 'Solis',
        'spec': 'MPPT IP65 Grid-Tied Inverter',
        'unit': 'Nos',
        'wattage': '3 kW / 5 kW',
        'gst': 5.0,
        'desc': 'High-efficiency On-Grid String Inverter',
      },
      {
        'category': 'Inverters',
        'name': 'Hybrid Solar Inverter',
        'brand': 'Deye',
        'spec': 'IP65 Hybrid Lithium Compatible',
        'unit': 'Nos',
        'wattage': '5 kW',
        'gst': 5.0,
        'desc': 'Hybrid Inverter with Battery & Grid Export Support',
      },
      {
        'category': 'Mounting Structure',
        'name': 'Mounting Structure',
        'brand': 'Sunurja Standard',
        'spec': 'GI Elevated • Hot-Dip Galvanized 80x40x2.0 mm GI Pipe',
        'unit': 'Set',
        'wattage': 'Standard / Elevated',
        'gst': 18.0,
        'desc': 'Hot-Dip Galvanized Wind-Tested Mounting Structure',
      },
      {
        'category': 'Mounting Structure',
        'name': 'Aluminium Rail Mounting Structure',
        'brand': 'Sunurja Standard',
        'spec': 'Aluminium Rail Structure',
        'unit': 'Set',
        'wattage': 'Tin-Shed / RCC',
        'gst': 18.0,
        'desc': 'Anodized Aluminium Rail & Mid/End Clamp Set',
      },
      {
        'category': 'Cables & Connectors',
        'name': 'DC Cable',
        'brand': 'Polycab',
        'spec': '4 sq.mm • Solar UV Protected TUV Certified Cable',
        'unit': 'As Required',
        'wattage': '4 sq.mm',
        'gst': 18.0,
        'desc': 'TUV Certified UV Protected Solar DC Cable',
      },
      {
        'category': 'Cables & Connectors',
        'name': 'AC Cable',
        'brand': 'Polycab',
        'spec': '2 Core 4 sq.mm • Armoured Copper AC Cable',
        'unit': 'As Required',
        'wattage': '4 sq.mm',
        'gst': 18.0,
        'desc': 'Heavy-duty Copper AC Power Cable',
      },
      {
        'category': 'Cables & Connectors',
        'name': 'MC4 Connectors & Conduit Accessories',
        'brand': null,
        'spec': 'IP68 MC4 Connectors & UV Conduit',
        'unit': 'Set',
        'wattage': '1000V / 1500V DC',
        'gst': 18.0,
        'desc': 'Weatherproof MC4 Connectors, Cable Ties & PVC Conduit',
      },
      {
        'category': 'Electrical Components',
        'name': 'ACDB & DCDB',
        'brand': 'L&T',
        'spec': 'IP65 Protection Box • Type-2 SPD, MCB & DC Fuse Isolator',
        'unit': 'Set',
        'wattage': '1-Phase / 3-Phase',
        'gst': 18.0,
        'desc': 'IP65 Enclosure with Type-2 SPD, MCB & DC Fuse Isolator',
      },
      {
        'category': 'Electrical Components',
        'name': 'ACDB & DCDB Protection Box',
        'brand': 'Havells',
        'spec': 'IP65 ACDB / DCDB Protection',
        'unit': 'Set',
        'wattage': '1-Phase / 3-Phase',
        'gst': 18.0,
        'desc': 'Complete AC/DC Surge & Overcurrent Protection Box',
      },
      {
        'category': 'Safety Components',
        'name': 'Earthing Electrodes & LA',
        'brand': 'TruePower',
        'spec': 'Chemical Earthing • 3x Copper Bonded Rod + Lightning Arrester',
        'unit': 'Set',
        'wattage': '3x Earthing + LA',
        'gst': 18.0,
        'desc': 'Chemical Earthing Rods, Backfill Compound & LA Kit',
      },
      {
        'category': 'Services',
        'name': 'Installation & Commissioning',
        'brand': null,
        'spec': 'Complete Turnkey Installation & Net Metering Assistance',
        'unit': 'Lot',
        'wattage': 'Turnkey',
        'gst': 18.0,
        'desc': 'Mechanical & Electrical Installation, Testing & Net Metering',
      },
    ];

    for (final item in presets) {
      final catName = item['category']! as String;
      var catId = await _findMasterIdByName(db, 'component_categories', catName);
      catId ??= await db.insert('component_categories', {
        'name': catName,
        'sort_order': 99,
        'is_active': 1,
        'created_at': now,
      });

      final brandName = item['brand'] as String?;
      final brandId = brandName == null
          ? null
          : await _ensureMasterOptionId(db, 'brands', brandName, now);
      final specId = await _ensureMasterOptionId(
        db,
        'specifications',
        item['spec']! as String,
        now,
      );
      final unitId = await _ensureMasterOptionId(
        db,
        'units',
        item['unit']! as String,
        now,
      );

      final compId = await db.insert('components', {
        'category_id': catId,
        'component_name': item['name']! as String,
        'brand_id': brandId,
        'model_id': null,
        'specification_id': specId,
        'unit_id': unitId,
        'wattage_capacity': item['wattage']! as String,
        'purchase_rate': 0.0,
        'selling_rate': 0.0,
        'gst_rate': item['gst']! as double,
        'description': item['desc']! as String,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });

      await db.insert('component_prices', {
        'component_id': compId,
        'purchase_rate': 0.0,
        'selling_rate': 0.0,
        'gst_rate': item['gst']! as double,
        'effective_from': now,
        'is_current': 1,
      });
    }
  }

  Future<void> _seedBrandsOnly(Database db) async {
    final now = DateTime.now().toIso8601String();
    const brands = [
      'Waaree',
      'Adani',
      'Goldi',
      'Tata',
      'Premier',
      'Sungrow',
      'Growatt',
      'Solis',
      'Polycab',
      'L&T',
      'TruePower',
      'Sunurja Standard',
      'KEI',
      'Schneider',
      'Havells',
      'Luminous',
      'Deye',
    ];
    for (final b in brands) {
      await db.insert(
        'brands',
        {'name': b, 'is_active': 1, 'created_at': now},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Dashboard Statistics
  // ---------------------------------------------------------------------------

  Future<DashboardStats> getDashboardStats() async {
    final db = await database;
    final propCount = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM proposals WHERE (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;
    final invCount = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM invoices WHERE (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;
    final custCount = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM customers WHERE (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;
    final totalSites = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM customer_sites WHERE (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;
    final runningSites = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM customer_sites WHERE site_status = 'Running' AND (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;
    final completedSites = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM customer_sites WHERE site_status = 'Completed' AND (deleted_at = '' OR deleted_at IS NULL)",
          ),
        ) ??
        0;

    final pendingRows = await db.rawQuery(
      "SELECT COALESCE(SUM(balance_amount), 0) AS total_pending, "
      "COUNT(*) AS pending_count "
      "FROM invoices WHERE balance_amount > 0.01 AND (deleted_at = '' OR deleted_at IS NULL)",
    );
    final pendingAmount =
        ((pendingRows.first['total_pending'] as num?) ?? 0).toDouble();
    final pendingCount = (pendingRows.first['pending_count'] as int?) ?? 0;

    final pls = await getSiteProfitLossSummaries();
    final suppliers = await getSuppliersWithBalances();

    final sitePaymentsReceived = pls.fold<double>(
      0,
      (s, e) => s + e.customerReceived,
    );
    // Include standalone invoice receipts not linked to any site to preserve pre-site history
    final standaloneInvRows = await db.rawQuery('''
      SELECT COALESCE(SUM(received_amount), 0) AS rec,
             COALESCE(SUM(balance_amount), 0) AS bal
      FROM invoices
      WHERE site_id IS NULL
        AND (deleted_at = '' OR deleted_at IS NULL)
    ''');
    final standaloneRec =
        ((standaloneInvRows.first['rec'] as num?) ?? 0).toDouble();
    final standaloneBal =
        ((standaloneInvRows.first['bal'] as num?) ?? 0).toDouble();

    final totalPaymentsReceived = sitePaymentsReceived + standaloneRec;
    final totalCustomerOutstanding =
        pls.fold<double>(0, (s, e) => s + e.customerOutstanding) +
            standaloneBal;

    final expRow = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total_exp
      FROM site_expenses
      WHERE (deleted_at = '' OR deleted_at IS NULL)
    ''');
    final totalSiteExpenses =
        ((expRow.first['total_exp'] as num?) ?? 0).toDouble();

    final supplierOutstanding = suppliers.fold<double>(
      0,
      (s, sup) => s + sup.outstandingBalance,
    );

    final estimatedProfit = pls.fold<double>(
      0,
      (s, e) => s + e.estimatedProfit,
    );
    final actualProfit = pls.fold<double>(
      0,
      (s, e) => s + e.actualProfit,
    );

    return DashboardStats(
      totalProposals: propCount,
      totalInvoices: invCount,
      totalCustomers: custCount,
      pendingPaymentsAmount: pendingAmount,
      pendingInvoicesCount: pendingCount,
      totalSites: totalSites,
      runningSites: runningSites,
      completedSites: completedSites,
      customerPaymentsReceived: totalPaymentsReceived,
      customerOutstanding: totalCustomerOutstanding,
      totalSiteExpenses: totalSiteExpenses,
      supplierOutstanding: supplierOutstanding,
      estimatedProfit: estimatedProfit,
      actualProfit: actualProfit,
    );
  }

  // ---------------------------------------------------------------------------
  // Company Settings
  // ---------------------------------------------------------------------------

  Future<CompanySettings> getCompanySettings() async {
    final db = await database;
    final rows = await db.query(
      'company_settings',
      where: 'id = 1',
      limit: 1,
    );
    if (rows.isEmpty) {
      final defaults = CompanySettings.defaults();
      await db.insert('company_settings', defaults.toMap());
      return defaults;
    }
    return CompanySettings.fromMap(rows.first);
  }

  Future<void> saveCompanySettings(CompanySettings settings) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final updated = settings.copyWith(id: 1, updatedAt: now);
    await db.transaction((txn) async {
      await txn.insert(
        'company_settings',
        updated.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _markRowPendingAndQueue(txn, 'company_settings', 1, now);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Dynamic Component Master (Categories, Brands, Models, Specs, Units, Items)
  // ---------------------------------------------------------------------------

  Future<List<MasterOption>> getCategories({bool includeInactive = false}) async {
    final db = await database;
    final rows = await db.query(
      'component_categories',
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'sort_order ASC, name COLLATE NOCASE ASC',
    );
    return rows.map((r) => MasterOption.fromMap(r)).toList();
  }

  Future<MasterOption> upsertCategory(String rawName, {int? editId}) async {
    final name = rawName.trim();
    if (name.isEmpty) throw ArgumentError('Category name cannot be empty.');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      'component_categories',
      where: 'LOWER(TRIM(name)) = LOWER(?)',
      whereArgs: [name],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as int;
      if (editId == null || existingId != editId) {
        await db.update(
          'component_categories',
          {'is_active': 1, 'name': name},
          where: 'id = ?',
          whereArgs: [existingId],
        );
        await _markRowPendingAndQueue(db, 'component_categories', existingId, now);
        onLocalMutation?.call();
        final row = await db.query(
          'component_categories',
          where: 'id = ?',
          whereArgs: [existingId],
          limit: 1,
        );
        return MasterOption.fromMap(row.first);
      }
    }
    if (editId != null) {
      await db.update(
        'component_categories',
        {'name': name},
        where: 'id = ?',
        whereArgs: [editId],
      );
      await _markRowPendingAndQueue(db, 'component_categories', editId, now);
      onLocalMutation?.call();
      final row = await db.query(
        'component_categories',
        where: 'id = ?',
        whereArgs: [editId],
        limit: 1,
      );
      return MasterOption.fromMap(row.first);
    }
    final maxOrder = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COALESCE(MAX(sort_order), 0) FROM component_categories'),
        ) ??
        0;
    final id = await db.insert('component_categories', {
      'name': name,
      'sort_order': maxOrder + 1,
      'is_active': 1,
      'created_at': now,
    });
    await _markRowPendingAndQueue(db, 'component_categories', id, now);
    onLocalMutation?.call();
    return MasterOption(id: id, name: name, sortOrder: maxOrder + 1);
  }

  Future<void> setCategoryActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'component_categories',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'component_categories', id, now);
    onLocalMutation?.call();
  }

  Future<List<MasterOption>> getBrands({bool includeInactive = false}) async {
    final db = await database;
    final rows = await db.query(
      'brands',
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map((r) => MasterOption.fromMap(r)).toList();
  }

  Future<MasterOption> upsertBrand(String rawName, {int? editId}) async {
    return _upsertSimpleOption(
      table: 'brands',
      rawName: rawName,
      editId: editId,
      label: 'Brand',
    );
  }

  Future<void> setBrandActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'brands',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'brands', id, now);
    onLocalMutation?.call();
  }

  Future<List<MasterOption>> getModels({
    int? brandId,
    bool includeInactive = false,
  }) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <Object?>[];
    if (!includeInactive) {
      whereParts.add('is_active = 1');
    }
    if (brandId != null) {
      whereParts.add('(brand_id = ? OR brand_id IS NULL)');
      args.add(brandId);
    }
    final rows = await db.query(
      'models',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map((r) => MasterOption.fromMap(r, parentColumn: 'brand_id'))
        .toList();
  }

  Future<MasterOption> upsertModel(
    String rawName, {
    int? brandId,
    int? editId,
  }) async {
    final name = rawName.trim();
    if (name.isEmpty) throw ArgumentError('Model name cannot be empty.');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      'models',
      where: brandId == null
          ? 'LOWER(TRIM(name)) = LOWER(?) AND brand_id IS NULL'
          : 'LOWER(TRIM(name)) = LOWER(?) AND (brand_id = ? OR brand_id IS NULL)',
      whereArgs: brandId == null ? [name] : [name, brandId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as int;
      if (editId == null || existingId != editId) {
        await db.update(
          'models',
          {'is_active': 1, 'name': name, 'brand_id': ?brandId},
          where: 'id = ?',
          whereArgs: [existingId],
        );
        await _markRowPendingAndQueue(db, 'models', existingId, now);
        onLocalMutation?.call();
        final row = await db.query('models', where: 'id = ?', whereArgs: [existingId]);
        return MasterOption.fromMap(row.first, parentColumn: 'brand_id');
      }
    }
    if (editId != null) {
      await db.update(
        'models',
        {'name': name, 'brand_id': brandId},
        where: 'id = ?',
        whereArgs: [editId],
      );
      await _markRowPendingAndQueue(db, 'models', editId, now);
      onLocalMutation?.call();
      final row = await db.query('models', where: 'id = ?', whereArgs: [editId]);
      return MasterOption.fromMap(row.first, parentColumn: 'brand_id');
    }
    final id = await db.insert('models', {
      'brand_id': brandId,
      'name': name,
      'is_active': 1,
      'created_at': now,
    });
    await _markRowPendingAndQueue(db, 'models', id, now);
    onLocalMutation?.call();
    return MasterOption(id: id, name: name, parentId: brandId);
  }

  Future<void> setModelActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'models',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'models', id, now);
    onLocalMutation?.call();
  }

  Future<List<MasterOption>> getSpecifications({
    bool includeInactive = false,
  }) async {
    final db = await database;
    final rows = await db.query(
      'specifications',
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map((r) => MasterOption.fromMap(r)).toList();
  }

  Future<MasterOption> upsertSpecification(
    String rawName, {
    int? editId,
  }) async {
    return _upsertSimpleOption(
      table: 'specifications',
      rawName: rawName,
      editId: editId,
      label: 'Specification',
    );
  }

  Future<void> setSpecificationActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'specifications',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'specifications', id, now);
    onLocalMutation?.call();
  }

  Future<List<MasterOption>> getUnits({bool includeInactive = false}) async {
    final db = await database;
    final rows = await db.query(
      'units',
      where: includeInactive ? null : 'is_active = 1',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map((r) => MasterOption.fromMap(r)).toList();
  }

  Future<MasterOption> upsertUnit(String rawName, {int? editId}) async {
    return _upsertSimpleOption(
      table: 'units',
      rawName: rawName,
      editId: editId,
      label: 'Unit',
    );
  }

  Future<void> setUnitActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'units',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'units', id, now);
    onLocalMutation?.call();
  }

  Future<MasterOption> _upsertSimpleOption({
    required String table,
    required String rawName,
    required String label,
    int? editId,
  }) async {
    final name = rawName.trim();
    if (name.isEmpty) throw ArgumentError('$label name cannot be empty.');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      table,
      where: 'LOWER(TRIM(name)) = LOWER(?)',
      whereArgs: [name],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as int;
      if (editId == null || existingId != editId) {
        await db.update(
          table,
          {'is_active': 1, 'name': name},
          where: 'id = ?',
          whereArgs: [existingId],
        );
        await _markRowPendingAndQueue(db, table, existingId, now);
        onLocalMutation?.call();
        final row = await db.query(table, where: 'id = ?', whereArgs: [existingId]);
        return MasterOption.fromMap(row.first);
      }
    }
    if (editId != null) {
      await db.update(
        table,
        {'name': name},
        where: 'id = ?',
        whereArgs: [editId],
      );
      await _markRowPendingAndQueue(db, table, editId, now);
      onLocalMutation?.call();
      final row = await db.query(table, where: 'id = ?', whereArgs: [editId]);
      return MasterOption.fromMap(row.first);
    }
    final id = await db.insert(table, {
      'name': name,
      'is_active': 1,
      'created_at': now,
    });
    await _markRowPendingAndQueue(db, table, id, now);
    onLocalMutation?.call();
    return MasterOption(id: id, name: name);
  }

  Future<List<SolarComponent>> getComponents({
    int? categoryId,
    String query = '',
    bool includeInactive = false,
  }) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <Object?>[];

    if (!includeInactive) {
      whereParts.add('c.is_active = 1');
    }
    if (categoryId != null) {
      whereParts.add('c.category_id = ?');
      args.add(categoryId);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        '(c.component_name LIKE ? OR COALESCE(b.name, "") LIKE ? OR '
        'COALESCE(m.name, "") LIKE ? OR COALESCE(s.name, "") LIKE ? OR '
        'COALESCE(cat.name, "") LIKE ?)',
      );
      args.addAll(['%$q%', '%$q%', '%$q%', '%$q%', '%$q%']);
    }

    final whereSql =
        whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        c.*,
        COALESCE(cat.name, '') AS category_name,
        COALESCE(b.name, '') AS brand_name,
        COALESCE(m.name, '') AS model_name,
        COALESCE(s.name, '') AS specification_name,
        COALESCE(u.name, 'Nos') AS unit_name
      FROM components c
      LEFT JOIN component_categories cat ON c.category_id = cat.id
      LEFT JOIN brands b ON c.brand_id = b.id
      LEFT JOIN models m ON c.model_id = m.id
      LEFT JOIN specifications s ON c.specification_id = s.id
      LEFT JOIN units u ON c.unit_id = u.id
      $whereSql
      ORDER BY cat.sort_order ASC, c.component_name COLLATE NOCASE ASC
    ''', args);

    return rows.map(SolarComponent.fromMap).toList();
  }

  Future<int> saveComponent(SolarComponent component) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final name = component.componentName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Component name cannot be empty.');
    }

    // Duplicate check: same category + component_name + brand + model + spec
    final dupRows = await db.query(
      'components',
      where: 'category_id = ? AND LOWER(TRIM(component_name)) = LOWER(?) '
          'AND COALESCE(brand_id, 0) = ? AND COALESCE(model_id, 0) = ? '
          'AND COALESCE(specification_id, 0) = ? AND id != ?',
      whereArgs: [
        component.categoryId,
        name,
        component.brandId ?? 0,
        component.modelId ?? 0,
        component.specificationId ?? 0,
        component.id ?? -1,
      ],
      limit: 1,
    );
    if (dupRows.isNotEmpty) {
      throw StateError(
        'A component with the same name, brand, model & specification already exists.',
      );
    }

    return db.transaction((txn) async {
      int compId;
      bool rateChanged = true;

      if (component.id == null) {
        final data = component
            .copyWith(
              componentName: name,
              createdAt: now,
              updatedAt: now,
            )
            .toMap();
        data.remove('id');
        compId = await txn.insert('components', data);
      } else {
        compId = component.id!;
        final prevRows = await txn.query(
          'components',
          where: 'id = ?',
          whereArgs: [compId],
          limit: 1,
        );
        if (prevRows.isNotEmpty) {
          final prev = prevRows.first;
          rateChanged =
              ((prev['purchase_rate'] as num?) ?? 0).toDouble() !=
                      component.purchaseRate ||
                  ((prev['selling_rate'] as num?) ?? 0).toDouble() !=
                      component.sellingRate ||
                  ((prev['gst_rate'] as num?) ?? 0).toDouble() !=
                      component.gstRate;
        }
        final data = component
            .copyWith(componentName: name, updatedAt: now)
            .toMap();
        await txn.update(
          'components',
          data,
          where: 'id = ?',
          whereArgs: [compId],
        );
      }

      await _markRowPendingAndQueue(txn, 'components', compId, now);

      if (rateChanged) {
        await txn.update(
          'component_prices',
          {'is_current': 0},
          where: 'component_id = ?',
          whereArgs: [compId],
        );
        final priceId = await txn.insert('component_prices', {
          'component_id': compId,
          'purchase_rate': component.purchaseRate,
          'selling_rate': component.sellingRate,
          'gst_rate': component.gstRate,
          'effective_from': now,
          'is_current': 1,
        });
        await _markRowPendingAndQueue(txn, 'component_prices', priceId, now);
      }

      onLocalMutation?.call();
      return compId;
    });
  }

  Future<void> setComponentActive(int id, bool active) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'components',
      {
        'is_active': active ? 1 : 0,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _markRowPendingAndQueue(db, 'components', id, now);
    onLocalMutation?.call();
  }

  Future<void> deleteComponent(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'components', id);
      await txn.delete('components', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  Future<List<ComponentPriceHistory>> getComponentPriceHistory(
    int componentId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'component_prices',
      where: 'component_id = ?',
      whereArgs: [componentId],
      orderBy: 'id DESC',
    );
    return rows.map(ComponentPriceHistory.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Customers
  // ---------------------------------------------------------------------------

  Future<int> insertCustomer(Customer customer) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final data = customer
        .copyWith(
          createdAt: customer.createdAt.isEmpty ? now : customer.createdAt,
          updatedAt: now,
        )
        .toMap();
    data.remove('id');
    final id = await db.insert('customers', data);
    await _markRowPendingAndQueue(db, 'customers', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<void> updateCustomer(Customer customer) async {
    if (customer.id == null) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final updated = customer.copyWith(updatedAt: now);
    await db.update(
      'customers',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
    await _markRowPendingAndQueue(db, 'customers', customer.id!, now);
    onLocalMutation?.call();
  }

  Future<void> deleteCustomer(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'customers', id);
      await txn.delete('customers', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  Future<Customer?> getCustomerById(int id) async {
    final db = await database;
    final rows = await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  Future<List<Customer>> getCustomers({String query = ''}) async {
    final db = await database;
    final q = query.trim();
    if (q.isEmpty) {
      final rows =
          await db.query('customers', orderBy: 'name COLLATE NOCASE ASC');
      return rows.map(Customer.fromMap).toList();
    }
    final rows = await db.query(
      'customers',
      where:
          'name LIKE ? OR mobile LIKE ? OR alternate_mobile LIKE ? OR village LIKE ? OR village_city LIKE ? OR taluka LIKE ? OR district LIKE ? OR consumer_number LIKE ?',
      whereArgs: List.filled(8, '%$q%'),
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Customer.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Proposals & Proposal Cloning
  // ---------------------------------------------------------------------------

  Future<String> generateNextProposalNumber({DateTime? now}) async {
    final year = (now ?? DateTime.now()).year;
    final prefix = 'SS-PROP-$year-';
    final db = await database;
    final rows = await db.query(
      'proposals',
      columns: ['proposal_number'],
      where: 'proposal_number LIKE ?',
      whereArgs: ['$prefix%'],
    );
    var maxSeq = 0;
    for (final row in rows) {
      final numStr = (row['proposal_number'] as String?) ?? '';
      if (numStr.startsWith(prefix)) {
        final tail = numStr.substring(prefix.length);
        final parsed = int.tryParse(tail);
        if (parsed != null && parsed > maxSeq) {
          maxSeq = parsed;
        }
      }
    }
    final next = (maxSeq + 1).toString().padLeft(4, '0');
    return '$prefix$next';
  }

  /// Creates an independent unsaved clone draft from [original] with a brand
  /// new proposal number, today's date, and new validity date (+15 days).
  Future<Proposal> prepareClonedProposal(
    Proposal original, {
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final nextNumber = await generateNextProposalNumber(now: current);
    final newProposalDate = AppFormatters.dateIso(current);
    final newValidityDate =
        AppFormatters.dateIso(current.add(const Duration(days: 15)));

    return Proposal(
      id: null,
      proposalNumber: nextNumber,
      proposalDate: newProposalDate,
      validityDate: newValidityDate,
      customerId: original.customerId,
      customerName: original.customerName,
      customerMobile: original.customerMobile,
      customerAddress: original.customerAddress,
      consumerNumber: original.consumerNumber,
      systemCapacityKw: original.systemCapacityKw,
      panelBrand: original.panelBrand,
      panelModel: original.panelModel,
      panelWattage: original.panelWattage,
      panelQuantity: original.panelQuantity,
      inverterBrand: original.inverterBrand,
      inverterModel: original.inverterModel,
      inverterCapacity: original.inverterCapacity,
      structureType: original.structureType,
      systemType: original.systemType,
      estimatedGeneration: original.estimatedGeneration,
      pricingMode: original.pricingMode,
      manualFinalPrice: original.manualFinalPrice,
      gstAllocationEnabled: original.gstAllocationEnabled,
      goodsAllocationPct: original.goodsAllocationPct,
      goodsGstRate: original.goodsGstRate,
      servicesAllocationPct: original.servicesAllocationPct,
      servicesGstRate: original.servicesGstRate,
      goodsTaxable: original.goodsTaxable,
      goodsGstAmount: original.goodsGstAmount,
      servicesTaxable: original.servicesTaxable,
      servicesGstAmount: original.servicesGstAmount,
      subtotal: original.subtotal,
      discount: original.discount,
      discountIsPercent: original.discountIsPercent,
      gstEnabled: original.gstEnabled,
      gstRate: original.gstRate,
      supplyType: original.supplyType,
      cgst: original.cgst,
      sgst: original.sgst,
      igst: original.igst,
      applyRoundOff: original.applyRoundOff,
      roundOff: original.roundOff,
      grandTotal: original.grandTotal,
      subsidyEnabled: original.subsidyEnabled,
      subsidyAmount: original.subsidyAmount,
      advanceAmount: original.advanceAmount,
      balanceAmount: original.balanceAmount,
      termsAndConditions: original.termsAndConditions,
      siteId: original.siteId,
      copiedFromProposalId: original.id,
      items: original.items
          .map(
            (item) => ProposalItem(
              id: null,
              proposalId: null,
              componentId: item.componentId,
              description: item.description,
              brandName: item.brandName,
              modelName: item.modelName,
              specification: item.specification,
              quantity: item.quantity,
              unit: item.unit,
              purchaseRate: item.purchaseRate,
              rate: item.rate,
              amount: item.amount,
              sortOrder: item.sortOrder,
              itemCategory: item.itemCategory,
            ),
          )
          .toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Customer Sites (Site Survey & Calculation)
  // ---------------------------------------------------------------------------

  Future<int> saveCustomerSite(CustomerSite site) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final map = site
        .copyWith(
          createdAt: site.createdAt.isEmpty ? now : site.createdAt,
          updatedAt: now,
        )
        .toMap();
    int id;
    if (site.id == null) {
      map.remove('id');
      id = await db.insert('customer_sites', map);
    } else {
      id = site.id!;
      await db.update(
        'customer_sites',
        map,
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await _markRowPendingAndQueue(db, 'customer_sites', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<List<CustomerSite>> getCustomerSites({
    int? customerId,
    String query = '',
  }) async {
    final db = await database;
    final whereParts = <String>["(cs.deleted_at = '' OR cs.deleted_at IS NULL)"];
    final args = <Object?>[];
    if (customerId != null) {
      whereParts.add('cs.customer_id = ?');
      args.add(customerId);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        '(cs.site_name LIKE ? OR cs.site_address LIKE ? OR c.name LIKE ? OR cs.panel_brand LIKE ? OR cs.inverter_brand LIKE ?)',
      );
      args.addAll(List.filled(5, '%$q%'));
    }
    final rows = await db.rawQuery('''
      SELECT cs.*, COALESCE(c.name, '') AS customer_name
      FROM customer_sites cs
      LEFT JOIN customers c ON c.id = cs.customer_id
      WHERE ${whereParts.join(' AND ')}
      ORDER BY cs.updated_at DESC, cs.id DESC
    ''', args);
    return rows.map(CustomerSite.fromMap).toList();
  }

  Future<CustomerSite?> getCustomerSiteById(int id) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT cs.*, COALESCE(c.name, '') AS customer_name
      FROM customer_sites cs
      LEFT JOIN customers c ON c.id = cs.customer_id
      WHERE cs.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return CustomerSite.fromMap(rows.first);
  }

  Future<void> deleteCustomerSite(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'customer_sites', id);
      await txn.delete('customer_sites', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Site-wise Payments (Section 12)
  // ---------------------------------------------------------------------------

  Future<int> saveSitePayment(SitePayment payment) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final map = payment
        .copyWith(
          createdAt: payment.createdAt.isEmpty ? now : payment.createdAt,
          updatedAt: now,
        )
        .toMap();
    int id;
    if (payment.id == null) {
      map.remove('id');
      id = await db.insert('site_payments', map);
    } else {
      id = payment.id!;
      await db.update(
        'site_payments',
        map,
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await _markRowPendingAndQueue(db, 'site_payments', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<List<SitePayment>> getSitePayments({
    int? siteId,
    int? customerId,
    String? fromDate,
    String? toDate,
    String query = '',
  }) async {
    final db = await database;
    final whereParts = <String>[
      "(sp.deleted_at = '' OR sp.deleted_at IS NULL)",
    ];
    final args = <Object?>[];
    if (siteId != null) {
      whereParts.add('sp.site_id = ?');
      args.add(siteId);
    }
    if (customerId != null) {
      whereParts.add('sp.customer_id = ?');
      args.add(customerId);
    }
    if (fromDate != null && fromDate.trim().isNotEmpty) {
      whereParts.add('sp.payment_date >= ?');
      args.add(fromDate.trim());
    }
    if (toDate != null && toDate.trim().isNotEmpty) {
      whereParts.add('sp.payment_date <= ?');
      args.add(toDate.trim());
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        "(c.name LIKE ? OR cs.site_name LIKE ? OR sp.category LIKE ? OR sp.transaction_ref LIKE ? OR sp.received_by LIKE ?)",
      );
      args.addAll(List.filled(5, '%$q%'));
    }
    final rows = await db.rawQuery('''
      SELECT sp.*,
             COALESCE(c.name, '') AS customer_name,
             COALESCE(cs.site_name, '') AS site_name
      FROM site_payments sp
      LEFT JOIN customers c ON c.id = sp.customer_id
      LEFT JOIN customer_sites cs ON cs.id = sp.site_id
      WHERE ${whereParts.join(' AND ')}
      ORDER BY sp.payment_date DESC, sp.id DESC
    ''', args);
    return rows.map(SitePayment.fromMap).toList();
  }

  Future<void> deleteSitePayment(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'site_payments', id);
      await txn.delete('site_payments', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Site-wise Expenses (Section 13)
  // ---------------------------------------------------------------------------

  Future<bool> hasDuplicateSiteExpense({
    int? excludeId,
    int? siteId,
    required String expenseDate,
    required String category,
    required double amount,
  }) async {
    final db = await database;
    final whereParts = <String>[
      "(deleted_at = '' OR deleted_at IS NULL)",
      'expense_date = ?',
      'category = ?',
      'ABS(amount - ?) < 0.01',
    ];
    final args = <Object?>[expenseDate, category, amount];
    if (siteId != null) {
      whereParts.add('site_id = ?');
      args.add(siteId);
    } else {
      whereParts.add('site_id IS NULL');
    }
    if (excludeId != null) {
      whereParts.add('id != ?');
      args.add(excludeId);
    }
    final rows = await db.query(
      'site_expenses',
      columns: ['id'],
      where: whereParts.join(' AND '),
      whereArgs: args,
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> saveSiteExpense(SiteExpense expense) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final map = expense
        .copyWith(
          createdAt: expense.createdAt.isEmpty ? now : expense.createdAt,
          updatedAt: now,
        )
        .toMap();
    int id;
    if (expense.id == null) {
      map.remove('id');
      id = await db.insert('site_expenses', map);
    } else {
      id = expense.id!;
      await db.update(
        'site_expenses',
        map,
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await _markRowPendingAndQueue(db, 'site_expenses', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<List<SiteExpense>> getSiteExpenses({
    int? siteId,
    String? paymentStatus,
    String? fromDate,
    String? toDate,
    String query = '',
  }) async {
    final db = await database;
    final whereParts = <String>[
      "(se.deleted_at = '' OR se.deleted_at IS NULL)",
    ];
    final args = <Object?>[];
    if (siteId != null) {
      whereParts.add('se.site_id = ?');
      args.add(siteId);
    }
    if (paymentStatus != null &&
        paymentStatus.trim().isNotEmpty &&
        paymentStatus != 'All') {
      whereParts.add('se.payment_status = ?');
      args.add(paymentStatus.trim());
    }
    if (fromDate != null && fromDate.trim().isNotEmpty) {
      whereParts.add('se.expense_date >= ?');
      args.add(fromDate.trim());
    }
    if (toDate != null && toDate.trim().isNotEmpty) {
      whereParts.add('se.expense_date <= ?');
      args.add(toDate.trim());
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        '(se.category LIKE ? OR se.description LIKE ? OR se.supplier_or_person LIKE ? OR cs.site_name LIKE ?)',
      );
      args.addAll(List.filled(4, '%$q%'));
    }
    final rows = await db.rawQuery('''
      SELECT se.*,
             COALESCE(cs.site_name, '') AS site_name,
             COALESCE(s.name, '') AS supplier_name
      FROM site_expenses se
      LEFT JOIN customer_sites cs ON cs.id = se.site_id
      LEFT JOIN suppliers s ON s.id = se.supplier_id
      WHERE ${whereParts.join(' AND ')}
      ORDER BY se.expense_date DESC, se.id DESC
    ''', args);
    return rows.map(SiteExpense.fromMap).toList();
  }

  Future<void> deleteSiteExpense(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'site_expenses', id);
      await txn.delete('site_expenses', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Suppliers & Ledger (Section 14)
  // ---------------------------------------------------------------------------

  Future<int> saveSupplier(Supplier supplier) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final map = supplier
        .copyWith(
          createdAt: supplier.createdAt.isEmpty ? now : supplier.createdAt,
          updatedAt: now,
        )
        .toMap();
    int id;
    if (supplier.id == null) {
      map.remove('id');
      id = await db.insert('suppliers', map);
    } else {
      id = supplier.id!;
      await db.update('suppliers', map, where: 'id = ?', whereArgs: [id]);
    }
    await _markRowPendingAndQueue(db, 'suppliers', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<List<Supplier>> getSuppliersWithBalances({String query = ''}) async {
    final db = await database;
    final whereParts = <String>[
      "(s.deleted_at = '' OR s.deleted_at IS NULL)",
    ];
    final args = <Object?>[];
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add('(s.name LIKE ? OR s.mobile LIKE ? OR s.address LIKE ?)');
      args.addAll(List.filled(3, '%$q%'));
    }
    final rows = await db.rawQuery('''
      SELECT s.*,
             COALESCE((
               SELECT SUM(amount) FROM supplier_transactions st
               WHERE st.supplier_id = s.id
                 AND st.txn_type = 'purchase'
                 AND (st.deleted_at = '' OR st.deleted_at IS NULL)
             ), 0) AS total_purchases,
             COALESCE((
               SELECT SUM(amount) FROM supplier_transactions st
               WHERE st.supplier_id = s.id
                 AND st.txn_type = 'payment'
                 AND (st.deleted_at = '' OR st.deleted_at IS NULL)
             ), 0) AS total_paid
      FROM suppliers s
      WHERE ${whereParts.join(' AND ')}
      ORDER BY s.name COLLATE NOCASE ASC
    ''', args);
    return rows.map(Supplier.fromMap).toList();
  }

  Future<void> deleteSupplier(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'suppliers', id);
      await txn.delete('suppliers', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  Future<int> saveSupplierTransaction(SupplierTransaction txnItem) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final map = txnItem
        .copyWith(
          createdAt: txnItem.createdAt.isEmpty ? now : txnItem.createdAt,
          updatedAt: now,
        )
        .toMap();
    int id;
    if (txnItem.id == null) {
      map.remove('id');
      id = await db.insert('supplier_transactions', map);
    } else {
      id = txnItem.id!;
      await db.update(
        'supplier_transactions',
        map,
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await _markRowPendingAndQueue(db, 'supplier_transactions', id, now);
    onLocalMutation?.call();
    return id;
  }

  Future<List<SupplierTransaction>> getSupplierTransactions({
    int? supplierId,
    int? siteId,
  }) async {
    final db = await database;
    final whereParts = <String>[
      "(st.deleted_at = '' OR st.deleted_at IS NULL)",
    ];
    final args = <Object?>[];
    if (supplierId != null) {
      whereParts.add('st.supplier_id = ?');
      args.add(supplierId);
    }
    if (siteId != null) {
      whereParts.add('st.site_id = ?');
      args.add(siteId);
    }
    final rows = await db.rawQuery('''
      SELECT st.*,
             COALESCE(s.name, '') AS supplier_name,
             COALESCE(cs.site_name, '') AS site_name
      FROM supplier_transactions st
      LEFT JOIN suppliers s ON s.id = st.supplier_id
      LEFT JOIN customer_sites cs ON cs.id = st.site_id
      WHERE ${whereParts.join(' AND ')}
      ORDER BY st.txn_date DESC, st.id DESC
    ''', args);
    return rows.map(SupplierTransaction.fromMap).toList();
  }

  Future<void> deleteSupplierTransaction(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'supplier_transactions', id);
      await txn.delete(
        'supplier_transactions',
        where: 'id = ?',
        whereArgs: [id],
      );
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Site-wise Profit & Loss + Reports Queries (Sections 15 & 16)
  // ---------------------------------------------------------------------------

  Future<List<SiteProfitLossSummary>> getSiteProfitLossSummaries({
    int? siteId,
    int? customerId,
    String? fromDate,
    String? toDate,
  }) async {
    final db = await database;
    final sites = await getCustomerSites(customerId: customerId);
    final filteredSites = siteId != null
        ? sites.where((s) => s.id == siteId).toList()
        : sites;

    final out = <SiteProfitLossSummary>[];
    for (final site in filteredSites) {
      final sid = site.id;
      if (sid == null) continue;

      // Agreed amount falls back to linked proposal effective total if site.agreedAmount is 0
      var agreed = site.agreedAmount;
      var taxOnAgreed = 0.0;

      final invRows = await db.query(
        'invoices',
        columns: ['grand_total', 'taxable_amount', 'cgst', 'sgst', 'igst', 'received_amount'],
        where: "site_id = ? AND (deleted_at = '' OR deleted_at IS NULL)",
        whereArgs: [sid],
      );
      if (invRows.isNotEmpty) {
        final invGrand = invRows.fold<double>(
          0,
          (s, r) => s + ((r['grand_total'] as num?) ?? 0).toDouble(),
        );
        final invGst = invRows.fold<double>(
          0,
          (s, r) =>
              s +
              ((r['cgst'] as num?) ?? 0).toDouble() +
              ((r['sgst'] as num?) ?? 0).toDouble() +
              ((r['igst'] as num?) ?? 0).toDouble(),
        );
        if (agreed <= 0) agreed = invGrand;
        taxOnAgreed = invGst;
      } else {
        final propRows = await db.query(
          'proposals',
          columns: ['grand_total', 'cgst', 'sgst', 'igst', 'goods_gst_amount', 'services_gst_amount'],
          where: "site_id = ? AND (deleted_at = '' OR deleted_at IS NULL)",
          whereArgs: [sid],
          orderBy: 'id DESC',
          limit: 1,
        );
        if (propRows.isNotEmpty) {
          final p = propRows.first;
          if (agreed <= 0) {
            agreed = ((p['grand_total'] as num?) ?? 0).toDouble();
          }
          final pGst = ((p['cgst'] as num?) ?? 0).toDouble() +
              ((p['sgst'] as num?) ?? 0).toDouble() +
              ((p['igst'] as num?) ?? 0).toDouble() +
              ((p['goods_gst_amount'] as num?) ?? 0).toDouble() +
              ((p['services_gst_amount'] as num?) ?? 0).toDouble();
          taxOnAgreed = pGst;
        }
      }
      final netRevenue = (agreed - taxOnAgreed) < 0 ? 0.0 : (agreed - taxOnAgreed);

      // Customer payments (confirmed site_payments + non-duplicated invoice payments)
      final spWhere = <String>[
        'site_id = ?',
        'is_confirmed = 1',
        "(deleted_at = '' OR deleted_at IS NULL)",
      ];
      final spArgs = <Object?>[sid];
      if (fromDate != null && fromDate.isNotEmpty) {
        spWhere.add('payment_date >= ?');
        spArgs.add(fromDate);
      }
      if (toDate != null && toDate.isNotEmpty) {
        spWhere.add('payment_date <= ?');
        spArgs.add(toDate);
      }
      final spRows = await db.query(
        'site_payments',
        columns: ['amount', 'invoice_id'],
        where: spWhere.join(' AND '),
        whereArgs: spArgs,
      );
      final received = spRows.fold<double>(
        0,
        (s, r) => s + ((r['amount'] as num?) ?? 0).toDouble(),
      );
      final customerOutstanding = agreed - received;

      // Site Expenses (separated by category & Paid/Pending; pre-GST amount!)
      final expList = await getSiteExpenses(
        siteId: sid,
        fromDate: fromDate,
        toDate: toDate,
      );
      var material = 0.0;
      var labour = 0.0;
      var transport = 0.0;
      var other = 0.0;
      var paidDirect = 0.0;
      var unpaidTotal = 0.0;
      var paidTotal = 0.0;

      for (final e in expList) {
        if (e.isMaterialCategory) {
          material += e.amount;
        } else if (e.isLabourCategory) {
          labour += e.amount;
        } else if (e.isTransportCategory) {
          transport += e.amount;
        } else {
          other += e.amount;
        }
        if (e.isPaid) {
          paidTotal += e.amount;
          if (e.supplierId == null) {
            paidDirect += e.amount;
          }
        } else {
          unpaidTotal += e.amount;
        }
      }

      // Supplier purchases & cash payments tagged to this site (prevents double counting!)
      final suppTxns = await getSupplierTransactions(siteId: sid);
      var suppPurch = 0.0;
      var suppCashPaid = 0.0;
      for (final st in suppTxns) {
        if (fromDate != null &&
            fromDate.isNotEmpty &&
            st.txnDate.compareTo(fromDate) < 0) {
          continue;
        }
        if (toDate != null &&
            toDate.isNotEmpty &&
            st.txnDate.compareTo(toDate) > 0) {
          continue;
        }
        if (st.isPurchase) {
          suppPurch += st.amount;
        } else {
          suppCashPaid += st.amount;
        }
      }
      final siteSuppOutstanding = suppPurch - suppCashPaid;

      final totalExpenses = material + labour + transport + other;
      final cashMade = paidDirect + suppCashPaid;
      final estCost = site.totalSiteCost;
      final estProfit = netRevenue - estCost;

      out.add(
        SiteProfitLossSummary(
          siteId: sid,
          customerId: site.customerId,
          siteName: site.siteName,
          customerName: site.customerName,
          siteStatus: site.siteStatus,
          agreedAmount: agreed,
          netRevenue: netRevenue,
          customerReceived: received,
          customerOutstanding: customerOutstanding,
          materialCost: material,
          labourCost: labour,
          transportCost: transport,
          otherExpenses: other,
          totalSiteExpenses: totalExpenses,
          paidExpenses: paidTotal,
          unpaidExpenses: unpaidTotal,
          supplierOutstanding: siteSuppOutstanding < 0 ? 0 : siteSuppOutstanding,
          estimatedCost: estCost,
          estimatedProfit: estProfit,
          cashPaymentsMade: cashMade,
        ),
      );
    }
    return out;
  }

  Future<String> _ensureUniqueDocNumber(
    DatabaseExecutor executor, {
    required String table,
    required String column,
    required String requestedNumber,
    required String defaultPrefix,
  }) async {
    final trimmed = requestedNumber.trim();
    if (trimmed.isNotEmpty) {
      final existing = await executor.query(
        table,
        columns: ['id'],
        where: '$column = ?',
        whereArgs: [trimmed],
        limit: 1,
      );
      if (existing.isEmpty) return trimmed;
    }

    final prefix = '$defaultPrefix-${DateTime.now().year}-';
    final rows = await executor.query(
      table,
      columns: [column],
      where: '$column LIKE ?',
      whereArgs: ['$prefix%'],
    );
    var maxSeq = 0;
    for (final row in rows) {
      final numStr = (row[column] as String?) ?? '';
      if (numStr.startsWith(prefix)) {
        final tail = numStr.substring(prefix.length);
        final parsed = int.tryParse(tail);
        if (parsed != null && parsed > maxSeq) {
          maxSeq = parsed;
        }
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  Future<int> saveProposal(Proposal proposal) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      int proposalId;
      if (proposal.id == null) {
        final uniqueNumber = await _ensureUniqueDocNumber(
          txn,
          table: 'proposals',
          column: 'proposal_number',
          requestedNumber: proposal.proposalNumber,
          defaultPrefix: 'SS-PROP',
        );
        final data = proposal
            .copyWith(
              proposalNumber: uniqueNumber,
              createdAt: proposal.createdAt.isEmpty ? now : proposal.createdAt,
              updatedAt: now,
            )
            .toMap();
        data.remove('id');
        proposalId = await txn.insert('proposals', data);
      } else {
        proposalId = proposal.id!;
        final data = proposal.copyWith(updatedAt: now).toMap();
        await txn.update(
          'proposals',
          data,
          where: 'id = ?',
          whereArgs: [proposalId],
        );
        final oldItems = await txn.query(
          'proposal_items',
          columns: ['id'],
          where: 'proposal_id = ?',
          whereArgs: [proposalId],
        );
        for (final oi in oldItems) {
          await _enqueueDeleteById(txn, 'proposal_items', oi['id'] as int);
        }
        await txn.delete(
          'proposal_items',
          where: 'proposal_id = ?',
          whereArgs: [proposalId],
        );
      }

      await _markRowPendingAndQueue(txn, 'proposals', proposalId, now);

      for (var i = 0; i < proposal.items.length; i++) {
        final item = proposal.items[i]
            .copyWith(id: null, proposalId: proposalId, sortOrder: i)
            .toMap(overrideProposalId: proposalId);
        item.remove('id');
        final itemId = await txn.insert('proposal_items', item);
        await _markRowPendingAndQueue(txn, 'proposal_items', itemId, now);
      }
      onLocalMutation?.call();
      return proposalId;
    });
  }

  Future<Proposal?> getProposalById(int id) async {
    final db = await database;
    final rows = await db.query(
      'proposals',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final itemRows = await db.query(
      'proposal_items',
      where: 'proposal_id = ?',
      whereArgs: [id],
      orderBy: 'sort_order ASC, id ASC',
    );
    return Proposal.fromMap(
      rows.first,
      items: itemRows.map(ProposalItem.fromMap).toList(),
    );
  }

  Future<List<Proposal>> getProposals({
    String query = '',
    int? customerId,
  }) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <Object?>[];

    if (customerId != null) {
      whereParts.add('customer_id = ?');
      args.add(customerId);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        '(proposal_number LIKE ? OR customer_name LIKE ? OR customer_mobile LIKE ?)',
      );
      args.addAll(['%$q%', '%$q%', '%$q%']);
    }

    final rows = await db.query(
      'proposals',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'proposal_date DESC, id DESC',
    );

    final proposals = <Proposal>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final itemRows = await db.query(
        'proposal_items',
        where: 'proposal_id = ?',
        whereArgs: [id],
        orderBy: 'sort_order ASC, id ASC',
      );
      proposals.add(
        Proposal.fromMap(
          row,
          items: itemRows.map(ProposalItem.fromMap).toList(),
        ),
      );
    }
    return proposals;
  }

  Future<void> deleteProposal(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'proposals', id);
      await txn.delete('proposals', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Invoices, Payments & Invoice Cloning
  // ---------------------------------------------------------------------------

  Future<String> generateNextInvoiceNumber({DateTime? now}) async {
    final year = (now ?? DateTime.now()).year;
    final prefix = 'SS-INV-$year-';
    final db = await database;
    final rows = await db.query(
      'invoices',
      columns: ['invoice_number'],
      where: 'invoice_number LIKE ?',
      whereArgs: ['$prefix%'],
    );
    var maxSeq = 0;
    for (final row in rows) {
      final numStr = (row['invoice_number'] as String?) ?? '';
      if (numStr.startsWith(prefix)) {
        final tail = numStr.substring(prefix.length);
        final parsed = int.tryParse(tail);
        if (parsed != null && parsed > maxSeq) {
          maxSeq = parsed;
        }
      }
    }
    final next = (maxSeq + 1).toString().padLeft(4, '0');
    return '$prefix$next';
  }

  /// Creates an independent unsaved clone of [original] with a brand new
  /// invoice number, today's date, receivedAmount = 0, balance = grandTotal,
  /// status = Unpaid, and zero copied payment transactions.
  Future<Invoice> prepareClonedInvoice(
    Invoice original, {
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final nextNumber = await generateNextInvoiceNumber(now: current);
    final newDate = AppFormatters.dateIso(current);

    return Invoice(
      id: null,
      invoiceNumber: nextNumber,
      invoiceDate: newDate,
      customerId: original.customerId,
      customerName: original.customerName,
      customerMobile: original.customerMobile,
      customerAddress: original.customerAddress,
      customerGstNumber: original.customerGstNumber,
      consumerNumber: original.consumerNumber,
      isGstInvoice: original.isGstInvoice,
      gstPercentage: original.gstPercentage,
      supplyType: original.supplyType,
      subtotal: original.subtotal,
      discount: original.discount,
      taxableAmount: original.taxableAmount,
      cgst: original.cgst,
      sgst: original.sgst,
      igst: original.igst,
      applyRoundOff: original.applyRoundOff,
      roundOff: original.roundOff,
      grandTotal: original.grandTotal,
      receivedAmount: 0,
      balanceAmount: original.grandTotal,
      paymentStatus: PaymentStatus.unpaid,
      notes: original.notes,
      items: original.items
          .map(
            (item) => InvoiceItem(
              id: null,
              invoiceId: null,
              componentId: item.componentId,
              description: item.description,
              brandName: item.brandName,
              modelName: item.modelName,
              specification: item.specification,
              quantity: item.quantity,
              unit: item.unit,
              rate: item.rate,
              discount: item.discount,
              amount: item.amount,
              sortOrder: item.sortOrder,
            ),
          )
          .toList(),
      payments: const [],
    );
  }

  Future<int> saveInvoice(Invoice invoice) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      int invoiceId;
      if (invoice.id == null) {
        final uniqueNumber = await _ensureUniqueDocNumber(
          txn,
          table: 'invoices',
          column: 'invoice_number',
          requestedNumber: invoice.invoiceNumber,
          defaultPrefix: 'SS-INV',
        );
        final data = invoice
            .copyWith(
              invoiceNumber: uniqueNumber,
              createdAt: invoice.createdAt.isEmpty ? now : invoice.createdAt,
              updatedAt: now,
            )
            .toMap();
        data.remove('id');
        invoiceId = await txn.insert('invoices', data);

        if (invoice.receivedAmount > 0) {
          final payId = await txn.insert('payments', {
            'invoice_id': invoiceId,
            'amount': invoice.receivedAmount,
            'payment_date': invoice.invoiceDate,
            'payment_mode': 'Initial Payment',
            'reference_note': 'Recorded with invoice',
            'created_at': now,
          });
          await _markRowPendingAndQueue(txn, 'payments', payId, now);
        }
      } else {
        invoiceId = invoice.id!;
        final data = invoice.copyWith(updatedAt: now).toMap();
        await txn.update(
          'invoices',
          data,
          where: 'id = ?',
          whereArgs: [invoiceId],
        );
        final oldItems = await txn.query(
          'invoice_items',
          columns: ['id'],
          where: 'invoice_id = ?',
          whereArgs: [invoiceId],
        );
        for (final oi in oldItems) {
          await _enqueueDeleteById(txn, 'invoice_items', oi['id'] as int);
        }
        await txn.delete(
          'invoice_items',
          where: 'invoice_id = ?',
          whereArgs: [invoiceId],
        );
      }

      await _markRowPendingAndQueue(txn, 'invoices', invoiceId, now);

      for (var i = 0; i < invoice.items.length; i++) {
        final item = invoice.items[i]
            .copyWith(id: null, invoiceId: invoiceId, sortOrder: i)
            .toMap(overrideInvoiceId: invoiceId);
        item.remove('id');
        final itemId = await txn.insert('invoice_items', item);
        await _markRowPendingAndQueue(txn, 'invoice_items', itemId, now);
      }
      onLocalMutation?.call();
      return invoiceId;
    });
  }

  Future<Invoice?> getInvoiceById(int id) async {
    final db = await database;
    final rows = await db.query(
      'invoices',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final itemRows = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [id],
      orderBy: 'sort_order ASC, id ASC',
    );
    final paymentRows = await db.query(
      'payments',
      where: 'invoice_id = ?',
      whereArgs: [id],
      orderBy: 'payment_date DESC, id DESC',
    );
    return Invoice.fromMap(
      rows.first,
      items: itemRows.map(InvoiceItem.fromMap).toList(),
      payments: paymentRows.map(PaymentRecord.fromMap).toList(),
    );
  }

  Future<List<Invoice>> getInvoices({
    String query = '',
    int? customerId,
    PaymentStatus? statusFilter,
  }) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <Object?>[];

    if (customerId != null) {
      whereParts.add('customer_id = ?');
      args.add(customerId);
    }
    if (statusFilter != null) {
      whereParts.add('payment_status = ?');
      args.add(statusFilter.label);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add(
        '(invoice_number LIKE ? OR customer_name LIKE ? OR customer_mobile LIKE ?)',
      );
      args.addAll(['%$q%', '%$q%', '%$q%']);
    }

    final rows = await db.query(
      'invoices',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'invoice_date DESC, id DESC',
    );

    final invoices = <Invoice>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final itemRows = await db.query(
        'invoice_items',
        where: 'invoice_id = ?',
        whereArgs: [id],
        orderBy: 'sort_order ASC, id ASC',
      );
      final paymentRows = await db.query(
        'payments',
        where: 'invoice_id = ?',
        whereArgs: [id],
        orderBy: 'payment_date DESC, id DESC',
      );
      invoices.add(
        Invoice.fromMap(
          row,
          items: itemRows.map(InvoiceItem.fromMap).toList(),
          payments: paymentRows.map(PaymentRecord.fromMap).toList(),
        ),
      );
    }
    return invoices;
  }

  Future<void> addInvoicePayment({
    required int invoiceId,
    required double amount,
    required String paymentDate,
    required String paymentMode,
    String referenceNote = '',
  }) async {
    if (amount <= 0) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final rows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      if (rows.isEmpty) return;

      final current = Invoice.fromMap(rows.first);
      final payId = await txn.insert('payments', {
        'invoice_id': invoiceId,
        'amount': amount,
        'payment_date': paymentDate,
        'payment_mode': paymentMode,
        'reference_note': referenceNote,
        'created_at': now,
      });
      await _markRowPendingAndQueue(txn, 'payments', payId, now);

      final newReceived = AppFormatters.round2(current.receivedAmount + amount);
      final newBalance = AppFormatters.round2(
        (current.grandTotal - newReceived).clamp(0.0, double.infinity),
      );
      final newStatus = newBalance <= 0.009
          ? PaymentStatus.paid
          : (newReceived > 0.009 ? PaymentStatus.partial : PaymentStatus.unpaid);

      await txn.update(
        'invoices',
        {
          'received_amount': newReceived,
          'balance_amount': newBalance,
          'payment_status': newStatus.label,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );
      await _markRowPendingAndQueue(txn, 'invoices', invoiceId, now);
    });
    onLocalMutation?.call();
  }

  Future<void> deleteInvoicePayment({
    required int paymentId,
    required int invoiceId,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'payments', paymentId);
      await txn.delete('payments', where: 'id = ?', whereArgs: [paymentId]);

      final invRows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      if (invRows.isEmpty) return;
      final inv = Invoice.fromMap(invRows.first);

      final sumRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS total_paid FROM payments WHERE invoice_id = ?',
        [invoiceId],
      );
      final newReceived = AppFormatters.round2(
        ((sumRows.first['total_paid'] as num?) ?? 0).toDouble(),
      );
      final newBalance = AppFormatters.round2(
        (inv.grandTotal - newReceived).clamp(0.0, double.infinity),
      );
      final newStatus = newBalance <= 0.009
          ? PaymentStatus.paid
          : (newReceived > 0.009 ? PaymentStatus.partial : PaymentStatus.unpaid);

      await txn.update(
        'invoices',
        {
          'received_amount': newReceived,
          'balance_amount': newBalance,
          'payment_status': newStatus.label,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );
      await _markRowPendingAndQueue(txn, 'invoices', invoiceId, now);
    });
    onLocalMutation?.call();
  }

  Future<void> deleteInvoice(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await _enqueueDeleteById(txn, 'invoices', id);
      await txn.delete('invoices', where: 'id = ?', whereArgs: [id]);
    });
    onLocalMutation?.call();
  }

  // ---------------------------------------------------------------------------
  // Draft Auto-Save
  // ---------------------------------------------------------------------------

  Future<void> saveDraft(String key, String jsonPayload) async {
    final db = await database;
    await db.insert(
      'drafts',
      {
        'draft_key': key,
        'payload': jsonPayload,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> loadDraft(String key) async {
    final db = await database;
    final rows = await db.query(
      'drafts',
      where: 'draft_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['payload'] as String?;
  }

  Future<void> clearDraft(String key) async {
    final db = await database;
    await db.delete('drafts', where: 'draft_key = ?', whereArgs: [key]);
  }

  // ---------------------------------------------------------------------------
  // Backup & Restore
  // ---------------------------------------------------------------------------

  Future<File> copyDatabaseToFile(String destinationPath) async {
    await database;
    final dbPath = await getDatabaseFilePath();
    final sourceFile = File(dbPath);
    if (!await sourceFile.exists()) {
      throw StateError('Database file not found at $dbPath');
    }
    await _db?.rawQuery('PRAGMA wal_checkpoint(FULL)');
    final destFile = File(destinationPath);
    await destFile.parent.create(recursive: true);
    return sourceFile.copy(destinationPath);
  }

  Future<void> restoreDatabaseFromFile(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw ArgumentError('Backup file does not exist.');
    }
    final bytes = await sourceFile.openRead(0, 16).fold<List<int>>(
          <int>[],
          (prev, chunk) => prev..addAll(chunk),
        );
    const header = 'SQLite format 3';
    if (bytes.length < header.length ||
        String.fromCharCodes(bytes.take(header.length)) != header) {
      throw FormatException('Selected file is not a valid SQLite backup.');
    }

    final dbPath = await getDatabaseFilePath();
    await close();

    for (final suffix in ['-wal', '-shm']) {
      final sideFile = File('$dbPath$suffix');
      if (await sideFile.exists()) {
        await sideFile.delete();
      }
    }

    await sourceFile.copy(dbPath);
    await database;
  }

  static const List<String> syncTableOrder = [
    'company_settings',
    'customers',
    'component_categories',
    'brands',
    'models',
    'specifications',
    'units',
    'components',
    'component_prices',
    'proposals',
    'proposal_items',
    'invoices',
    'invoice_items',
    'payments',
  ];

  /// Exports all business tables in dependency order for cloud backup/sync.
  Future<Map<String, List<Map<String, Object?>>>> exportAllTablesForSync() async {
    final db = await database;
    return db.transaction((txn) async {
      final result = <String, List<Map<String, Object?>>>{};
      for (final table in syncTableOrder) {
        final rows = await txn.query(table, orderBy: 'id ASC');
        result[table] = rows
            .map((row) => Map<String, Object?>.from(row))
            .toList();
      }
      return result;
    });
  }

  /// Atomically replaces local business tables with a validated cloud snapshot.
  Future<void> replaceAllFromCloudSnapshot(
    Map<String, List<Map<String, Object?>>> snapshot,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in syncTableOrder.reversed) {
        await txn.delete(table);
      }

      for (final table in syncTableOrder) {
        final rows = snapshot[table] ?? const <Map<String, Object?>>[];
        if (table == 'company_settings' && rows.isEmpty) {
          await txn.insert(
            'company_settings',
            CompanySettings.defaults().toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          continue;
        }
        for (final row in rows) {
          await txn.insert(
            table,
            Map<String, Object?>.from(row),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  /// Wipes all cached business data & drafts when needed.
  Future<void> clearAllLocalData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in syncTableOrder.reversed) {
        await txn.delete(table);
      }
      await txn.delete('drafts');
      await txn.delete('sync_queue');
    });
  }

  // ---------------------------------------------------------------------------
  // Offline-First Sync Queue & Delta Helpers (Phase 2)
  // ---------------------------------------------------------------------------

  Future<String> _markRowPendingAndQueue(
    DatabaseExecutor executor,
    String table,
    int rowId,
    String nowIso,
  ) async {
    final rows = await executor.query(
      table,
      where: 'id = ?',
      whereArgs: [rowId],
      limit: 1,
    );
    var syncId = '';
    if (rows.isNotEmpty) {
      syncId = ((rows.first['sync_id'] as String?) ?? '').trim();
    }
    if (syncId.isEmpty) {
      syncId = _uuid.v4();
    }

    await executor.update(
      table,
      {
        'vendor_id': _activeVendorId,
        'sync_id': syncId,
        'sync_status': 'pending',
        'updated_at': nowIso,
      },
      where: 'id = ?',
      whereArgs: [rowId],
    );

    if (_activeVendorId.isNotEmpty) {
      await executor.insert(
        'sync_queue',
        {
          'vendor_id': _activeVendorId,
          'table_name': table,
          'record_sync_id': syncId,
          'operation': 'upsert',
          'payload': jsonEncode({'local_id': rowId}),
          'status': 'pending',
          'retry_count': 0,
          'last_error': '',
          'created_at': nowIso,
          'updated_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    return syncId;
  }

  Future<void> _enqueueDeleteById(
    DatabaseExecutor executor,
    String table,
    int rowId,
  ) async {
    if (_activeVendorId.isEmpty) return;
    final rows = await executor.query(
      table,
      columns: ['sync_id'],
      where: 'id = ?',
      whereArgs: [rowId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final syncId = ((rows.first['sync_id'] as String?) ?? '').trim();
    if (syncId.isEmpty) return;
    final nowIso = DateTime.now().toIso8601String();
    await executor.insert(
      'sync_queue',
      {
        'vendor_id': _activeVendorId,
        'table_name': table,
        'record_sync_id': syncId,
        'operation': 'delete',
        'payload': jsonEncode({'local_id': rowId}),
        'status': 'pending',
        'retry_count': 0,
        'last_error': '',
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> enqueueExistingRecordForSync(String table, int rowId) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await _markRowPendingAndQueue(db, table, rowId, now);
    onLocalMutation?.call();
  }

  Future<void> enqueueDeleteRecordForSync(String table, int rowId) async {
    final db = await database;
    await _enqueueDeleteById(db, table, rowId);
    onLocalMutation?.call();
  }

  Future<({int pending, int failed})> getSyncQueueCounts(String vendorId) async {
    final db = await database;
    final pending = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM sync_queue WHERE vendor_id = ? AND status = 'pending'",
            [vendorId],
          ),
        ) ??
        0;
    final failed = Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM sync_queue WHERE vendor_id = ? AND status = 'failed'",
            [vendorId],
          ),
        ) ??
        0;
    return (pending: pending, failed: failed);
  }

  Future<List<Map<String, Object?>>> getSyncQueueItems(String vendorId) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      where: "vendor_id = ? AND status IN ('pending', 'failed')",
      whereArgs: [vendorId],
      orderBy: 'id ASC',
    );
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<Map<String, Object?>?> getLocalRowBySyncId(
    String table,
    String syncId,
  ) async {
    final db = await database;
    final rows = await db.query(
      table,
      where: 'sync_id = ?',
      whereArgs: [syncId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(rows.first);
  }

  Future<String?> getSyncIdForLocalId(String table, int? localId) async {
    if (localId == null) return null;
    final db = await database;
    final rows = await db.query(
      table,
      columns: ['sync_id'],
      where: 'id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final sid = ((rows.first['sync_id'] as String?) ?? '').trim();
    return sid.isEmpty ? null : sid;
  }

  Future<int?> getLocalIdForSyncId(String table, String? syncId) async {
    if (syncId == null || syncId.trim().isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      table,
      columns: ['id'],
      where: 'sync_id = ?',
      whereArgs: [syncId.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['id'] as int?;
  }

  Future<void> markSyncItemSynced({
    required int queueId,
    required String table,
    required String syncId,
    required bool isDelete,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('sync_queue', where: 'id = ?', whereArgs: [queueId]);
      if (!isDelete) {
        await txn.update(
          table,
          {'sync_status': 'synced'},
          where: 'sync_id = ?',
          whereArgs: [syncId],
        );
      }
    });
  }

  Future<void> markSyncItemFailed({
    required int queueId,
    required String table,
    required String syncId,
    required String error,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.rawUpdate(
        "UPDATE sync_queue SET status = 'failed', retry_count = retry_count + 1, last_error = ?, updated_at = ? WHERE id = ?",
        [error, now, queueId],
      );
      await txn.update(
        table,
        {'sync_status': 'failed'},
        where: 'sync_id = ?',
        whereArgs: [syncId],
      );
    });
  }

  Future<void> retryFailedSyncItems(String vendorId) async {
    final db = await database;
    await db.update(
      'sync_queue',
      {'status': 'pending', 'updated_at': DateTime.now().toIso8601String()},
      where: "vendor_id = ? AND status = 'failed'",
      whereArgs: [vendorId],
    );
  }

  /// Applies a pulled cloud row locally unless there is an unsynced local edit.
  /// Returns `true` if applied, `false` if skipped due to pending local change.
  Future<bool> applyPulledCloudRow({
    required String table,
    required String syncId,
    required Map<String, Object?> localRow,
    bool isDeleted = false,
  }) async {
    final db = await database;
    final existing = await db.query(
      table,
      columns: ['id', 'sync_status', 'updated_at'],
      where: table == 'company_settings' ? 'id = 1' : 'sync_id = ?',
      whereArgs: table == 'company_settings' ? null : [syncId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final status = (existing.first['sync_status'] as String?) ?? '';
      if (status == 'pending') {
        return false;
      }
      if (isDeleted) {
        await db.delete(
          table,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
        return true;
      }
      final updated = Map<String, Object?>.from(localRow)
        ..['id'] = existing.first['id']
        ..['sync_id'] = syncId
        ..['sync_status'] = 'synced';
      await db.update(
        table,
        updated,
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
      return true;
    }

    if (isDeleted) return true;
    final inserted = Map<String, Object?>.from(localRow)
      ..['sync_id'] = syncId
      ..['sync_status'] = 'synced';
    if (table != 'company_settings') {
      inserted.remove('id');
    }
    await db.insert(
      table,
      inserted,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }
}
