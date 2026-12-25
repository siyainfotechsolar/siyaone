class SupabaseConfig {
  SupabaseConfig._();

  static const String projectId = 'ldrvghqibwlzfxvvignu';

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ldrvghqibwlzfxvvignu.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_hVzmhirASxxR47CfOmCYtg_eDBYVmBn',
  );

  static const String redirectScheme = 'com.sunurjasolar.sunurja_solar';
  static const String redirectHost = 'login-callback';
  static const String redirectUrl = '$redirectScheme://$redirectHost/';

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;
}
