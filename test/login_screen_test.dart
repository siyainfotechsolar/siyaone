import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sunurja_solar/app/theme.dart';
import 'package:sunurja_solar/core/config/owner_accounts.dart';
import 'package:sunurja_solar/data/services/credentials_storage_service.dart';
import 'package:sunurja_solar/data/services/supabase_sync_service.dart';
import 'package:sunurja_solar/ui/screens/auth/login_screen.dart';

class _FakeSyncService extends SupabaseSyncService {
  _FakeSyncService() : super(client: null);

  String? lastMobile;
  String? lastPassword;
  bool syncTriggered = false;

  @override
  Future<AuthResponse> signInWithOwnerMobile({
    required String mobile,
    required String password,
  }) async {
    final owner = OwnerAccounts.findByMobile(mobile);
    if (owner == null) {
      throw const AuthException('Access restricted.');
    }
    lastMobile = owner.mobile;
    lastPassword = password;
    syncTriggered = true;
    return AuthResponse(
      session: Session(
        accessToken: 'fake-access-token',
        tokenType: 'bearer',
        user: User(
          id: 'owner-1',
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: DateTime.now().toIso8601String(),
          email: owner.authEmail,
        ),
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

  test('OwnerAccounts allows ONLY Vikas (8000094676) & Keval (9558385505)', () {
    final vikas = OwnerAccounts.findByMobile('+91 80000 94676');
    final keval = OwnerAccounts.findByMobile('09558385505');
    final outsider = OwnerAccounts.findByMobile('9876543210');

    expect(vikas?.name, 'VIKAS');
    expect(vikas?.mobile, '8000094676');
    expect(keval?.name, 'KEVAL');
    expect(keval?.mobile, '9558385505');
    expect(outsider, isNull);
  });

  test('CredentialsStorageService saves and clears remembered password',
      () async {
    final storage = CredentialsStorageService();

    await storage.save(
      email: '8000094676',
      password: 'secret123',
      rememberPassword: true,
    );

    final loaded = await storage.load();
    expect(loaded.rememberPassword, true);
    expect(loaded.email, '8000094676');
    expect(loaded.password, 'secret123');

    await storage.save(
      email: '8000094676',
      password: 'secret123',
      rememberPassword: false,
    );

    final cleared = await storage.load();
    expect(cleared.rememberPassword, false);
    expect(cleared.email, isEmpty);
    expect(cleared.password, isEmpty);
  });

  testWidgets('LoginScreen blocks non-owner mobile numbers', (tester) async {
    final fakeSync = _FakeSyncService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          syncService: fakeSync,
          credentialsStorage: CredentialsStorageService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('login_mobile_field')),
      '9876543210',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const ValueKey('login_submit_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Only registered owner mobile numbers are allowed'),
      findsOneWidget,
    );
    expect(fakeSync.lastMobile, isNull);
  });

  testWidgets('LoginScreen pre-fills remembered owner credentials and syncs', (
    tester,
  ) async {
    final storage = CredentialsStorageService();
    await storage.save(
      email: '9558385505',
      password: 'password123',
      rememberPassword: true,
    );

    final fakeSync = _FakeSyncService();
    var authenticated = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          syncService: fakeSync,
          credentialsStorage: storage,
          onAuthenticated: () => authenticated = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('9558385505'), findsOneWidget);
    expect(find.text('password123'), findsOneWidget);
    expect(find.text('KEVAL'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('login_submit_button')));
    await tester.pumpAndSettle();

    expect(fakeSync.lastMobile, '9558385505');
    expect(fakeSync.lastPassword, 'password123');
    expect(fakeSync.syncTriggered, true);
    expect(authenticated, true);
  });

  testWidgets('LoginScreen unchecking Remember password clears saved creds', (
    tester,
  ) async {
    final storage = CredentialsStorageService();
    await storage.save(
      email: '8000094676',
      password: 'mypassword',
      rememberPassword: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          syncService: _FakeSyncService(),
          credentialsStorage: storage,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('remember_password_checkbox')));
    await tester.pumpAndSettle();

    final afterUncheck = await storage.load();
    expect(afterUncheck.rememberPassword, false);
    expect(afterUncheck.email, isEmpty);
    expect(afterUncheck.password, isEmpty);
  });
}
