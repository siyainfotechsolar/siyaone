import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/owner_accounts.dart';
import '../../core/config/supabase_config.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/tax_calculator.dart';
import '../db/database_helper.dart';
import '../models/company_settings.dart';
import '../models/component_master.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/proposal.dart';

class CloudSyncSummary {
  final int customers;
  final int components;
  final int proposals;
  final int invoices;

  const CloudSyncSummary({
    this.customers = 0,
    this.components = 0,
    this.proposals = 0,
    this.invoices = 0,
  });

  int get totalRecords => customers + components + proposals + invoices;
}

class CloudSyncResult {
  final int totalRowsSynced;
  final DateTime timestamp;

  const CloudSyncResult({
    required this.totalRowsSynced,
    required this.timestamp,
  });
}

class _CloudTableSpec {
  final String table;
  final Map<String, String> localToCloudColumnMap;
  final Set<String> boolColumns;
  final Set<String> timestampColumns;

  const _CloudTableSpec({
    required this.table,
    this.localToCloudColumnMap = const {},
    this.boolColumns = const {},
    this.timestampColumns = const {},
  });
}

class SupabaseSyncService implements CentralSyncDelegate {
  SupabaseSyncService({
    SupabaseClient? client,
    DatabaseHelper? db,
  })  : _client = client ?? _safeDefaultClient(),
        _db = db ?? DatabaseHelper.instance;

  static const String lastSyncDraftKey = '__supabase_last_sync__';
  static const String companyMediaBucket = 'company_media';
  static const String cloudMediaPrefix = 'supabase://company_media/';

  final SupabaseClient? _client;
  final DatabaseHelper _db;

  static SupabaseClient? _safeDefaultClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static const List<_CloudTableSpec> _specs = [
    _CloudTableSpec(
      table: 'company_settings',
      timestampColumns: {'updated_at'},
    ),
    _CloudTableSpec(
      table: 'customers',
      localToCloudColumnMap: {'id': 'local_id'},
      timestampColumns: {'created_at', 'updated_at'},
    ),
    _CloudTableSpec(
      table: 'component_categories',
      localToCloudColumnMap: {'id': 'local_id'},
      boolColumns: {'is_active'},
      timestampColumns: {'created_at'},
    ),
    _CloudTableSpec(
      table: 'brands',
      localToCloudColumnMap: {'id': 'local_id'},
      boolColumns: {'is_active'},
      timestampColumns: {'created_at'},
    ),
    _CloudTableSpec(
      table: 'models',
      localToCloudColumnMap: {'id': 'local_id', 'brand_id': 'local_brand_id'},
      boolColumns: {'is_active'},
      timestampColumns: {'created_at'},
    ),
    _CloudTableSpec(
      table: 'specifications',
      localToCloudColumnMap: {'id': 'local_id'},
      boolColumns: {'is_active'},
      timestampColumns: {'created_at'},
    ),
    _CloudTableSpec(
      table: 'units',
      localToCloudColumnMap: {'id': 'local_id'},
      boolColumns: {'is_active'},
      timestampColumns: {'created_at'},
    ),
    _CloudTableSpec(
      table: 'components',
      localToCloudColumnMap: {
        'id': 'local_id',
        'category_id': 'local_category_id',
        'brand_id': 'local_brand_id',
        'model_id': 'local_model_id',
        'specification_id': 'local_specification_id',
        'unit_id': 'local_unit_id',
      },
      boolColumns: {'is_active'},
      timestampColumns: {'created_at', 'updated_at'},
    ),
    _CloudTableSpec(
      table: 'component_prices',
      localToCloudColumnMap: {
        'id': 'local_id',
        'component_id': 'local_component_id',
      },
      boolColumns: {'is_current'},
      timestampColumns: {'effective_from'},
    ),
    _CloudTableSpec(
      table: 'proposals',
      localToCloudColumnMap: {
        'id': 'local_id',
        'customer_id': 'local_customer_id',
      },
      boolColumns: {
        'gst_allocation_enabled',
        'discount_is_percent',
        'gst_enabled',
        'apply_round_off',
        'subsidy_enabled',
      },
      timestampColumns: {'created_at', 'updated_at'},
    ),
    _CloudTableSpec(
      table: 'proposal_items',
      localToCloudColumnMap: {
        'id': 'local_id',
        'proposal_id': 'local_proposal_id',
        'component_id': 'local_component_id',
      },
    ),
    _CloudTableSpec(
      table: 'invoices',
      localToCloudColumnMap: {
        'id': 'local_id',
        'customer_id': 'local_customer_id',
      },
      boolColumns: {'is_gst_invoice', 'apply_round_off'},
      timestampColumns: {'created_at', 'updated_at'},
    ),
    _CloudTableSpec(
      table: 'invoice_items',
      localToCloudColumnMap: {
        'id': 'local_id',
        'invoice_id': 'local_invoice_id',
        'component_id': 'local_component_id',
      },
    ),
    _CloudTableSpec(
      table: 'payments',
      localToCloudColumnMap: {
        'id': 'local_id',
        'invoice_id': 'local_invoice_id',
      },
      timestampColumns: {'created_at'},
    ),
  ];

  bool get isInitialized => _client != null && SupabaseConfig.isConfigured;

  User? get currentUser => _client?.auth.currentUser;

  OwnerAccount? get currentOwner =>
      OwnerAccounts.findByEmail(currentUser?.email);

  bool get isAllowedSession => currentUser != null && currentOwner != null;

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream<AuthState>.empty();

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw StateError('Central database client is not initialized.');
    }
    return client;
  }

  ({String userId, OwnerAccount owner}) _requireOwner() {
    final user = currentUser;
    final owner = currentOwner;
    if (user == null || owner == null) {
      throw StateError(
        'Only authorized owners (Vikas / Keval) can access the central database.',
      );
    }
    return (userId: user.id, owner: owner);
  }

  String _auditTag(OwnerAccount owner) => '${owner.name} (${owner.mobile})';

  Future<AuthResponse> signInWithOwnerMobile({
    required String mobile,
    required String password,
  }) async {
    final owner = OwnerAccounts.findByMobile(mobile);
    if (owner == null) {
      throw const AuthException(
        'Access restricted. Only owner mobile numbers (Vikas / Keval) are allowed.',
      );
    }
    final client = _requireClient();
    final response = await client.auth.signInWithPassword(
      email: owner.authEmail,
      password: password,
    );
    if (response.session != null) {
      await syncFromCentralDatabase();
    }
    return response;
  }

  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } finally {
      await _db.clearAllLocalData();
    }
  }

  Future<DateTime?> getLastSyncTime() async {
    final raw = await _db.loadDraft(lastSyncDraftKey);
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }

  Future<CloudSyncSummary> getCloudSummary() async {
    final client = _requireClient();
    _requireOwner();
    final counts = await Future.wait([
      client.from('customers').count(CountOption.exact),
      client.from('components').count(CountOption.exact),
      client.from('proposals').count(CountOption.exact),
      client.from('invoices').count(CountOption.exact),
    ]);
    return CloudSyncSummary(
      customers: counts[0],
      components: counts[1],
      proposals: counts[2],
      invoices: counts[3],
    );
  }

  /// Downloads the shared central database into the local SQLite mirror.
  /// Called automatically immediately after login and on manual refresh/sync.
  Future<CloudSyncResult> syncFromCentralDatabase() async {
    final client = _requireClient();
    _requireOwner();

    final snapshot = <String, List<Map<String, Object?>>>{};
    var totalRows = 0;

    for (final spec in _specs) {
      final orderColumn =
          spec.table == 'company_settings' ? 'singleton_id' : 'local_id';
      final response = await client
          .from(spec.table)
          .select()
          .order(orderColumn, ascending: true);

      final rows = (response as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (cloudRow) => mapCloudRowToLocal(
              table: spec.table,
              cloudRow: cloudRow,
            ),
          )
          .toList(growable: false);

      snapshot[spec.table] = rows;
      totalRows += rows.length;
    }

    final settingsRows = snapshot['company_settings'];
    if (settingsRows != null && settingsRows.isNotEmpty) {
      final row = settingsRows.first;
      final cloudLogo = (row['logo_path'] as String?) ?? '';
      final cloudSig = (row['signature_path'] as String?) ?? '';

      row['logo_path'] = await _resolveMediaForLocal(
        client: client,
        pathValue: cloudLogo,
        folder: 'logo',
      );
      row['signature_path'] = await _resolveMediaForLocal(
        client: client,
        pathValue: cloudSig,
        folder: 'signature',
      );
    }

    await _db.replaceAllFromCloudSnapshot(snapshot);
    final syncedAt = DateTime.now();
    await _db.saveDraft(lastSyncDraftKey, syncedAt.toIso8601String());
    return CloudSyncResult(totalRowsSynced: totalRows, timestamp: syncedAt);
  }

  Future<String> _uploadMediaIfLocal({
    required SupabaseClient client,
    required String pathValue,
    required String folder,
  }) async {
    final trimmed = pathValue.trim();
    if (trimmed.isEmpty ||
        trimmed == CompanySettings.noLogoSentinel ||
        trimmed.startsWith(cloudMediaPrefix)) {
      return trimmed;
    }
    final file = File(trimmed);
    if (!await file.exists()) {
      return trimmed;
    }
    final bytes = await file.readAsBytes();
    final fileName = p.basename(trimmed);
    final objectPath = '$folder/$fileName';
    final ext = p.extension(fileName).toLowerCase();
    final contentType = (ext == '.jpg' || ext == '.jpeg')
        ? 'image/jpeg'
        : 'image/png';

    await client.storage.from(companyMediaBucket).uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: contentType,
          ),
        );
    return '$cloudMediaPrefix$objectPath';
  }

  Future<String> _resolveMediaForLocal({
    required SupabaseClient client,
    required String pathValue,
    required String folder,
  }) async {
    final trimmed = pathValue.trim();
    if (trimmed.isEmpty || trimmed == CompanySettings.noLogoSentinel) {
      return trimmed;
    }
    if (!trimmed.startsWith(cloudMediaPrefix)) {
      // Legacy local-only path: if file still exists on this phone, keep it.
      return trimmed;
    }
    final objectPath = trimmed.substring(cloudMediaPrefix.length);
    final fileName = p.basename(objectPath);
    if (fileName.isEmpty) return '';

    final appDir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(appDir.path, 'company_media'));
    await mediaDir.create(recursive: true);
    final localFile = File(p.join(mediaDir.path, fileName));
    if (!await localFile.exists()) {
      try {
        final bytes =
            await client.storage.from(companyMediaBucket).download(objectPath);
        await localFile.writeAsBytes(bytes, flush: true);
      } catch (_) {
        return '';
      }
    }
    return localFile.path;
  }

  // ---------------------------------------------------------------------------
  // CentralSyncDelegate Implementation (Online Write-Through)
  // ---------------------------------------------------------------------------

  @override
  Future<void> saveCompanySettings(CompanySettings settings) async {
    final client = _requireClient();
    final auth = _requireOwner();

    final cloudLogoPath = await _uploadMediaIfLocal(
      client: client,
      pathValue: settings.logoPath,
      folder: 'logo',
    );
    final cloudSignaturePath = await _uploadMediaIfLocal(
      client: client,
      pathValue: settings.signaturePath,
      folder: 'signature',
    );

    final payload = mapLocalRowToCloud(
      table: 'company_settings',
      localRow: settings
          .copyWith(
            logoPath: cloudLogoPath,
            signaturePath: cloudSignaturePath,
          )
          .toMap(),
      userId: auth.userId,
    );
    payload['singleton_id'] = 1;
    payload['updated_by'] = _auditTag(auth.owner);
    await client
        .from('company_settings')
        .upsert(payload, onConflict: 'singleton_id');
    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
  }

  @override
  Future<MasterOption> upsertMasterOption({
    required String table,
    required String name,
    int? editId,
    int? brandId,
    int? sortOrder,
  }) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final trimmed = name.trim();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    if (editId == null) {
      final matches = await client
          .from(table)
          .select()
          .ilike('name', trimmed)
          .limit(5);
      final list = (matches as List<dynamic>).cast<Map<String, dynamic>>();
      Map<String, dynamic>? found;
      for (final row in list) {
        final rowName = ((row['name'] as String?) ?? '').trim().toLowerCase();
        if (rowName != trimmed.toLowerCase()) continue;
        if (table == 'models' && brandId != null) {
          final rowBrand = row['local_brand_id'] as int?;
          if (rowBrand == brandId || rowBrand == null) {
            found = row;
            break;
          }
        } else if (table == 'models' && brandId == null) {
          if (row['local_brand_id'] == null) {
            found = row;
            break;
          }
        } else {
          found = row;
          break;
        }
      }

      if (found != null) {
        final existingId = found['local_id'] as int;
        final updated = await client
            .from(table)
            .update({
              'name': trimmed,
              'is_active': true,
              if (table == 'models' && brandId != null)
                'local_brand_id': brandId,
              'updated_by': _auditTag(auth.owner),
            })
            .eq('local_id', existingId)
            .select()
            .single();
        return MasterOption.fromMap(
          mapCloudRowToLocal(table: table, cloudRow: updated),
          parentColumn: table == 'models' ? 'brand_id' : null,
        );
      }

      int nextSortOrder = sortOrder ?? 0;
      if (table == 'component_categories' && sortOrder == null) {
        final existingCats = await client
            .from(table)
            .select('sort_order')
            .order('sort_order', ascending: false)
            .limit(1);
        final rows =
            (existingCats as List<dynamic>).cast<Map<String, dynamic>>();
        final maxOrder =
            rows.isNotEmpty ? ((rows.first['sort_order'] as int?) ?? 0) : 0;
        nextSortOrder = maxOrder + 1;
      }

      final inserted = await client
          .from(table)
          .insert({
            'user_id': auth.userId,
            'name': trimmed,
            'is_active': true,
            'created_at': nowIso,
            'updated_by': _auditTag(auth.owner),
            if (table == 'component_categories') 'sort_order': nextSortOrder,
            if (table == 'models') 'local_brand_id': brandId,
          })
          .select()
          .single();

      return MasterOption.fromMap(
        mapCloudRowToLocal(table: table, cloudRow: inserted),
        parentColumn: table == 'models' ? 'brand_id' : null,
      );
    }

    final updated = await client
        .from(table)
        .update({
          'name': trimmed,
          if (table == 'models') 'local_brand_id': brandId,
          'updated_by': _auditTag(auth.owner),
        })
        .eq('local_id', editId)
        .select()
        .single();

    return MasterOption.fromMap(
      mapCloudRowToLocal(table: table, cloudRow: updated),
      parentColumn: table == 'models' ? 'brand_id' : null,
    );
  }

  @override
  Future<void> setActive(String table, int id, bool active) async {
    final client = _requireClient();
    final auth = _requireOwner();
    await client
        .from(table)
        .update({
          'is_active': active,
          'updated_by': _auditTag(auth.owner),
          if (table == 'components')
            'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('local_id', id);
  }

  @override
  Future<({int componentId, ComponentPriceHistory? priceEntry})> saveComponent(
    SolarComponent component, {
    required bool rateChanged,
    required String nowIso,
  }) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final normalizedNow = _normalizeTimestamp(nowIso, DateTime.now().toUtc().toIso8601String());

    final payload = mapLocalRowToCloud(
      table: 'components',
      localRow: component
          .copyWith(
            createdAt: component.createdAt.isEmpty ? normalizedNow : component.createdAt,
            updatedAt: normalizedNow,
          )
          .toMap(),
      userId: auth.userId,
      fallbackTimestamp: normalizedNow,
    );
    payload['updated_by'] = _auditTag(auth.owner);

    final int compId;
    if (component.id == null) {
      payload.remove('local_id');
      final inserted = await client
          .from('components')
          .insert(payload)
          .select()
          .single();
      compId = inserted['local_id'] as int;
    } else {
      compId = component.id!;
      await client
          .from('components')
          .update(payload)
          .eq('local_id', compId);
    }

    ComponentPriceHistory? priceEntry;
    if (rateChanged) {
      await client
          .from('component_prices')
          .update({'is_current': false, 'updated_by': _auditTag(auth.owner)})
          .eq('local_component_id', compId);

      final insertedPrice = await client
          .from('component_prices')
          .insert({
            'user_id': auth.userId,
            'local_component_id': compId,
            'purchase_rate': component.purchaseRate,
            'selling_rate': component.sellingRate,
            'gst_rate': component.gstRate,
            'effective_from': normalizedNow,
            'is_current': true,
            'updated_by': _auditTag(auth.owner),
          })
          .select()
          .single();

      priceEntry = ComponentPriceHistory.fromMap(
        mapCloudRowToLocal(table: 'component_prices', cloudRow: insertedPrice),
      );
    }

    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
    return (componentId: compId, priceEntry: priceEntry);
  }

  @override
  Future<Customer> saveCustomer(Customer customer) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final payload = mapLocalRowToCloud(
      table: 'customers',
      localRow: customer.toMap(),
      userId: auth.userId,
      fallbackTimestamp: nowIso,
    );
    payload['updated_by'] = _auditTag(auth.owner);

    final Map<String, dynamic> row;
    if (customer.id == null) {
      payload.remove('local_id');
      row = await client.from('customers').insert(payload).select().single();
    } else {
      row = await client
          .from('customers')
          .update(payload)
          .eq('local_id', customer.id!)
          .select()
          .single();
    }

    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
    return Customer.fromMap(mapCloudRowToLocal(table: 'customers', cloudRow: row));
  }

  @override
  Future<String> generateNextDocNumber({
    required String table,
    required String column,
    required String prefix,
  }) async {
    final client = _requireClient();
    _requireOwner();
    final response = await client
        .from(table)
        .select(column)
        .like(column, '$prefix%');
    final rows = (response as List<dynamic>).cast<Map<String, dynamic>>();
    var maxSeq = 0;
    for (final row in rows) {
      final numStr = (row[column] as String?) ?? '';
      if (numStr.startsWith(prefix)) {
        final parsed = int.tryParse(numStr.substring(prefix.length));
        if (parsed != null && parsed > maxSeq) {
          maxSeq = parsed;
        }
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  Future<String> _ensureUniqueCentralDocNumber({
    required String table,
    required String column,
    required String requestedNumber,
    required String defaultPrefix,
  }) async {
    final client = _requireClient();
    final trimmed = requestedNumber.trim();
    if (trimmed.isNotEmpty) {
      final existing = await client
          .from(table)
          .select('local_id')
          .eq(column, trimmed)
          .limit(1);
      if ((existing as List<dynamic>).isEmpty) {
        return trimmed;
      }
    }
    final prefix = '$defaultPrefix-${DateTime.now().year}-';
    return generateNextDocNumber(table: table, column: column, prefix: prefix);
  }

  @override
  Future<Proposal> saveProposal(Proposal proposal) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final numberToUse = proposal.id == null
        ? await _ensureUniqueCentralDocNumber(
            table: 'proposals',
            column: 'proposal_number',
            requestedNumber: proposal.proposalNumber,
            defaultPrefix: 'SS-PROP',
          )
        : proposal.proposalNumber;

    final prepared = proposal.copyWith(
      proposalNumber: numberToUse,
      createdAt: proposal.createdAt.isEmpty ? nowIso : proposal.createdAt,
      updatedAt: nowIso,
    );

    final payload = mapLocalRowToCloud(
      table: 'proposals',
      localRow: prepared.toMap(),
      userId: auth.userId,
      fallbackTimestamp: nowIso,
    );
    payload['updated_by'] = _auditTag(auth.owner);

    final Map<String, dynamic> savedHeader;
    if (proposal.id == null) {
      payload.remove('local_id');
      savedHeader =
          await client.from('proposals').insert(payload).select().single();
    } else {
      savedHeader = await client
          .from('proposals')
          .update(payload)
          .eq('local_id', proposal.id!)
          .select()
          .single();
      await client
          .from('proposal_items')
          .delete()
          .eq('local_proposal_id', proposal.id!);
    }

    final proposalId = savedHeader['local_id'] as int;
    final itemPayloads = <Map<String, dynamic>>[];
    for (var i = 0; i < proposal.items.length; i++) {
      final itemMap = proposal.items[i]
          .copyWith(id: null, proposalId: proposalId, sortOrder: i)
          .toMap(overrideProposalId: proposalId);
      itemMap.remove('id');
      final cloudItem = mapLocalRowToCloud(
        table: 'proposal_items',
        localRow: itemMap,
        userId: auth.userId,
      );
      cloudItem['updated_by'] = _auditTag(auth.owner);
      itemPayloads.add(cloudItem);
    }

    var savedItems = <ProposalItem>[];
    if (itemPayloads.isNotEmpty) {
      final insertedItems =
          await client.from('proposal_items').insert(itemPayloads).select();
      savedItems = (insertedItems as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (r) => ProposalItem.fromMap(
              mapCloudRowToLocal(table: 'proposal_items', cloudRow: r),
            ),
          )
          .toList();
    }

    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
    return Proposal.fromMap(
      mapCloudRowToLocal(table: 'proposals', cloudRow: savedHeader),
      items: savedItems,
    );
  }

  @override
  Future<Invoice> saveInvoice(Invoice invoice) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final numberToUse = invoice.id == null
        ? await _ensureUniqueCentralDocNumber(
            table: 'invoices',
            column: 'invoice_number',
            requestedNumber: invoice.invoiceNumber,
            defaultPrefix: 'SS-INV',
          )
        : invoice.invoiceNumber;

    final prepared = invoice.copyWith(
      invoiceNumber: numberToUse,
      createdAt: invoice.createdAt.isEmpty ? nowIso : invoice.createdAt,
      updatedAt: nowIso,
    );

    final payload = mapLocalRowToCloud(
      table: 'invoices',
      localRow: prepared.toMap(),
      userId: auth.userId,
      fallbackTimestamp: nowIso,
    );
    payload['updated_by'] = _auditTag(auth.owner);

    final Map<String, dynamic> savedHeader;
    if (invoice.id == null) {
      payload.remove('local_id');
      savedHeader =
          await client.from('invoices').insert(payload).select().single();
    } else {
      savedHeader = await client
          .from('invoices')
          .update(payload)
          .eq('local_id', invoice.id!)
          .select()
          .single();
      await client
          .from('invoice_items')
          .delete()
          .eq('local_invoice_id', invoice.id!);
    }

    final invoiceId = savedHeader['local_id'] as int;
    final itemPayloads = <Map<String, dynamic>>[];
    for (var i = 0; i < invoice.items.length; i++) {
      final itemMap = invoice.items[i]
          .copyWith(id: null, invoiceId: invoiceId, sortOrder: i)
          .toMap(overrideInvoiceId: invoiceId);
      itemMap.remove('id');
      final cloudItem = mapLocalRowToCloud(
        table: 'invoice_items',
        localRow: itemMap,
        userId: auth.userId,
      );
      cloudItem['updated_by'] = _auditTag(auth.owner);
      itemPayloads.add(cloudItem);
    }

    var savedItems = <InvoiceItem>[];
    if (itemPayloads.isNotEmpty) {
      final insertedItems =
          await client.from('invoice_items').insert(itemPayloads).select();
      savedItems = (insertedItems as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (r) => InvoiceItem.fromMap(
              mapCloudRowToLocal(table: 'invoice_items', cloudRow: r),
            ),
          )
          .toList();
    }

    var savedPayments = invoice.payments;
    if (invoice.id == null && invoice.receivedAmount > 0) {
      final insertedPayment = await client
          .from('payments')
          .insert({
            'user_id': auth.userId,
            'local_invoice_id': invoiceId,
            'amount': invoice.receivedAmount,
            'payment_date': invoice.invoiceDate,
            'payment_mode': 'Initial Payment',
            'reference_note': 'Recorded with invoice',
            'created_at': nowIso,
            'updated_by': _auditTag(auth.owner),
          })
          .select()
          .single();
      savedPayments = [
        PaymentRecord.fromMap(
          mapCloudRowToLocal(table: 'payments', cloudRow: insertedPayment),
        ),
      ];
    }

    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
    return Invoice.fromMap(
      mapCloudRowToLocal(table: 'invoices', cloudRow: savedHeader),
      items: savedItems,
      payments: savedPayments,
    );
  }

  @override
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
  }) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final invoiceId = currentInvoice.id!;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final insertedPayment = await client
        .from('payments')
        .insert({
          'user_id': auth.userId,
          'local_invoice_id': invoiceId,
          'amount': amount,
          'payment_date': paymentDate,
          'payment_mode': paymentMode,
          'reference_note': referenceNote,
          'created_at': nowIso,
          'updated_by': _auditTag(auth.owner),
        })
        .select()
        .single();

    final summary = await _recalculateCentralInvoicePayments(
      invoiceId: invoiceId,
      grandTotal: currentInvoice.grandTotal,
      updatedBy: _auditTag(auth.owner),
      nowIso: nowIso,
    );

    return (
      payment: PaymentRecord.fromMap(
        mapCloudRowToLocal(table: 'payments', cloudRow: insertedPayment),
      ),
      receivedAmount: summary.receivedAmount,
      balanceAmount: summary.balanceAmount,
      status: summary.status,
      updatedAt: nowIso,
    );
  }

  @override
  Future<
      ({
        double receivedAmount,
        double balanceAmount,
        PaymentStatus status,
        String updatedAt,
      })> deleteInvoicePayment({
    required int paymentId,
    required Invoice currentInvoice,
  }) async {
    final client = _requireClient();
    final auth = _requireOwner();
    final invoiceId = currentInvoice.id!;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await client.from('payments').delete().eq('local_id', paymentId);
    final summary = await _recalculateCentralInvoicePayments(
      invoiceId: invoiceId,
      grandTotal: currentInvoice.grandTotal,
      updatedBy: _auditTag(auth.owner),
      nowIso: nowIso,
    );

    return (
      receivedAmount: summary.receivedAmount,
      balanceAmount: summary.balanceAmount,
      status: summary.status,
      updatedAt: nowIso,
    );
  }

  Future<
      ({
        double receivedAmount,
        double balanceAmount,
        PaymentStatus status,
      })> _recalculateCentralInvoicePayments({
    required int invoiceId,
    required double grandTotal,
    required String updatedBy,
    required String nowIso,
  }) async {
    final client = _requireClient();
    final paymentRows = await client
        .from('payments')
        .select('amount')
        .eq('local_invoice_id', invoiceId);
    final totalPaid = (paymentRows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .fold<double>(
          0,
          (sum, row) => sum + ((row['amount'] as num?) ?? 0).toDouble(),
        );
    final newReceived = AppFormatters.round2(totalPaid);
    final newBalance = AppFormatters.round2(
      (grandTotal - newReceived).clamp(0.0, double.infinity),
    );
    final newStatus = newBalance <= 0.009
        ? PaymentStatus.paid
        : (newReceived > 0.009 ? PaymentStatus.partial : PaymentStatus.unpaid);

    await client
        .from('invoices')
        .update({
          'received_amount': newReceived,
          'balance_amount': newBalance,
          'payment_status': newStatus.label,
          'updated_at': nowIso,
          'updated_by': updatedBy,
        })
        .eq('local_id', invoiceId);

    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
    return (
      receivedAmount: newReceived,
      balanceAmount: newBalance,
      status: newStatus,
    );
  }

  @override
  Future<void> deleteById(String table, int id) async {
    final client = _requireClient();
    _requireOwner();
    await client.from(table).delete().eq('local_id', id);
    await _db.saveDraft(lastSyncDraftKey, DateTime.now().toIso8601String());
  }

  // ---------------------------------------------------------------------------
  // Row Mappers
  // ---------------------------------------------------------------------------

  static _CloudTableSpec _specFor(String table) =>
      _specs.firstWhere((s) => s.table == table);

  /// Converts a local SQLite row into a Central Postgres row payload.
  static Map<String, dynamic> mapLocalRowToCloud({
    required String table,
    required Map<String, Object?> localRow,
    required String userId,
    String? fallbackTimestamp,
  }) {
    final spec = _specFor(table);
    final nowIso = fallbackTimestamp ?? DateTime.now().toUtc().toIso8601String();
    final out = <String, dynamic>{'user_id': userId};
    if (table == 'company_settings') {
      out['singleton_id'] = 1;
    }

    for (final entry in localRow.entries) {
      final key = entry.key;
      final value = entry.value;

      if (table == 'company_settings' && key == 'id') {
        continue;
      }

      final cloudKey = spec.localToCloudColumnMap[key] ?? key;

      if (spec.boolColumns.contains(key)) {
        out[cloudKey] = value == true || value == 1;
      } else if (spec.timestampColumns.contains(key)) {
        out[cloudKey] = _normalizeTimestamp(value, nowIso);
      } else {
        out[cloudKey] = value;
      }
    }
    return out;
  }

  /// Converts a Central Postgres row back into a local SQLite row map.
  static Map<String, Object?> mapCloudRowToLocal({
    required String table,
    required Map<String, dynamic> cloudRow,
  }) {
    final spec = _specFor(table);
    final cloudToLocal = <String, String>{
      for (final e in spec.localToCloudColumnMap.entries) e.value: e.key,
    };

    final out = <String, Object?>{};
    if (table == 'company_settings') {
      out['id'] = 1;
    }

    for (final entry in cloudRow.entries) {
      final cloudKey = entry.key;
      if (cloudKey == 'id' ||
          cloudKey == 'user_id' ||
          cloudKey == 'singleton_id' ||
          cloudKey == 'updated_by') {
        continue;
      }

      final localKey = cloudToLocal[cloudKey] ?? cloudKey;
      final value = entry.value;

      if (spec.boolColumns.contains(localKey)) {
        out[localKey] = (value == true || value == 1) ? 1 : 0;
      } else {
        out[localKey] = value;
      }
    }
    return out;
  }

  static String _normalizeTimestamp(Object? raw, String fallbackIso) {
    if (raw is String && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed.toUtc().toIso8601String();
    }
    return fallbackIso;
  }
}
