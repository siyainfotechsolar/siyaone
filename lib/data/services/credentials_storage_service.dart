import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RememberedCredentials {
  final String email;
  final String password;
  final bool rememberPassword;

  const RememberedCredentials({
    this.email = '',
    this.password = '',
    this.rememberPassword = false,
  });
}

class CredentialsStorageService {
  CredentialsStorageService({
    FlutterSecureStorage? secureStorage,
    Future<SharedPreferences> Function()? prefsProvider,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static const String _rememberKey = 'sunurja_remember_password';
  static const String _emailKey = 'sunurja_remembered_email';
  static const String _passwordKey = 'sunurja_remembered_password';

  final FlutterSecureStorage _secureStorage;
  final Future<SharedPreferences> Function() _prefsProvider;

  Future<RememberedCredentials> load() async {
    try {
      final prefs = await _prefsProvider();
      final remember = prefs.getBool(_rememberKey) ?? false;
      if (!remember) {
        return const RememberedCredentials();
      }
      final email = prefs.getString(_emailKey) ?? '';
      String password = '';
      try {
        password = (await _secureStorage.read(key: _passwordKey)) ?? '';
      } catch (_) {
        password = '';
      }
      return RememberedCredentials(
        email: email,
        password: password,
        rememberPassword: true,
      );
    } catch (_) {
      return const RememberedCredentials();
    }
  }

  Future<void> save({
    required String email,
    required String password,
    required bool rememberPassword,
  }) async {
    if (!rememberPassword) {
      await clear();
      return;
    }
    final prefs = await _prefsProvider();
    await prefs.setBool(_rememberKey, true);
    await prefs.setString(_emailKey, email.trim());
    try {
      await _secureStorage.write(key: _passwordKey, value: password);
    } catch (_) {
      // Ignore secure-storage write failures in unsupported test hosts.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await _prefsProvider();
      await prefs.remove(_rememberKey);
      await prefs.remove(_emailKey);
    } catch (_) {}
    try {
      await _secureStorage.delete(key: _passwordKey);
    } catch (_) {}
  }
}
