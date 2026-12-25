import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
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
  final _registerKey = GlobalKey<FormState>();

  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  final _bizNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _regEmailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _regPassCtrl = TextEditingController();
  final _regConfirmPassCtrl = TextEditingController();

  bool _isRegisterMode = false;
  bool _rememberPassword = false;
  bool _obscureLoginPass = true;
  bool _obscureRegPass = true;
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
    _bizNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _mobileCtrl.dispose();
    _regEmailCtrl.dispose();
    _addressCtrl.dispose();
    _gstinCtrl.dispose();
    _regPassCtrl.dispose();
    _regConfirmPassCtrl.dispose();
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

  Future<void> _submitRegister() async {
    if (!(_registerKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final response = await _platformService.registerSubVendor(
        businessName: _bizNameCtrl.text,
        ownerName: _ownerNameCtrl.text,
        mobile: _mobileCtrl.text,
        email: _regEmailCtrl.text,
        address: _addressCtrl.text,
        gstin: _gstinCtrl.text,
        password: _regPassCtrl.text,
      );

      if (!mounted) return;
      if (response.session != null) {
        widget.onAuthenticated?.call();
        return;
      }

      setState(() {
        _loginEmailCtrl.text = _regEmailCtrl.text.trim();
        _isRegisterMode = false;
        _statusIsError = false;
        _statusMessage =
            'Registration submitted! Confirm your email if requested, then wait for SIYA INFOTECH Super Admin approval.';
      });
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
        _statusMessage = 'Registration failed: $e';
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
                                SegmentedButton<bool>(
                                  segments: const [
                                    ButtonSegment<bool>(
                                      value: false,
                                      label: Text('Sign In'),
                                      icon: Icon(Icons.login_rounded, size: 18),
                                    ),
                                    ButtonSegment<bool>(
                                      value: true,
                                      label: Text('Sub Vendor Signup'),
                                      icon: Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                  selected: {_isRegisterMode},
                                  onSelectionChanged: _submitting
                                      ? null
                                      : (s) {
                                          setState(() {
                                            _isRegisterMode = s.first;
                                            _statusMessage = null;
                                          });
                                        },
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
                                if (!_isRegisterMode)
                                  _buildLoginForm()
                                else
                                  _buildRegisterForm(),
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
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email Address',
              hintText: 'vendor@business.com',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty || !s.contains('@')) {
                return 'Enter a valid email address';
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

  Widget _buildRegisterForm() {
    return Form(
      key: _registerKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('siya_reg_business'),
            controller: _bizNameCtrl,
            enabled: !_submitting,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Business Name *',
              prefixIcon: Icon(Icons.business_outlined),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Business Name is required' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const ValueKey('siya_reg_owner'),
            controller: _ownerNameCtrl,
            enabled: !_submitting,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Owner Name *',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Owner Name is required' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const ValueKey('siya_reg_mobile'),
            controller: _mobileCtrl,
            enabled: !_submitting,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Mobile Number *',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (v) => (v ?? '').trim().length < 10
                ? 'Enter valid 10-digit mobile number'
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const ValueKey('siya_reg_email'),
            controller: _regEmailCtrl,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email Address *',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty || !s.contains('@')) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _addressCtrl,
            enabled: !_submitting,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Business Address *',
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
            validator: (v) => (v ?? '').trim().isEmpty
                ? 'Business Address is required'
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _gstinCtrl,
            enabled: !_submitting,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'GSTIN (Optional)',
              prefixIcon: Icon(Icons.receipt_long_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            key: const ValueKey('siya_reg_password'),
            controller: _regPassCtrl,
            enabled: !_submitting,
            obscureText: _obscureRegPass,
            decoration: InputDecoration(
              labelText: 'Password *',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscureRegPass = !_obscureRegPass);
                },
                icon: Icon(
                  _obscureRegPass
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (v) => (v ?? '').length < 6
                ? 'Password must be at least 6 characters'
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _regConfirmPassCtrl,
            enabled: !_submitting,
            obscureText: _obscureRegPass,
            decoration: const InputDecoration(
              labelText: 'Confirm Password *',
              prefixIcon: Icon(Icons.lock_reset_outlined),
            ),
            validator: (v) {
              if (v != _regPassCtrl.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const ValueKey('siya_reg_submit'),
            onPressed: _submitting ? null : _submitRegister,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.app_registration_rounded),
            label: Text(
              _submitting ? 'Submitting...' : 'Register Business Account',
            ),
          ),
        ],
      ),
    );
  }
}
