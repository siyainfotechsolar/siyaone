import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sunurja_solar/app/theme.dart';
import 'package:sunurja_solar/core/constants/app_branding.dart';
import 'package:sunurja_solar/data/models/platform_models.dart';
import 'package:sunurja_solar/data/services/credentials_storage_service.dart';
import 'package:sunurja_solar/data/services/platform_service.dart';
import 'package:sunurja_solar/ui/screens/auth/siya_auth_screen.dart';
import 'package:sunurja_solar/ui/screens/common/gate_screens.dart';

class _FakePlatformService extends PlatformService {
  _FakePlatformService() : super(client: null);

  String? lastLoginEmail;
  String? lastLoginPassword;
  Map<String, String>? lastRegistration;

  @override
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    lastLoginEmail = email.trim();
    lastLoginPassword = password;
    return AuthResponse(
      session: Session(
        accessToken: 'fake-access-token',
        tokenType: 'bearer',
        user: User(
          id: 'vendor-1',
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: DateTime.now().toIso8601String(),
          email: email.trim(),
        ),
      ),
    );
  }

  @override
  Future<AuthResponse> registerSubVendor({
    required String businessName,
    required String ownerName,
    required String mobile,
    required String email,
    required String address,
    required String gstin,
    required String password,
  }) async {
    lastRegistration = {
      'businessName': businessName.trim(),
      'ownerName': ownerName.trim(),
      'mobile': mobile.trim(),
      'email': email.trim(),
      'address': address.trim(),
      'gstin': gstin.trim(),
    };
    return AuthResponse(
      user: User(
        id: 'vendor-2',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: DateTime.now().toIso8601String(),
        email: email.trim(),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('AppUpdatePolicy distinguishes Optional vs Force Update', () {
    const optionalOnly = AppUpdatePolicy(
      latestVersion: '1.1.0',
      latestVersionCode: 2,
      minimumSupportedVersion: '1.0.0',
      minimumVersionCode: 1,
      forceUpdate: false,
      optionalUpdate: true,
    );
    expect(optionalOnly.isForceUpdateRequired(installedVersionCode: 1), false);
    expect(optionalOnly.isOptionalUpdateAvailable(installedVersionCode: 1), true);

    const forceByMin = AppUpdatePolicy(
      latestVersion: '1.2.0',
      latestVersionCode: 3,
      minimumSupportedVersion: '1.1.0',
      minimumVersionCode: 2,
      forceUpdate: true,
    );
    expect(forceByMin.isForceUpdateRequired(installedVersionCode: 1), true);
    expect(forceByMin.isForceUpdateRequired(installedVersionCode: 2), true);
    expect(forceByMin.isForceUpdateRequired(installedVersionCode: 3), false);
  });

  test('SessionContext enforces status & subscription expiry checks', () {
    final activeCtx = SessionContext(
      user: const AppUserProfile(
        id: 'v1',
        role: AppUserRole.subVendor,
        email: 'a@solar.in',
        status: AccountStatus.active,
      ),
      subscription: VendorSubscription(
        id: 's1',
        vendorId: 'v1',
        planName: 'Annual Plan',
        price: 3999,
        startDate: DateTime.now().subtract(const Duration(days: 10)),
        expiryDate: DateTime.now().add(const Duration(days: 300)),
        status: 'active',
      ),
      updatePolicy: const AppUpdatePolicy(),
    );
    expect(activeCtx.isSubVendorBlocked, false);

    final expiredCtx = SessionContext(
      user: const AppUserProfile(
        id: 'v1',
        role: AppUserRole.subVendor,
        email: 'a@solar.in',
        status: AccountStatus.active,
      ),
      subscription: VendorSubscription(
        id: 's1',
        vendorId: 'v1',
        planName: 'Monthly Plan',
        price: 499,
        startDate: DateTime.now().subtract(const Duration(days: 40)),
        expiryDate: DateTime.now().subtract(const Duration(days: 5)),
        status: 'active',
      ),
      updatePolicy: const AppUpdatePolicy(),
    );
    expect(expiredCtx.isSubVendorBlocked, true);
  });

  testWidgets('SiyaAuthScreen displays branding, pre-fills credentials, signs in',
      (tester) async {
    final storage = CredentialsStorageService();
    await storage.save(
      email: 'vendor@solar.in',
      password: 'password123',
      rememberPassword: true,
    );

    final fakePlatform = _FakePlatformService();
    var authenticated = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SiyaAuthScreen(
          platformService: fakePlatform,
          credentialsStorage: storage,
          onAuthenticated: () => authenticated = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppBranding.appName), findsOneWidget);
    expect(find.text(AppBranding.developedBy), findsOneWidget);
    expect(find.text('Sub Vendor Signup'), findsNothing);
    expect(find.text('Register Business Account'), findsNothing);
    expect(find.text('vendor@solar.in'), findsOneWidget);
    expect(find.text('password123'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('siya_login_submit')));
    await tester.pumpAndSettle();

    expect(fakePlatform.lastLoginEmail, 'vendor@solar.in');
    expect(fakePlatform.lastLoginPassword, 'password123');
    expect(authenticated, true);
  });

  testWidgets('SiyaAuthScreen supports 10-digit and +91 mobile login with password',
      (tester) async {
    final storage = CredentialsStorageService();
    final fakePlatform = _FakePlatformService();
    var authenticated = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SiyaAuthScreen(
          platformService: fakePlatform,
          credentialsStorage: storage,
          onAuthenticated: () => authenticated = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Email or Mobile Number'), findsOneWidget);

    // Invalid short number should fail validation without calling signIn.
    await tester.enterText(
      find.byKey(const ValueKey('siya_login_email')),
      '12345',
    );
    await tester.enterText(
      find.byKey(const ValueKey('siya_login_password')),
      'secret123',
    );
    await tester.tap(find.byKey(const ValueKey('siya_login_submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid email or 10-digit mobile number'),
      findsOneWidget,
    );
    expect(fakePlatform.lastLoginEmail, isNull);

    // Valid formatted mobile number submits cleanly.
    await tester.enterText(
      find.byKey(const ValueKey('siya_login_email')),
      '+91 80000-94676',
    );
    await tester.tap(find.byKey(const ValueKey('siya_login_submit')));
    await tester.pumpAndSettle();

    expect(fakePlatform.lastLoginEmail, '+91 80000-94676');
    expect(fakePlatform.lastLoginPassword, 'secret123');
    expect(authenticated, true);
  });

  testWidgets('AccountStatusGateScreen shows suspended message clearly',
      (tester) async {
    final suspended = SessionContext(
      user: const AppUserProfile(
        id: 'v1',
        role: AppUserRole.subVendor,
        email: 'a@solar.in',
        status: AccountStatus.suspended,
        statusReason: 'Pending verification',
      ),
      updatePolicy: const AppUpdatePolicy(supportPhone: '9000000000'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AccountStatusGateScreen(
          session: suspended,
          onRefresh: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Account Suspended'), findsOneWidget);
    expect(find.text('Note: Pending verification'), findsOneWidget);
    expect(find.text('Phone: 9000000000'), findsOneWidget);
  });
}
