import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../db/database_helper.dart';
import '../models/company_settings.dart';

enum SyncVisualState { synced, pending, syncing, failed }

class SyncStatusSnapshot {
  final SyncVisualState state;
  final int pendingCount;
  final int failedCount;
  final int lastPulledCount;
  final int lastPushedCount;
  final int lastConflictCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  const SyncStatusSnapshot({
    this.state = SyncVisualState.synced,
    this.pendingCount = 0,
    this.failedCount = 0,
    this.lastPulledCount = 0,
    this.lastPushedCount = 0,
    this.lastConflictCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  String get label {
    switch (state) {
      case SyncVisualState.syncing:
        return 'Syncing...';
      case SyncVisualState.failed:
        return 'Sync Failed ($failedCount)';
      case SyncVisualState.pending:
        return 'Pending ($pendingCount)';
      case SyncVisualState.synced:
        return 'Synced';
    }
  }
}

class _SyncTableConfig {
  final String table;
  final Map<String, String> fkLocalColToParentTable;
  final Set<String> boolCols;
  final Set<String> timestampCols;
  final Set<String> omitCols;

  const _SyncTableConfig({
    required this.table,
    this.fkLocalColToParentTable = const {},
    this.boolCols = const {},
    this.timestampCols = const {},
    this.omitCols = const {},
  });
}

class OfflineSyncEngine {
  OfflineSyncEngine({
    SupabaseClient? client,
    DatabaseHelper? db,
  })  : _client = client ?? _safeClient(),
        _db = db ?? DatabaseHelper.instance;

  static const String vendorMediaBucket = 'vendor_media';
  static const String cloudMediaPrefix = 'supabase://vendor_media/';

  final SupabaseClient? _client;
  final DatabaseHelper _db;
  final ValueNotifier<SyncStatusSnapshot> status =
      ValueNotifier(const SyncStatusSnapshot());

  Timer? _debounceTimer;
  bool _syncInFlight = false;

  static SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static const List<_SyncTableConfig> _tableConfigs = [
    _SyncTableConfig(
      table: 'component_categories',
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'brands',
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'models',
      fkLocalColToParentTable: {'brand_id': 'brands'},
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'specifications',
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'units',
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'components',
      fkLocalColToParentTable: {
        'category_id': 'component_categories',
        'brand_id': 'brands',
        'model_id': 'models',
        'specification_id': 'specifications',
        'unit_id': 'units',
      },
      boolCols: {'is_active'},
      timestampCols: {'created_at', 'updated_at'},
      omitCols: {
        'category_name',
        'brand_name',
        'model_name',
        'specification_name',
        'unit_name',
      },
    ),
    _SyncTableConfig(
      table: 'component_prices',
      fkLocalColToParentTable: {'component_id': 'components'},
      boolCols: {'is_current'},
      timestampCols: {'effective_from', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'customers',
      timestampCols: {'created_at', 'updated_at'},
      omitCols: {'village_city'},
    ),
    _SyncTableConfig(
      table: 'customer_sites',
      fkLocalColToParentTable: {'customer_id': 'customers'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'proposals',
      fkLocalColToParentTable: {
        'customer_id': 'customers',
        'site_id': 'customer_sites',
        'copied_from_proposal_id': 'proposals',
      },
      boolCols: {
        'gst_allocation_enabled',
        'discount_is_percent',
        'gst_enabled',
        'apply_round_off',
        'subsidy_enabled',
      },
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'proposal_items',
      fkLocalColToParentTable: {
        'proposal_id': 'proposals',
        'component_id': 'components',
      },
      timestampCols: {'updated_at'},
    ),
    _SyncTableConfig(
      table: 'invoices',
      fkLocalColToParentTable: {
        'customer_id': 'customers',
        'site_id': 'customer_sites',
      },
      boolCols: {'is_gst_invoice', 'apply_round_off'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'invoice_items',
      fkLocalColToParentTable: {
        'invoice_id': 'invoices',
        'component_id': 'components',
      },
      timestampCols: {'updated_at'},
    ),
    _SyncTableConfig(
      table: 'site_payments',
      fkLocalColToParentTable: {
        'customer_id': 'customers',
        'site_id': 'customer_sites',
        'invoice_id': 'invoices',
      },
      boolCols: {'is_confirmed'},
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'suppliers',
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'site_expenses',
      fkLocalColToParentTable: {
        'site_id': 'customer_sites',
        'supplier_id': 'suppliers',
      },
      timestampCols: {'created_at', 'updated_at'},
    ),
    _SyncTableConfig(
      table: 'supplier_transactions',
      fkLocalColToParentTable: {
        'supplier_id': 'suppliers',
        'site_id': 'customer_sites',
      },
      timestampCols: {'created_at', 'updated_at'},
    ),
  ];

  void scheduleBackgroundSync(String vendorId) {
    if (kIsWeb || vendorId.trim().isEmpty) return;
    _refreshQueueCounts(vendorId);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      syncNow(vendorId: vendorId);
    });
  }

  Future<void> _refreshQueueCounts(String vendorId) async {
    if (kIsWeb || vendorId.trim().isEmpty) return;
    final counts = await _db.getSyncQueueCounts(vendorId);
    final nextState = counts.failed > 0
        ? SyncVisualState.failed
        : (counts.pending > 0
            ? SyncVisualState.pending
            : SyncVisualState.synced);
    status.value = SyncStatusSnapshot(
      state: _syncInFlight ? SyncVisualState.syncing : nextState,
      pendingCount: counts.pending,
      failedCount: counts.failed,
      lastPulledCount: status.value.lastPulledCount,
      lastPushedCount: status.value.lastPushedCount,
      lastConflictCount: status.value.lastConflictCount,
      lastSyncedAt: status.value.lastSyncedAt,
      lastError: status.value.lastError,
    );
  }

  Future<SyncStatusSnapshot> syncNow({required String vendorId}) async {
    if (kIsWeb || vendorId.trim().isEmpty || _client == null) {
      return status.value;
    }
    if (_syncInFlight) return status.value;
    _syncInFlight = true;

    final initialCounts = await _db.getSyncQueueCounts(vendorId);
    status.value = SyncStatusSnapshot(
      state: SyncVisualState.syncing,
      pendingCount: initialCounts.pending,
      failedCount: initialCounts.failed,
      lastSyncedAt: status.value.lastSyncedAt,
    );

    var pushed = 0;
    var pulled = 0;
    var conflicts = 0;
    String? latestError;

    try {
      // 1. Push pending & failed items in dependency order
      final queueItems = await _db.getSyncQueueItems(vendorId);
      final orderMap = <String, int>{
        'company_settings': 0,
        for (var i = 0; i < _tableConfigs.length; i++) _tableConfigs[i].table: i + 1,
      };
      queueItems.sort((a, b) {
        final oa = orderMap[a['table_name']] ?? 999;
        final ob = orderMap[b['table_name']] ?? 999;
        if (oa != ob) return oa.compareTo(ob);
        return ((a['id'] as int?) ?? 0).compareTo((b['id'] as int?) ?? 0);
      });

      for (final q in queueItems) {
        final queueId = q['id'] as int;
        final table = q['table_name'] as String;
        final syncId = q['record_sync_id'] as String;
        final operation = (q['operation'] as String?) ?? 'upsert';

        try {
          if (table == 'company_settings') {
            await _pushCompanySettings(vendorId);
            await _db.markSyncItemSynced(
              queueId: queueId,
              table: table,
              syncId: syncId,
              isDelete: false,
            );
            pushed++;
            continue;
          }

          if (operation == 'delete') {
            await _client
                .from(table)
                .update({
                  'deleted_at': DateTime.now().toUtc().toIso8601String(),
                })
                .eq('id', syncId)
                .eq('vendor_id', vendorId);
            await _db.markSyncItemSynced(
              queueId: queueId,
              table: table,
              syncId: syncId,
              isDelete: true,
            );
            pushed++;
            continue;
          }

          final localRow = await _db.getLocalRowBySyncId(table, syncId);
          if (localRow == null) {
            await _db.markSyncItemSynced(
              queueId: queueId,
              table: table,
              syncId: syncId,
              isDelete: true,
            );
            continue;
          }

          final cfg = _tableConfigs.where((c) => c.table == table).firstOrNull;
          if (cfg == null) {
            await _db.markSyncItemSynced(
              queueId: queueId,
              table: table,
              syncId: syncId,
              isDelete: false,
            );
            continue;
          }

          // Conflict detection: compare server updated_at vs local updated_at
          final existingServer = await _client
              .from(table)
              .select('updated_at')
              .eq('id', syncId)
              .maybeSingle();
          if (existingServer != null) {
            final serverDt = DateTime.tryParse(
              (existingServer['updated_at'] as String?) ?? '',
            );
            final localDt = DateTime.tryParse(
              (localRow['updated_at'] as String?) ?? '',
            );
            if (serverDt != null &&
                localDt != null &&
                serverDt.isAfter(localDt.toUtc().add(const Duration(seconds: 2)))) {
              conflicts++;
            }
          }

          final payload = await _buildCloudPayload(
            cfg: cfg,
            localRow: localRow,
            vendorId: vendorId,
          );
          await _client.from(table).upsert(payload, onConflict: 'id');
          await _db.markSyncItemSynced(
            queueId: queueId,
            table: table,
            syncId: syncId,
            isDelete: false,
          );
          pushed++;
        } catch (e) {
          latestError = '$e';
          await _db.markSyncItemFailed(
            queueId: queueId,
            table: table,
            syncId: syncId,
            error: '$e',
          );
        }
      }

      // 2. Pull cloud updates for this Sub Vendor
      pulled += await _pullVendorProfileToLocal(vendorId);

      final lastPullKey = '__sync_last_pull_${vendorId}__';
      final lastPullRaw = await _db.loadDraft(lastPullKey);
      for (final cfg in _tableConfigs) {
        var query = _client
            .from(cfg.table)
            .select()
            .eq('vendor_id', vendorId);
        if (lastPullRaw != null && lastPullRaw.trim().isNotEmpty) {
          query = query.gte('updated_at', lastPullRaw.trim());
        }
        final rows = (await query.order('updated_at', ascending: true))
            as List<dynamic>;
        for (final raw in rows.cast<Map<String, dynamic>>()) {
          final syncId = (raw['id'] as String?) ?? '';
          if (syncId.isEmpty) continue;
          final isDeleted = raw['deleted_at'] != null;
          final localRow = await _buildLocalPayload(
            cfg: cfg,
            cloudRow: raw,
            vendorId: vendorId,
          );
          final applied = await _db.applyPulledCloudRow(
            table: cfg.table,
            syncId: syncId,
            localRow: localRow,
            isDeleted: isDeleted,
          );
          if (applied) pulled++;
        }
      }

      await _db.saveDraft(
        lastPullKey,
        DateTime.now().toUtc().toIso8601String(),
      );
    } catch (e) {
      latestError = '$e';
    } finally {
      _syncInFlight = false;
    }

    final counts = await _db.getSyncQueueCounts(vendorId);
    final finalState = counts.failed > 0
        ? SyncVisualState.failed
        : (counts.pending > 0
            ? SyncVisualState.pending
            : SyncVisualState.synced);

    final snapshot = SyncStatusSnapshot(
      state: finalState,
      pendingCount: counts.pending,
      failedCount: counts.failed,
      lastPulledCount: pulled,
      lastPushedCount: pushed,
      lastConflictCount: conflicts,
      lastSyncedAt: latestError == null ? DateTime.now() : status.value.lastSyncedAt,
      lastError: latestError,
    );
    status.value = snapshot;
    return snapshot;
  }

  Future<void> _pushCompanySettings(String vendorId) async {
    final settings = await _db.getCompanySettings();
    final logoUrl = await _uploadMediaIfLocal(
      vendorId: vendorId,
      pathValue: settings.logoPath,
      folder: 'logo',
    );
    final sigUrl = await _uploadMediaIfLocal(
      vendorId: vendorId,
      pathValue: settings.signaturePath,
      folder: 'signature',
    );

    await _client!.from('vendor_profiles').update({
      'business_name': settings.companyName,
      'tagline': settings.tagline,
      'address': settings.address,
      'mobile': settings.mobile,
      'whatsapp_number': settings.whatsappNumber,
      'email': settings.email,
      'gstin': settings.gstNumber,
      'pan': settings.panNumber,
      'bank_name': settings.bankName,
      'account_number': settings.accountNumber,
      'ifsc_code': settings.ifscCode,
      'upi_id': settings.upiId,
      'authorized_person_name': settings.authorizedPersonName,
      'logo_url': logoUrl,
      'signature_url': sigUrl,
      'proposal_terms': settings.termsAndConditions,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('vendor_id', vendorId);
  }

  Future<int> _pullVendorProfileToLocal(String vendorId) async {
    final row = await _client!
        .from('vendor_profiles')
        .select()
        .eq('vendor_id', vendorId)
        .maybeSingle();
    if (row == null) return 0;

    final localLogo = await _resolveMediaForLocal(
      pathValue: (row['logo_url'] as String?) ?? '',
    );
    final localSig = await _resolveMediaForLocal(
      pathValue: (row['signature_url'] as String?) ?? '',
    );

    final localRow = <String, Object?>{
      'id': 1,
      'vendor_id': vendorId,
      'company_name': (row['business_name'] as String?) ?? 'My Solar Business',
      'tagline': (row['tagline'] as String?) ?? CompanySettings.defaultTagline,
      'logo_path': localLogo,
      'address': (row['address'] as String?) ?? '',
      'mobile': (row['mobile'] as String?) ?? '',
      'whatsapp_number': (row['whatsapp_number'] as String?) ?? '',
      'email': (row['email'] as String?) ?? '',
      'gst_number': (row['gstin'] as String?) ?? '',
      'pan_number': (row['pan'] as String?) ?? '',
      'bank_name': (row['bank_name'] as String?) ?? '',
      'account_number': (row['account_number'] as String?) ?? '',
      'ifsc_code': (row['ifsc_code'] as String?) ?? '',
      'upi_id': (row['upi_id'] as String?) ?? '',
      'authorized_person_name': (row['authorized_person_name'] as String?) ?? '',
      'signature_path': localSig,
      'terms_and_conditions': (row['proposal_terms'] as String?) ?? '',
      'updated_at': (row['updated_at'] as String?) ?? DateTime.now().toIso8601String(),
    };

    final applied = await _db.applyPulledCloudRow(
      table: 'company_settings',
      syncId: vendorId,
      localRow: localRow,
    );
    return applied ? 1 : 0;
  }

  Future<String> _uploadMediaIfLocal({
    required String vendorId,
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
    if (!await file.exists()) return trimmed;

    final bytes = await file.readAsBytes();
    final fileName = p.basename(trimmed);
    final objectPath = '$vendorId/$folder/$fileName';
    final ext = p.extension(fileName).toLowerCase();
    final contentType =
        (ext == '.jpg' || ext == '.jpeg') ? 'image/jpeg' : 'image/png';

    await _client!.storage.from(vendorMediaBucket).uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    return '$cloudMediaPrefix$objectPath';
  }

  Future<String> _resolveMediaForLocal({required String pathValue}) async {
    final trimmed = pathValue.trim();
    if (trimmed.isEmpty || trimmed == CompanySettings.noLogoSentinel) {
      return trimmed;
    }
    if (!trimmed.startsWith(cloudMediaPrefix)) return trimmed;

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
            await _client!.storage.from(vendorMediaBucket).download(objectPath);
        await localFile.writeAsBytes(bytes, flush: true);
      } catch (_) {
        return '';
      }
    }
    return localFile.path;
  }

  Future<Map<String, dynamic>> _buildCloudPayload({
    required _SyncTableConfig cfg,
    required Map<String, Object?> localRow,
    required String vendorId,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final out = <String, dynamic>{
      'id': localRow['sync_id'],
      'vendor_id': vendorId,
    };

    for (final entry in localRow.entries) {
      final k = entry.key;
      final v = entry.value;
      if (k == 'id' ||
          k == 'sync_id' ||
          k == 'sync_status' ||
          k == 'deleted_at' ||
          cfg.omitCols.contains(k)) {
        continue;
      }

      if (cfg.fkLocalColToParentTable.containsKey(k)) {
        final parentTable = cfg.fkLocalColToParentTable[k]!;
        final parentUuid = await _db.getSyncIdForLocalId(
          parentTable,
          v as int?,
        );
        out[k] = parentUuid;
        continue;
      }

      if (cfg.boolCols.contains(k)) {
        out[k] = v == true || v == 1;
      } else if (cfg.timestampCols.contains(k)) {
        out[k] = _normalizeTimestamp(v, nowIso);
      } else {
        out[k] = v;
      }
    }
    return out;
  }

  Future<Map<String, Object?>> _buildLocalPayload({
    required _SyncTableConfig cfg,
    required Map<String, dynamic> cloudRow,
    required String vendorId,
  }) async {
    final out = <String, Object?>{'vendor_id': vendorId};

    for (final entry in cloudRow.entries) {
      final k = entry.key;
      if (k == 'id' || k == 'vendor_id') continue;
      final v = entry.value;

      if (cfg.fkLocalColToParentTable.containsKey(k)) {
        final parentTable = cfg.fkLocalColToParentTable[k]!;
        final localFkId = await _db.getLocalIdForSyncId(
          parentTable,
          v as String?,
        );
        out[k] = localFkId;
        continue;
      }

      if (cfg.boolCols.contains(k)) {
        out[k] = (v == true || v == 1) ? 1 : 0;
      } else if (k == 'deleted_at') {
        out[k] = (v as String?) ?? '';
      } else {
        out[k] = v;
      }
    }
    if (cfg.table == 'customers') {
      out['village_city'] = (out['village'] as String?) ?? '';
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

  void dispose() {
    _debounceTimer?.cancel();
    status.dispose();
  }
}
