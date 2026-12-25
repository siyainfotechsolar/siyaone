import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/owner_accounts.dart';
import '../../../data/services/credentials_storage_service.dart';
import '../../../data/services/supabase_sync_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.syncService,
    this.credentialsStorage,
    this.onAuthenticated,
  });

  final SupabaseSyncService? syncService;
  final CredentialsStorageService? credentialsStorage;
  final VoidCallback? onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final SupabaseSyncService _syncService;
  late final CredentialsStorageService _credentialsStorage;

  final _formKey = GlobalKey<FormState>();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _rememberPassword = false;
  bool _obscurePassword = true;
  bool _loadingCredentials = true;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _syncService = widget.syncService ?? SupabaseSyncService();
    _credentialsStorage =
        widget.credentialsStorage ?? CredentialsStorageService();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCredentials() async {
    final saved = await _credentialsStorage.load();
    if (!mounted) return;
    setState(() {
      if (saved.rememberPassword) {
        _mobileController.text = saved.email;
        _passwordController.text = saved.password;
        _rememberPassword = true;
      }
      _loadingCredentials = false;
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final normalizedMobile = OwnerAccounts.normalizeMobile(
      _mobileController.text,
    );
    final owner = OwnerAccounts.findByMobile(normalizedMobile);
    if (owner == null) {
      setState(() {
        _errorMessage =
            'Access restricted. Only Vikas (8000094676) and Keval (9558385505) can login.';
      });
      return;
    }

    final password = _passwordController.text;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await _syncService.signInWithOwnerMobile(
        mobile: normalizedMobile,
        password: password,
      );
      await _credentialsStorage.save(
        email: normalizedMobile,
        password: password,
        rememberPassword: _rememberPassword,
      );
      if (!mounted) return;
      widget.onAuthenticated?.call();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Login / Central Sync failed: $e');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final matchedOwner = OwnerAccounts.findByMobile(_mobileController.text);

    return Scaffold(
      backgroundColor: AppColors.surfaceTint,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/icon/company_logo.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'SUNURJA SOLAR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDarkBlue,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Owner Login • Central Cloud Database',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: _loadingCredentials
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryDarkBlue
                                          .withValues(alpha: 0.06),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.verified_user_outlined,
                                          size: 18,
                                          color: AppColors.primaryDarkBlue,
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Authorized Owners Only (Vikas / Keval)',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primaryDarkBlue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  TextFormField(
                                    key: const ValueKey('login_mobile_field'),
                                    controller: _mobileController,
                                    enabled: !_submitting,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: 'Owner Mobile Number',
                                      hintText: '10-digit mobile number',
                                      prefixIcon: const Icon(
                                        Icons.phone_android_outlined,
                                      ),
                                      suffix: matchedOwner != null
                                          ? Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors
                                                    .secondaryGreenLight,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                matchedOwner.name,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.secondaryGreen,
                                                ),
                                              ),
                                            )
                                          : null,
                                    ),
                                    validator: (value) {
                                      final owner = OwnerAccounts.findByMobile(
                                        value ?? '',
                                      );
                                      if (owner == null) {
                                        return 'Only registered owner mobile numbers are allowed';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    key: const ValueKey('login_password_field'),
                                    controller: _passwordController,
                                    enabled: !_submitting,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      labelText: 'Password',
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          });
                                        },
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if ((value ?? '').length < 6) {
                                        return 'Password must be at least 6 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 6),
                                  CheckboxListTile(
                                    key: const ValueKey(
                                      'remember_password_checkbox',
                                    ),
                                    value: _rememberPassword,
                                    onChanged: _submitting
                                        ? null
                                        : (checked) async {
                                            final next = checked ?? false;
                                            setState(
                                              () => _rememberPassword = next,
                                            );
                                            if (!next) {
                                              await _credentialsStorage.clear();
                                            }
                                          },
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: const Text(
                                      'Remember password',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Pre-fill mobile number & password on this device',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  if (_errorMessage != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.dangerRed
                                            .withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.dangerRed,
                                        ),
                                      ),
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.dangerRed,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    key: const ValueKey('login_submit_button'),
                                    onPressed: _submitting ? null : _submit,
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
                                    label: Text(
                                      _submitting
                                          ? 'Signing in & syncing...'
                                          : 'Sign In & Sync Data',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'All data syncs live with the Central Database after login. Offline mode is disabled.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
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
}
