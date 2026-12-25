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

  testWidgets('Dashboard renders all 8 modules cleanly across Android sizes', (
    tester,
  ) async {
    late Directory tempDir;
    late DatabaseHelper db;
    late AppState appState;

    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('sunurja_widget_');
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
          theme: AppTheme.light(),
          home: DashboardScreen(appState: appState),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SUNURJA ELECTRICAL AND SOLAR'), findsOneWidget);
      expect(find.text('Total Proposals'), findsOneWidget);
      expect(find.text('Total Invoices'), findsOneWidget);
      expect(find.text('Total Customers'), findsOneWidget);
      expect(find.text('Pending Payments'), findsOneWidget);
      expect(find.text('New Proposal'), findsOneWidget);
      expect(find.text('New Invoice'), findsOneWidget);
      expect(find.text('Customers'), findsOneWidget);
      expect(find.text('Component Master'), findsOneWidget);
      expect(find.text('Proposal History'), findsOneWidget);
      expect(find.text('Invoice History'), findsOneWidget);
      expect(find.text('Company Settings'), findsOneWidget);
      expect(find.text('Central Sync'), findsOneWidget);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
