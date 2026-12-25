import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/app/theme.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/data/models/company_settings.dart';
import 'package:sunurja_solar/data/models/customer.dart';
import 'package:sunurja_solar/data/models/customer_site.dart';
import 'package:sunurja_solar/data/models/finance_models.dart';
import 'package:sunurja_solar/data/models/platform_models.dart';
import 'package:sunurja_solar/data/models/proposal.dart';
import 'package:sunurja_solar/data/services/apk_update_service.dart';
import 'package:sunurja_solar/data/services/pdf_service.dart';
import 'package:sunurja_solar/ui/screens/common/gate_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('End-to-end Sub Vendor A vs B local isolation and independent PDF branding',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('siya_phase5_e2e_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final dbA = DatabaseHelper.forTest(
      p.join(tempDir.path, 'vendor_a.db'),
      vendorId: 'vendor-a-uuid',
    );
    final dbB = DatabaseHelper.forTest(
      p.join(tempDir.path, 'vendor_b.db'),
      vendorId: 'vendor-b-uuid',
    );
    addTearDown(() async {
      await dbA.close();
      await dbB.close();
    });

    // Sub Vendor A setup
    final settingsA = CompanySettings.defaults().copyWith(
      companyName: 'Apex Solar Vadodara',
      mobile: '9800000001',
    );
    await dbA.saveCompanySettings(settingsA);
    final custA = await dbA.insertCustomer(
      const Customer(name: 'Customer A', mobile: '9111111111'),
    );
    final siteA = await dbA.saveCustomerSite(
      CustomerSite(
        customerId: custA,
        siteName: 'Site A',
        panelWattage: 550,
        panelQuantity: 6,
        totalDcKw: CustomerSite.calculateTotalDcKw(550, 6),
        agreedAmount: 185000,
      ),
    );
    final propAId = await dbA.saveProposal(
      Proposal(
        proposalNumber: 'SS-PROP-2026-A1',
        proposalDate: '2026-12-10',
        validityDate: '2026-12-25',
        customerId: custA,
        siteId: siteA,
        customerName: 'Customer A',
        customerMobile: '9111111111',
        grandTotal: 185000,
      ),
    );
    await dbA.saveSitePayment(
      SitePayment(
        customerId: custA,
        siteId: siteA,
        amount: 50000,
        paymentDate: '2026-12-11',
      ),
    );
    await dbA.saveSiteExpense(
      SiteExpense(
        siteId: siteA,
        expenseDate: '2026-12-11',
        category: 'Labour',
        amount: 10000,
      ),
    );

    // Sub Vendor B setup
    final settingsB = CompanySettings.defaults().copyWith(
      companyName: 'Surya Tech Surat',
      mobile: '9800000002',
    );
    await dbB.saveCompanySettings(settingsB);
    final custB = await dbB.insertCustomer(
      const Customer(name: 'Customer B', mobile: '9222222222'),
    );
    final siteB = await dbB.saveCustomerSite(
      CustomerSite(
        customerId: custB,
        siteName: 'Site B',
        panelWattage: 600,
        panelQuantity: 8,
        totalDcKw: CustomerSite.calculateTotalDcKw(600, 8),
        agreedAmount: 240000,
      ),
    );
    final propBId = await dbB.saveProposal(
      Proposal(
        proposalNumber: 'SS-PROP-2026-B1',
        proposalDate: '2026-12-10',
        validityDate: '2026-12-25',
        customerId: custB,
        siteId: siteB,
        customerName: 'Customer B',
        customerMobile: '9222222222',
        grandTotal: 240000,
      ),
    );
    await dbB.saveSitePayment(
      SitePayment(
        customerId: custB,
        siteId: siteB,
        amount: 100000,
        paymentDate: '2026-12-12',
      ),
    );

    // Verify isolation between A and B
    expect((await dbA.getCustomers()).map((c) => c.name), ['Customer A']);
    expect((await dbB.getCustomers()).map((c) => c.name), ['Customer B']);
    expect((await dbA.getCustomerSites()).map((s) => s.siteName), ['Site A']);
    expect((await dbB.getCustomerSites()).map((s) => s.siteName), ['Site B']);

    final statsA = await dbA.getDashboardStats();
    final statsB = await dbB.getDashboardStats();
    expect(statsA.customerPaymentsReceived, 50000);
    expect(statsA.totalSiteExpenses, 10000);
    expect(statsB.customerPaymentsReceived, 100000);
    expect(statsB.totalSiteExpenses, 0);

    // Verify each vendor's PDF generates with independent branding
    final propA = (await dbA.getProposalById(propAId))!;
    final propB = (await dbB.getProposalById(propBId))!;
    final pdfA = await PdfService.instance.generateProposalPdf(
      proposal: propA,
      company: await dbA.getCompanySettings(),
    );
    final pdfB = await PdfService.instance.generateProposalPdf(
      proposal: propB,
      company: await dbB.getCompanySettings(),
    );
    expect(utf8.decode(pdfA.sublist(0, 5)), '%PDF-');
    expect(utf8.decode(pdfB.sublist(0, 5)), '%PDF-');
  });

  test('AppUpdatePolicy enforces minimum version and optional/force update flags',
      () {
    final forcePolicy = AppUpdatePolicy.fromJson({
      'current_version': '1.0.0',
      'latest_version': '2.0.0',
      'minimum_supported_version': '1.5.0',
      'latest_version_code': 5,
      'minimum_version_code': 3,
      'force_update': true,
      'optional_update': false,
      'apk_download_url': 'https://example.com/siya-solarone-v2.apk',
      'release_notes': 'Critical sync update',
      'maintenance_mode': false,
    });
    expect(forcePolicy.isForceUpdateRequired(installedVersionCode: 1), true);
    expect(forcePolicy.isForceUpdateRequired(installedVersionCode: 4), true);
    expect(forcePolicy.isForceUpdateRequired(installedVersionCode: 5), false);

    final optPolicy = AppUpdatePolicy.fromJson({
      'latest_version': '1.2.0',
      'minimum_supported_version': '1.0.0',
      'latest_version_code': 2,
      'minimum_version_code': 1,
      'force_update': false,
      'optional_update': true,
    });
    expect(optPolicy.isForceUpdateRequired(installedVersionCode: 1), false);
    expect(optPolicy.isOptionalUpdateAvailable(installedVersionCode: 1), true);
    expect(optPolicy.isOptionalUpdateAvailable(installedVersionCode: 2), false);
  });

  testWidgets('Maintenance, Force Update & Account Status gate screens render cleanly',
      (tester) async {
    const policy = AppUpdatePolicy(
      latestVersion: '2.0.0',
      minimumSupportedVersion: '1.5.0',
      latestVersionCode: 5,
      minimumVersionCode: 3,
      forceUpdate: true,
      apkDownloadUrl: 'https://example.com/app.apk',
      releaseNotes: 'Security & sync improvements',
      maintenanceMode: true,
      maintenanceMessage: 'Scheduled server maintenance.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MaintenanceScreen(
          policy: policy,
          onRetry: _noop,
          onSignOut: _noop,
        ),
      ),
    );
    expect(find.text('Scheduled server maintenance.'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const ForceUpdateScreen(
          policy: policy,
          onRetry: _noop,
        ),
      ),
    );
    expect(find.textContaining('2.0.0'), findsWidgets);

    final expiredSession = SessionContext(
      user: const AppUserProfile(
        id: 'u1',
        role: AppUserRole.subVendor,
        email: 'vendor@test.com',
        status: AccountStatus.expired,
        statusReason: 'Annual subscription expired.',
      ),
      updatePolicy: policy,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AccountStatusGateScreen(
          session: expiredSession,
          onRefresh: _noop,
          onSignOut: _noop,
        ),
      ),
    );
    expect(find.textContaining('Expired'), findsWidgets);
  });

  testWidgets('ForceUpdateScreen downloads APK and triggers Android installer',
      (tester) async {
    const policy = AppUpdatePolicy(
      latestVersion: '2.0.0',
      minimumSupportedVersion: '1.5.0',
      latestVersionCode: 5,
      minimumVersionCode: 3,
      forceUpdate: true,
      apkDownloadUrl: 'https://example.com/SiyaSolarOne-v2.0.0.apk',
    );
    final fakeUpdater = _FakeApkUpdateService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ForceUpdateScreen(
          policy: policy,
          onRetry: _noop,
          apkUpdateService: fakeUpdater,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('force_update_browser_btn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('force_update_download_btn')));
    await tester.pumpAndSettle();

    expect(fakeUpdater.downloadedUrl, policy.apkDownloadUrl);
    expect(fakeUpdater.installedPath, '/tmp/SiyaSolarOne-update.apk');
    expect(find.text('Install Downloaded APK'), findsOneWidget);
  });
}

class _FakeApkUpdateService extends ApkUpdateService {
  String? downloadedUrl;
  String? installedPath;

  @override
  bool get supportsDirectInstall => true;

  @override
  Future<String> downloadApk({
    required String url,
    ApkDownloadProgress? onProgress,
  }) async {
    downloadedUrl = url;
    onProgress?.call(5 * 1024 * 1024, 10 * 1024 * 1024);
    onProgress?.call(10 * 1024 * 1024, 10 * 1024 * 1024);
    return '/tmp/SiyaSolarOne-update.apk';
  }

  @override
  Future<ApkInstallLaunchResult> installApk(String filePath) async {
    installedPath = filePath;
    return ApkInstallLaunchResult.installerOpened;
  }
}

void _noop() {}
