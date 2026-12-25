import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_state.dart';
import 'app/theme.dart';
import 'core/config/supabase_config.dart';
import 'data/db/database_helper.dart';
import 'data/services/supabase_sync_service.dart';
import 'ui/screens/auth/login_screen.dart';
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
  runApp(const SunurjaSolarApp());
}

class SunurjaSolarApp extends StatefulWidget {
  const SunurjaSolarApp({super.key});

  @override
  State<SunurjaSolarApp> createState() => _SunurjaSolarAppState();
}

class _SunurjaSolarAppState extends State<SunurjaSolarApp> {
  final AppState _appState = AppState();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final SupabaseSyncService _syncService;
  StreamSubscription<AuthState>? _authSub;
  bool _isSignedIn = false;

  @override
  void initState() {
    super.initState();
    _syncService = SupabaseSyncService();
    DatabaseHelper.instance.attachCentralSync(_syncService);

    // Enforce owner-only session: reject any non-owner cached sessions.
    if (_syncService.currentUser != null && !_syncService.isAllowedSession) {
      _isSignedIn = false;
      _syncService.signOut();
    } else {
      _isSignedIn = _syncService.isAllowedSession;
    }

    _bootstrap();

    _authSub = _syncService.authStateChanges.listen((authState) {
      final allowedNow =
          authState.session != null && _syncService.isAllowedSession;
      if (authState.session != null && !_syncService.isAllowedSession) {
        _syncService.signOut();
        return;
      }
      if (!mounted) return;
      if (allowedNow == _isSignedIn) return;
      setState(() => _isSignedIn = allowedNow);
      if (allowedNow) {
        _appState.refresh();
      } else {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });
  }

  Future<void> _bootstrap() async {
    await _appState.initialize();
    if (_isSignedIn) {
      try {
        await _appState.syncFromCentralAndRefresh(_syncService);
      } catch (e) {
        debugPrint('Initial central sync failed: $e');
      }
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Sunurja Solar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: _isSignedIn
          ? DashboardScreen(appState: _appState)
          : LoginScreen(
              syncService: _syncService,
              onAuthenticated: () {
                if (!mounted) return;
                setState(() => _isSignedIn = true);
                _appState.refresh();
              },
            ),
    );
  }
}
