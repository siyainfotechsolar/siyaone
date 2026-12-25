import 'package:flutter/foundation.dart';

import '../data/db/database_helper.dart';
import '../data/models/company_settings.dart';
import '../data/services/offline_sync_engine.dart';

class AppState extends ChangeNotifier {
  AppState({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  CompanySettings _settings = CompanySettings.defaults();
  DashboardStats _stats = const DashboardStats();
  bool _loading = true;
  bool _syncing = false;

  CompanySettings get settings => _settings;
  DashboardStats get stats => _stats;
  bool get isLoading => _loading;
  bool get isSyncing => _syncing;

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();
    await refresh();
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (kIsWeb) return;
    _settings = await _db.getCompanySettings();
    _stats = await _db.getDashboardStats();
    notifyListeners();
  }

  Future<void> switchVendorAndSync({
    required String vendorId,
    required OfflineSyncEngine syncEngine,
  }) async {
    if (kIsWeb) return;
    await _db.switchVendorDatabase(vendorId);
    await refresh();
    await syncNow(syncEngine: syncEngine);
  }

  Future<SyncStatusSnapshot> syncNow({
    required OfflineSyncEngine syncEngine,
  }) async {
    if (_syncing || kIsWeb) return syncEngine.status.value;
    final vendorId = _db.activeVendorId;
    if (vendorId.isEmpty) return syncEngine.status.value;

    _syncing = true;
    notifyListeners();
    try {
      final result = await syncEngine.syncNow(vendorId: vendorId);
      await refresh();
      return result;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }
}
