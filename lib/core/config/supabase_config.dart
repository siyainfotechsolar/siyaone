class SupabaseConfig {
  SupabaseConfig._();

  static const String projectId = 'jajzgbegbfewycdhnfpn';

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jajzgbegbfewycdhnfpn.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_UEpMf60HMA8DnS4WfD9-Dg_m_nUjniu',
  );

  static const String redirectScheme = 'com.sunurjasolar.sunurja_solar';
  static const String redirectHost = 'login-callback';
  static const String redirectUrl = '$redirectScheme://$redirectHost/';

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;
}
