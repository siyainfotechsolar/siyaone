import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/services/backup_service.dart';
import '../../../data/services/offline_sync_engine.dart';
import '../../widgets/section_header.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({
    super.key,
    required this.appState,
    this.syncEngine,
  });

  final AppState appState;
  final OfflineSyncEngine? syncEngine;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final _backupService = BackupService();
  late final OfflineSyncEngine _syncEngine;
  List<FileSystemEntity> _backups = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _syncEngine = widget.syncEngine ?? OfflineSyncEngine();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    if (kIsWeb) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final dir = await getApplicationDocumentsDirectory();
    final backupsDir = Directory(p.join(dir.path, 'backups'));
    final list = await backupsDir.exists()
        ? backupsDir
            .listSync()
            .where((f) => f.path.endsWith('.db'))
            .toList()
        : <FileSystemEntity>[];
    list.sort((a, b) => b.path.compareTo(a.path));
    if (!mounted) return;
    setState(() {
      _backups = list;
      _loading = false;
    });
  }

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      final res = await widget.appState.syncNow(syncEngine: _syncEngine);
      if (!mounted) return;
      final isFailed = res.state == SyncVisualState.failed;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFailed
                ? 'Sync finished with ${res.failedCount} failed record(s): ${res.lastError ?? ''}'
                : 'Synced (${res.lastPushedCount} uploaded, ${res.lastPulledCount} downloaded)',
          ),
          backgroundColor:
              isFailed ? AppColors.warningAmber : AppColors.secondaryGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sync error: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retryFailed() async {
    final vendorId = DatabaseHelper.instance.activeVendorId;
    if (vendorId.isEmpty) return;
    await DatabaseHelper.instance.retryFailedSyncItems(vendorId);
    await _syncNow();
  }

  Future<void> _createBackup({bool share = false}) async {
    setState(() => _busy = true);
    try {
      final file = share
          ? await _backupService.exportAndShareBackup()
          : await _backupService.createLocalBackup();
      await _loadBackups();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup created: ${p.basename(file.path)}'),
          backgroundColor: AppColors.secondaryGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup failed: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromFile(String filePath) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Database Backup?'),
        content: Text(
          'This will restore local SQLite data from:\n\n${p.basename(filePath)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await _backupService.restoreBackup(filePath);
      await widget.appState.refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Database restored successfully.'),
          backgroundColor: AppColors.secondaryGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restore failed: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAndRestore() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    final path = picked?.path;
    if (path != null && mounted) {
      await _restoreFromFile(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sync & Backup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Cloud Synchronization (Supabase)',
            subtitle: 'Offline edits queue automatically and sync when online',
          ),
          ValueListenableBuilder<SyncStatusSnapshot>(
            valueListenable: _syncEngine.status,
            builder: (context, snap, _) {
              final Color statusColor;
              switch (snap.state) {
                case SyncVisualState.synced:
                  statusColor = AppColors.secondaryGreen;
                case SyncVisualState.pending:
                case SyncVisualState.syncing:
                  statusColor = AppColors.warningAmber;
                case SyncVisualState.failed:
                  statusColor = AppColors.dangerRed;
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.cloud_sync_rounded, color: statusColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Status: ${snap.label}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pending: ${snap.pendingCount} • Failed: ${snap.failedCount}'
                        '${snap.lastSyncedAt != null ? ' • Last Sync: ${AppFormatters.dateDisplay(snap.lastSyncedAt!)}' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (snap.lastError != null &&
                          snap.lastError!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            snap.lastError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.dangerRed,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _busy ? null : _syncNow,
                        icon: const Icon(Icons.sync_rounded),
                        label: const Text('Sync Now'),
                      ),
                      if (snap.failedCount > 0) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _retryFailed,
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text('Retry Failed Records'),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          if (!kIsWeb) ...[
            const SizedBox(height: 18),
            const SectionHeader(
              title: 'Offline SQLite Backup',
              subtitle: 'Local safety copy of your business database',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          _busy ? null : () => _createBackup(share: false),
                      icon: const Icon(Icons.save_alt_rounded),
                      label: const Text('Create Local Backup'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed:
                          _busy ? null : () => _createBackup(share: true),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Export & Share Backup (.db)'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickAndRestore,
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('Restore from External File (.db)'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SectionHeader(title: 'Saved Local Backups (${_backups.length})'),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_backups.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No local backups created yet.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              ..._backups.map((entity) {
                final file = File(entity.path);
                final stat = file.statSync();
                final kb = (stat.size / 1024).toStringAsFixed(1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.storage_rounded,
                        color: AppColors.primaryDarkBlue,
                      ),
                      title: Text(
                        p.basename(file.path),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        '${AppFormatters.dateDisplay(stat.modified)} • $kb KB',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: TextButton(
                        onPressed:
                            _busy ? null : () => _restoreFromFile(file.path),
                        child: const Text('Restore'),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}
