import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_state.dart';
import 'app/theme.dart';
import 'core/config/supabase_config.dart';
import 'core/constants/app_branding.dart';
import 'data/db/database_helper.dart';
import 'data/models/platform_models.dart';
import 'data/services/offline_sync_engine.dart';
import 'data/services/platform_service.dart';
import 'ui/screens/admin/super_admin_dashboard_screen.dart';
import 'ui/screens/auth/siya_auth_screen.dart';
import 'ui/screens/common/gate_screens.dart';
import 'ui/screens/dashboard/dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
    } catch (e) {
      debugPrint('Supabase initialization skipped: $e');
    }
  }
  runApp(const SiyaSolarOneApp());
}

class SiyaSolarOneApp extends StatefulWidget {
  const SiyaSolarOneApp({super.key});

  @override
  State<SiyaSolarOneApp> createState() => _SiyaSolarOneAppState();
}

class _SiyaSolarOneAppState extends State<SiyaSolarOneApp> {
  final AppState _appState = AppState();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final PlatformService _platformService;
  late final OfflineSyncEngine _syncEngine;
  StreamSubscription<AuthState>? _authSub;

  bool _bootstrapping = true;
  bool _optionalBannerDismissed = false;
  AppUpdatePolicy _publicPolicy = const AppUpdatePolicy();
  SessionContext? _session;

  @override
  void initState() {
    super.initState();
    _platformService = PlatformService();
    _syncEngine = OfflineSyncEngine();
    if (!kIsWeb) {
      DatabaseHelper.instance.onLocalMutation = () {
        final vendorId = _session?.user.id ?? '';
        if (vendorId.isNotEmpty) {
          _syncEngine.scheduleBackgroundSync(vendorId);
        }
      };
    }
    _bootstrap();

    _authSub = _platformService.authStateChanges.listen((authState) {
      if (!mounted) return;
      if (authState.session == null) {
        setState(() => _session = null);
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      } else {
        _refreshSession();
      }
    });
  }

  Future<void> _bootstrap() async {
    if (!kIsWeb) {
      await _appState.initialize();
    }
    await _refreshSession();
  }

  Future<void> _refreshSession() async {
    if (!mounted) return;
    setState(() => _bootstrapping = true);
    try {
      final policy = await _platformService.fetchPublicUpdatePolicy();
      SessionContext? ctx;
      if (_platformService.currentAuthUser != null) {
        ctx = await _platformService.fetchSessionContext();
      }
      if (!mounted) return;
      setState(() {
        _publicPolicy = ctx?.updatePolicy ?? policy;
        _session = ctx;
        _bootstrapping = false;
      });
      if (!kIsWeb && ctx != null && !ctx.isSuperAdmin && !ctx.isSubVendorBlocked) {
        unawaited(
          _appState.switchVendorAndSync(
            vendorId: ctx.user.id,
            syncEngine: _syncEngine,
          ),
        );
      }
    } catch (e) {
      debugPrint('Session bootstrap fallback: $e');
      if (!mounted) return;
      setState(() {
        _bootstrapping = false;
      });
    }
  }

  Future<void> _signOut() async {
    await _platformService.signOut();
    if (!mounted) return;
    setState(() => _session = null);
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _syncEngine.dispose();
    _appState.dispose();
    super.dispose();
  }

  Widget _buildHome() {
    if (_bootstrapping) {
      return const Scaffold(
        backgroundColor: AppColors.surfaceTint,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.solar_power_rounded,
                size: 56,
                color: AppColors.primaryDarkBlue,
              ),
              SizedBox(height: 12),
              Text(
                AppBranding.appName,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDarkBlue,
                ),
              ),
              SizedBox(height: 16),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }

    final session = _session;
    final policy = session?.updatePolicy ?? _publicPolicy;

    if (!kIsWeb &&
        !(session?.isSuperAdmin ?? false) &&
        policy.isForceUpdateRequired()) {
      return ForceUpdateScreen(
        policy: policy,
        onRetry: _refreshSession,
      );
    }

    if (session == null) {
      return SiyaAuthScreen(
        platformService: _platformService,
        onAuthenticated: _refreshSession,
      );
    }

    if (session.isSuperAdmin) {
      return SuperAdminDashboardScreen(
        session: session,
        platformService: _platformService,
        onSignOut: _signOut,
      );
    }

    if (policy.maintenanceMode) {
      return MaintenanceScreen(
        policy: policy,
        onRetry: _refreshSession,
        onSignOut: _signOut,
      );
    }

    if (session.isSubVendorBlocked) {
      return AccountStatusGateScreen(
        session: session,
        onRefresh: _refreshSession,
        onSignOut: _signOut,
      );
    }

    final showOptionalUpdate = !_optionalBannerDismissed &&
        !kIsWeb &&
        policy.isOptionalUpdateAvailable();

    return DashboardScreen(
      appState: _appState,
      session: session,
      syncEngine: _syncEngine,
      optionalUpdatePolicy: showOptionalUpdate ? policy : null,
      onDismissOptionalUpdate: () {
        setState(() => _optionalBannerDismissed = true);
      },
      onSignOut: _signOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: AppBranding.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: _buildHome(),
    );
  }
}
