import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';

class BackupService {
  BackupService({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;

  Future<File> createLocalBackup() async {
    final dir = await getApplicationDocumentsDirectory();
    final backupsDir = Directory(p.join(dir.path, 'backups'));
    await backupsDir.create(recursive: true);

    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final backupPath = p.join(
      backupsDir.path,
      'sunurja_solar_backup_$stamp.db',
    );
    return _db.copyDatabaseToFile(backupPath);
  }

  Future<File> exportAndShareBackup() async {
    final file = await createLocalBackup();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Sunurja Solar Database Backup',
        text: 'Sunurja Solar offline SQLite database backup (${p.basename(file.path)})',
      ),
    );
    return file;
  }

  Future<void> restoreBackup(String filePath) async {
    await _db.restoreDatabaseFromFile(filePath);
  }
}
