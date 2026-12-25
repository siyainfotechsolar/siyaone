import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/app/app_state.dart';
import 'package:sunurja_solar/app/theme.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/ui/screens/dashboard/dashboard_screen.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets(
      'Dashboard renders all 12 overview metrics and modules cleanly across Android sizes',
      (tester) async {
    late Directory tempDir;
    late DatabaseHelper db;
    late AppState appState;

    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('siya_widget_');
      db = DatabaseHelper.forTest(p.join(tempDir.path, 'widget_test.db'));
      appState = AppState(db: db);
      await appState.initialize();
    });

    addTearDown(() async {
      await tester.runAsync(() async {
        await db.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    });

    for (final size in [const Size(360, 780), const Size(412, 915)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          theme: AppTheme.light(),
          home: DashboardScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Solar Business'), findsOneWidget);

      final allLabels = [
        'Total Customers',
        'Total Solar Sites',
        'Running Sites',
        'Completed Sites',
        'Total Proposals',
        'Total Invoices',
        'Payments Received',
        'Customer Outstanding',
        'Total Site Expenses',
        'Supplier Outstanding',
        'Estimated Profit',
        'Actual Profit / Loss',
        'New Proposal',
        'New Invoice',
        'Customers',
        'Site Calculation',
        'Component Master',
        'Proposal History',
        'Invoice History',
        'Payments',
        'Site Expenses',
        'Suppliers',
        'Reports',
        'Company Settings',
        'Sync & Backup',
      ];

      final remaining = Set<String>.from(allLabels);
      for (final label in allLabels) {
        if (find.text(label).evaluate().isNotEmpty) {
          remaining.remove(label);
        }
      }

      final listView = find.byType(ListView).first;
      for (var step = 0; step < 8 && remaining.isNotEmpty; step++) {
        await tester.drag(listView, const Offset(0, -320));
        await tester.pumpAndSettle();
        for (final label in remaining.toList()) {
          if (find.text(label).evaluate().isNotEmpty) {
            remaining.remove(label);
          }
        }
      }

      expect(remaining, isEmpty, reason: 'Missing dashboard items: $remaining');
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
