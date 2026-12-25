import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/services/supabase_sync_service.dart';
import '../../widgets/section_header.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final _syncService = SupabaseSyncService();

  StreamSubscription<AuthState>? _authSub;
  CloudSyncSummary? _cloudSummary;
  DateTime? _lastSyncAt;
  String? _cloudError;
  bool _cloudLoading = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadCloudState();
    _authSub = _syncService.authStateChanges.listen((_) {
      if (!mounted) return;
      _loadCloudState();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _loadCloudState() async {
    final lastSync = await _syncService.getLastSyncTime();
    if (!mounted) return;
    setState(() {
      _lastSyncAt = lastSync;
      _cloudError = null;
    });

    if (!_syncService.isAllowedSession) {
      if (!mounted) return;
      setState(() {
        _cloudSummary = null;
        _cloudLoading = false;
      });
      return;
    }

    setState(() => _cloudLoading = true);
    try {
      final summary = await _syncService.getCloudSummary();
      if (!mounted) return;
      setState(() {
        _cloudSummary = summary;
        _cloudLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cloudError = 'Could not reach Central Database (check internet).';
        _cloudLoading = false;
      });
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppColors.dangerRed : AppColors.secondaryGreen,
      ),
    );
  }

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      await widget.appState.syncFromCentralAndRefresh(_syncService);
      await _loadCloudState();
      _showSnack('Synced with Central Database.');
    } catch (e) {
      _showSnack('Central sync failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _syncService.signOut();
    } catch (e) {
      _showSnack('Sign-out failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = _syncService.currentOwner;
    final summary = _cloudSummary;

    return Scaffold(
      appBar: AppBar(title: const Text('Central Database Sync')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Central Database Status',
            subtitle:
                'Shared live database for Vikas (8000094676) & Keval (9558385505)',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.cloud_done_rounded,
                        color: AppColors.secondaryGreen,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              owner != null
                                  ? '${owner.name} • ${owner.mobile}'
                                  : 'Not signed in',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            Text(
                              _lastSyncAt != null
                                  ? 'Last synced: ${AppFormatters.dateDisplay(_lastSyncAt!)}'
                                  : 'Synced on login',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryGreenLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Offline mode is disabled. Every create, update & delete automatically saves to the Central Database.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_cloudLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: LinearProgressIndicator(),
                    )
                  else if (_cloudError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _cloudError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.warningAmber,
                        ),
                      ),
                    )
                  else if (summary != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _CloudStatChip(
                            label: 'Customers',
                            count: summary.customers,
                          ),
                          _CloudStatChip(
                            label: 'Components',
                            count: summary.components,
                          ),
                          _CloudStatChip(
                            label: 'Proposals',
                            count: summary.proposals,
                          ),
                          _CloudStatChip(
                            label: 'Invoices',
                            count: summary.invoices,
                          ),
                        ],
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: _busy ? null : _syncNow,
                    icon: const Icon(Icons.sync_rounded),
                    label: const Text('Sync Central Database Now'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _signOut,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign Out & Clear Device Cache'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudStatChip extends StatelessWidget {
  const _CloudStatChip({
    required this.label,
    required this.count,
  });

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primaryDarkBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label: $count',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.primaryDarkBlue,
        ),
      ),
    );
  }
}
