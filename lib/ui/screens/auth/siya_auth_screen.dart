import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/owner_accounts.dart';
import '../../../core/constants/app_branding.dart';
import '../../../data/services/credentials_storage_service.dart';
import '../../../data/services/platform_service.dart';

class SiyaAuthScreen extends StatefulWidget {
  const SiyaAuthScreen({
    super.key,
    this.platformService,
    this.credentialsStorage,
    this.onAuthenticated,
  });

  final PlatformService? platformService;
  final CredentialsStorageService? credentialsStorage;
  final VoidCallback? onAuthenticated;

  @override
  State<SiyaAuthScreen> createState() => _SiyaAuthScreenState();
}

class _SiyaAuthScreenState extends State<SiyaAuthScreen> {
  late final PlatformService _platformService;
  late final CredentialsStorageService _credentialsStorage;

  final _loginKey = GlobalKey<FormState>();

  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  bool _rememberPassword = false;
  bool _obscureLoginPass = true;
  bool _loadingCreds = true;
  bool _submitting = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _platformService = widget.platformService ?? PlatformService();
    _credentialsStorage =
        widget.credentialsStorage ?? CredentialsStorageService();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCredentials() async {
    final saved = await _credentialsStorage.load();
    if (!mounted) return;
    setState(() {
      if (saved.rememberPassword) {
        _loginEmailCtrl.text = saved.email;
        _loginPasswordCtrl.text = saved.password;
        _rememberPassword = true;
      }
      _loadingCreds = false;
    });
  }

  Future<void> _submitLogin() async {
    if (!(_loginKey.currentState?.validate() ?? false)) return;

    final email = _loginEmailCtrl.text.trim();
    final password = _loginPasswordCtrl.text;

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      await _platformService.signIn(email: email, password: password);
      await _credentialsStorage.save(
        email: email,
        password: password,
        rememberPassword: _rememberPassword,
      );
      if (!mounted) return;
      widget.onAuthenticated?.call();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = 'Sign-in failed: $e';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceTint,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.primaryDarkBlue,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.solar_power_rounded,
                        size: 40,
                        color: Color(0xFFF5A623),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    AppBranding.appName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDarkBlue,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    AppBranding.tagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondaryGreen,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: _loadingCreds
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Authorized Account Sign In',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDarkBlue,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Sign in with Email or Mobile & Password',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (_statusMessage != null) ...[
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 14),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: (_statusIsError
                                              ? AppColors.dangerRed
                                              : AppColors.secondaryGreen)
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: _statusIsError
                                            ? AppColors.dangerRed
                                            : AppColors.secondaryGreen,
                                      ),
                                    ),
                                    child: Text(
                                      _statusMessage!,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: _statusIsError
                                            ? AppColors.dangerRed
                                            : AppColors.secondaryGreen,
                                      ),
                                    ),
                                  ),
                                ],
                                _buildLoginForm(),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    AppBranding.developedBy,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('siya_login_email'),
            controller: _loginEmailCtrl,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [
              AutofillHints.username,
              AutofillHints.email,
              AutofillHints.telephoneNumber,
            ],
            decoration: const InputDecoration(
              labelText: 'Email or Mobile Number',
              hintText: 'vendor@business.com or 9876543210',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) {
                return 'Enter email address or 10-digit mobile number';
              }
              if (s.contains('@')) {
                final parts = s.split('@');
                if (parts.length != 2 ||
                    parts[0].isEmpty ||
                    !parts[1].contains('.')) {
                  return 'Enter a valid email address';
                }
                return null;
              }
              final digits = OwnerAccounts.normalizeMobile(s);
              if (digits.length != 10) {
                return 'Enter a valid email or 10-digit mobile number';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('siya_login_password'),
            controller: _loginPasswordCtrl,
            enabled: !_submitting,
            obscureText: _obscureLoginPass,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submitLogin(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscureLoginPass = !_obscureLoginPass);
                },
                icon: Icon(
                  _obscureLoginPass
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (v) {
              if ((v ?? '').length < 6) {
                return 'Password must be at least 6 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 6),
          CheckboxListTile(
            key: const ValueKey('siya_remember_checkbox'),
            value: _rememberPassword,
            onChanged: _submitting
                ? null
                : (checked) async {
                    final next = checked ?? false;
                    setState(() => _rememberPassword = next);
                    if (!next) await _credentialsStorage.clear();
                  },
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Remember password',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('siya_login_submit'),
            onPressed: _submitting ? null : _submitLogin,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.login_rounded),
            label: Text(_submitting ? 'Signing in...' : 'Sign In'),
          ),
        ],
      ),
    );
  }
}
