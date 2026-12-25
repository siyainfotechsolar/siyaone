import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/constants/solar_presets.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/tax_calculator.dart';
import '../models/company_settings.dart';
import '../models/component_master.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/proposal.dart';

class DashboardStats {
  final int totalProposals;
  final int totalInvoices;
  final int totalCustomers;
  final double pendingPaymentsAmount;
  final int pendingInvoicesCount;

  const DashboardStats({
    this.totalProposals = 0,
    this.totalInvoices = 0,
    this.totalCustomers = 0,
    this.pendingPaymentsAmount = 0,
    this.pendingInvoicesCount = 0,
  });
}

abstract class CentralSyncDelegate {
  Future<void> saveCompanySettings(CompanySettings settings);

  Future<MasterOption> upsertMasterOption({
    required String table,
    required String name,
    int? editId,
    int? brandId,
    int? sortOrder,
  });

  Future<void> setActive(String table, int id, bool active);

  Future<({int componentId, ComponentPriceHistory? priceEntry})> saveComponent(
    SolarComponent component, {
    required bool rateChanged,
    required String nowIso,
  });

  Future<Customer> saveCustomer(Customer customer);

  Future<Proposal> saveProposal(Proposal proposal);

  Future<Invoice> saveInvoice(Invoice invoice);

  Future<
      ({
        PaymentRecord payment,
        double receivedAmount,
        double balanceAmount,
        PaymentStatus status,
        String updatedAt,
      })> addInvoicePayment({
    required Invoice currentInvoice,
    required double amount,
    required String paymentDate,
    required String paymentMode,
    required String referenceNote,
  });

  Future<
      ({
        double receivedAmount,
        double balanceAmount,
        PaymentStatus status,
        String updatedAt,
      })> deleteInvoicePayment({
    required int paymentId,
    required Invoice currentInvoice,
  });

  Future<void> deleteById(String table, int id);

  Future<String> generateNextDocNumber({
    required String table,
    required String column,
    required String prefix,
  });
}

class DatabaseHelper {
  static const String dbFileName = 'sunurja_solar.db';
  static const int dbVersion = 9;

  static final DatabaseHelper instance = DatabaseHelper._();

  DatabaseHelper._({this.customPath});

  /// Creates an isolated [DatabaseHelper] instance for automated tests.
  factory DatabaseHelper.forTest(String path) =>
      DatabaseHelper._(customPath: path);

  final String? customPath;
  Database? _db;
  CentralSyncDelegate? _centralSync;

  void attachCentralSync(CentralSyncDelegate? delegate) {
    _centralSync = delegate;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<String> getDatabaseFilePath() async {
    if (customPath != null) return customPath!;
    final dbDir = await getDatabasesPath();
    return p.join(dbDir, dbFileName);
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
          await db.rawQuery('SELECT COUNT(*) FROM proposals'),
        ) ??
        0;
    final invCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM invoices'),
        ) ??
        0;
    final custCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM customers'),
        ) ??
        0;
    final pendingRows = await db.rawQuery(
      'SELECT COALESCE(SUM(balance_amount), 0) AS total_pending, '
      'COUNT(*) AS pending_count '
      'FROM invoices WHERE balance_amount > 0.01',
    );
    final pendingAmount =
        ((pendingRows.first['total_pending'] as num?) ?? 0).toDouble();
    final pendingCount = (pendingRows.first['pending_count'] as int?) ?? 0;

    return DashboardStats(
      totalProposals: propCount,
      totalInvoices: invCount,
      totalCustomers: custCount,
      pendingPaymentsAmount: pendingAmount,
      pendingInvoicesCount: pendingCount,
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
    final updated = settings.copyWith(
      id: 1,
      updatedAt: DateTime.now().toIso8601String(),
    );
    if (_centralSync != null) {
      await _centralSync!.saveCompanySettings(updated);
    }
    await db.insert(
      'company_settings',
      updated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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
    if (_centralSync != null) {
      final central = await _centralSync!.upsertMasterOption(
        table: 'component_categories',
        name: name,
        editId: editId,
      );
      await db.insert(
        'component_categories',
        {
          'id': central.id,
          'name': central.name,
          'sort_order': central.sortOrder,
          'is_active': central.isActive ? 1 : 0,
          'created_at': central.createdAt.isEmpty
              ? DateTime.now().toIso8601String()
              : central.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return central;
    }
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
      'created_at': DateTime.now().toIso8601String(),
    });
    return MasterOption(id: id, name: name, sortOrder: maxOrder + 1);
  }

  Future<void> setCategoryActive(int id, bool active) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.setActive('component_categories', id, active);
    }
    await db.update(
      'component_categories',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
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
    if (_centralSync != null) {
      await _centralSync!.setActive('brands', id, active);
    }
    await db.update(
      'brands',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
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
    if (_centralSync != null) {
      final central = await _centralSync!.upsertMasterOption(
        table: 'models',
        name: name,
        editId: editId,
        brandId: brandId,
      );
      await db.insert(
        'models',
        {
          'id': central.id,
          'brand_id': central.parentId,
          'name': central.name,
          'is_active': central.isActive ? 1 : 0,
          'created_at': central.createdAt.isEmpty
              ? DateTime.now().toIso8601String()
              : central.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return central;
    }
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
      final row = await db.query('models', where: 'id = ?', whereArgs: [editId]);
      return MasterOption.fromMap(row.first, parentColumn: 'brand_id');
    }
    final id = await db.insert('models', {
      'brand_id': brandId,
      'name': name,
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
    return MasterOption(id: id, name: name, parentId: brandId);
  }

  Future<void> setModelActive(int id, bool active) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.setActive('models', id, active);
    }
    await db.update(
      'models',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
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
    if (_centralSync != null) {
      await _centralSync!.setActive('specifications', id, active);
    }
    await db.update(
      'specifications',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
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
    if (_centralSync != null) {
      await _centralSync!.setActive('units', id, active);
    }
    await db.update(
      'units',
      {'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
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
    if (_centralSync != null) {
      final central = await _centralSync!.upsertMasterOption(
        table: table,
        name: name,
        editId: editId,
      );
      await db.insert(
        table,
        {
          'id': central.id,
          'name': central.name,
          'is_active': central.isActive ? 1 : 0,
          'created_at': central.createdAt.isEmpty
              ? DateTime.now().toIso8601String()
              : central.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return central;
    }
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
      final row = await db.query(table, where: 'id = ?', whereArgs: [editId]);
      return MasterOption.fromMap(row.first);
    }
    final id = await db.insert(table, {
      'name': name,
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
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

    if (_centralSync != null) {
      var rateChanged = true;
      if (component.id != null) {
        final prevRows = await db.query(
          'components',
          where: 'id = ?',
          whereArgs: [component.id!],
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
      }
      final central = await _centralSync!.saveComponent(
        component.copyWith(componentName: name),
        rateChanged: rateChanged,
        nowIso: now,
      );
      return db.transaction((txn) async {
        final data = component
            .copyWith(
              id: central.componentId,
              componentName: name,
              createdAt: component.createdAt.isEmpty ? now : component.createdAt,
              updatedAt: now,
            )
            .toMap();
        await txn.insert(
          'components',
          data,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        if (central.priceEntry != null) {
          await txn.update(
            'component_prices',
            {'is_current': 0},
            where: 'component_id = ?',
            whereArgs: [central.componentId],
          );
          await txn.insert(
            'component_prices',
            {
              'id': central.priceEntry!.id,
              'component_id': central.componentId,
              'purchase_rate': central.priceEntry!.purchaseRate,
              'selling_rate': central.priceEntry!.sellingRate,
              'gst_rate': central.priceEntry!.gstRate,
              'effective_from': central.priceEntry!.effectiveFrom,
              'is_current': central.priceEntry!.isCurrent ? 1 : 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        return central.componentId;
      });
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

      if (rateChanged) {
        await txn.update(
          'component_prices',
          {'is_current': 0},
          where: 'component_id = ?',
          whereArgs: [compId],
        );
        await txn.insert('component_prices', {
          'component_id': compId,
          'purchase_rate': component.purchaseRate,
          'selling_rate': component.sellingRate,
          'gst_rate': component.gstRate,
          'effective_from': now,
          'is_current': 1,
        });
      }

      return compId;
    });
  }

  Future<void> setComponentActive(int id, bool active) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.setActive('components', id, active);
    }
    await db.update(
      'components',
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteComponent(int id) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.deleteById('components', id);
    }
    await db.delete('components', where: 'id = ?', whereArgs: [id]);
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
    if (_centralSync != null) {
      final saved = await _centralSync!.saveCustomer(
        customer.copyWith(
          createdAt: customer.createdAt.isEmpty ? now : customer.createdAt,
          updatedAt: now,
        ),
      );
      await db.insert(
        'customers',
        saved.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return saved.id!;
    }
    final data = customer
        .copyWith(
          createdAt: customer.createdAt.isEmpty ? now : customer.createdAt,
          updatedAt: now,
        )
        .toMap();
    data.remove('id');
    return db.insert('customers', data);
  }

  Future<void> updateCustomer(Customer customer) async {
    if (customer.id == null) return;
    final db = await database;
    final updated = customer.copyWith(
      updatedAt: DateTime.now().toIso8601String(),
    );
    if (_centralSync != null) {
      final saved = await _centralSync!.saveCustomer(updated);
      await db.insert(
        'customers',
        saved.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }
    await db.update(
      'customers',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<void> deleteCustomer(int id) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.deleteById('customers', id);
    }
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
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
      where: 'name LIKE ? OR mobile LIKE ? OR village_city LIKE ?',
      whereArgs: ['%$q%', '%$q%', '%$q%'],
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
    if (_centralSync != null) {
      return _centralSync!.generateNextDocNumber(
        table: 'proposals',
        column: 'proposal_number',
        prefix: prefix,
      );
    }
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
            ),
          )
          .toList(),
    );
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

    if (_centralSync != null) {
      final saved = await _centralSync!.saveProposal(
        proposal.copyWith(
          createdAt: proposal.createdAt.isEmpty ? now : proposal.createdAt,
          updatedAt: now,
        ),
      );
      final proposalId = saved.id!;
      await db.transaction((txn) async {
        await txn.insert(
          'proposals',
          saved.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'proposal_items',
          where: 'proposal_id = ?',
          whereArgs: [proposalId],
        );
        for (final item in saved.items) {
          await txn.insert(
            'proposal_items',
            item.toMap(overrideProposalId: proposalId),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });
      return proposalId;
    }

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
        await txn.delete(
          'proposal_items',
          where: 'proposal_id = ?',
          whereArgs: [proposalId],
        );
      }

      for (var i = 0; i < proposal.items.length; i++) {
        final item = proposal.items[i]
            .copyWith(id: null, proposalId: proposalId, sortOrder: i)
            .toMap(overrideProposalId: proposalId);
        item.remove('id');
        await txn.insert('proposal_items', item);
      }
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
    if (_centralSync != null) {
      await _centralSync!.deleteById('proposals', id);
    }
    await db.delete('proposals', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Invoices, Payments & Invoice Cloning
  // ---------------------------------------------------------------------------

  Future<String> generateNextInvoiceNumber({DateTime? now}) async {
    final year = (now ?? DateTime.now()).year;
    final prefix = 'SS-INV-$year-';
    if (_centralSync != null) {
      return _centralSync!.generateNextDocNumber(
        table: 'invoices',
        column: 'invoice_number',
        prefix: prefix,
      );
    }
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

    if (_centralSync != null) {
      final saved = await _centralSync!.saveInvoice(
        invoice.copyWith(
          createdAt: invoice.createdAt.isEmpty ? now : invoice.createdAt,
          updatedAt: now,
        ),
      );
      final invoiceId = saved.id!;
      await db.transaction((txn) async {
        await txn.insert(
          'invoices',
          saved.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'invoice_items',
          where: 'invoice_id = ?',
          whereArgs: [invoiceId],
        );
        for (final item in saved.items) {
          await txn.insert(
            'invoice_items',
            item.toMap(overrideInvoiceId: invoiceId),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        if (invoice.id == null && saved.payments.isNotEmpty) {
          for (final pay in saved.payments) {
            await txn.insert(
              'payments',
              pay.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      });
      return invoiceId;
    }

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
          await txn.insert('payments', {
            'invoice_id': invoiceId,
            'amount': invoice.receivedAmount,
            'payment_date': invoice.invoiceDate,
            'payment_mode': 'Initial Payment',
            'reference_note': 'Recorded with invoice',
            'created_at': now,
          });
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
        await txn.delete(
          'invoice_items',
          where: 'invoice_id = ?',
          whereArgs: [invoiceId],
        );
      }

      for (var i = 0; i < invoice.items.length; i++) {
        final item = invoice.items[i]
            .copyWith(id: null, invoiceId: invoiceId, sortOrder: i)
            .toMap(overrideInvoiceId: invoiceId);
        item.remove('id');
        await txn.insert('invoice_items', item);
      }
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

    if (_centralSync != null) {
      final currentInv = await getInvoiceById(invoiceId);
      if (currentInv == null) return;
      final res = await _centralSync!.addInvoicePayment(
        currentInvoice: currentInv,
        amount: amount,
        paymentDate: paymentDate,
        paymentMode: paymentMode,
        referenceNote: referenceNote,
      );
      await db.transaction((txn) async {
        await txn.insert(
          'payments',
          res.payment.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.update(
          'invoices',
          {
            'received_amount': res.receivedAmount,
            'balance_amount': res.balanceAmount,
            'payment_status': res.status.label,
            'updated_at': res.updatedAt,
          },
          where: 'id = ?',
          whereArgs: [invoiceId],
        );
      });
      return;
    }

    await db.transaction((txn) async {
      final rows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      if (rows.isEmpty) return;

      final current = Invoice.fromMap(rows.first);
      await txn.insert('payments', {
        'invoice_id': invoiceId,
        'amount': amount,
        'payment_date': paymentDate,
        'payment_mode': paymentMode,
        'reference_note': referenceNote,
        'created_at': now,
      });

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
    });
  }

  Future<void> deleteInvoicePayment({
    required int paymentId,
    required int invoiceId,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    if (_centralSync != null) {
      final currentInv = await getInvoiceById(invoiceId);
      if (currentInv == null) return;
      final res = await _centralSync!.deleteInvoicePayment(
        paymentId: paymentId,
        currentInvoice: currentInv,
      );
      await db.transaction((txn) async {
        await txn.delete('payments', where: 'id = ?', whereArgs: [paymentId]);
        await txn.update(
          'invoices',
          {
            'received_amount': res.receivedAmount,
            'balance_amount': res.balanceAmount,
            'payment_status': res.status.label,
            'updated_at': res.updatedAt,
          },
          where: 'id = ?',
          whereArgs: [invoiceId],
        );
      });
      return;
    }

    await db.transaction((txn) async {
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
    });
  }

  Future<void> deleteInvoice(int id) async {
    final db = await database;
    if (_centralSync != null) {
      await _centralSync!.deleteById('invoices', id);
    }
    await db.delete('invoices', where: 'id = ?', whereArgs: [id]);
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

  /// Wipes all cached business data & drafts when signing out (offline closed).
  Future<void> clearAllLocalData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in syncTableOrder.reversed) {
        await txn.delete(table);
      }
      await txn.delete('drafts');
    });
  }
}
