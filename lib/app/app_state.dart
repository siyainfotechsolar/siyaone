import 'package:flutter/foundation.dart';

import '../data/db/database_helper.dart';
import '../data/models/company_settings.dart';
import '../data/services/supabase_sync_service.dart';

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
    _settings = await _db.getCompanySettings();
    _stats = await _db.getDashboardStats();
    notifyListeners();
  }

  /// Syncs full Central Database from Supabase and refreshes UI state.
  Future<void> syncFromCentralAndRefresh(SupabaseSyncService syncService) async {
    if (_syncing) return;
    _syncing = true;
    notifyListeners();
    try {
      await syncService.syncFromCentralDatabase();
      await refresh();
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }
}
