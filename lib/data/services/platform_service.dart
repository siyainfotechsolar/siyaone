import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/owner_accounts.dart';
import '../../core/constants/app_branding.dart';
import '../models/platform_models.dart';

class PlatformService {
  PlatformService({SupabaseClient? client})
      : _client = client ?? _safeDefaultClient();

  static const String _deviceIdPrefKey = 'siya_solarone_device_id';
  final SupabaseClient? _client;

  static SupabaseClient? _safeDefaultClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  User? get currentAuthUser => _client?.auth.currentUser;

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream<AuthState>.empty();

  SupabaseClient _requireClient() {
    final c = _client;
    if (c == null) {
      throw StateError('Supabase client is not initialized.');
    }
    return c;
  }

  Future<String> _getOrCreateDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_deviceIdPrefKey);
      if (existing != null && existing.isNotEmpty) return existing;
      final generated = const Uuid().v4();
      await prefs.setString(_deviceIdPrefKey, generated);
      return generated;
    } catch (_) {
      return 'device-unknown';
    }
  }

  String get _platformName {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name.toLowerCase();
  }

  Future<AppUpdatePolicy> fetchPublicUpdatePolicy() async {
    final client = _client;
    if (client == null) return const AppUpdatePolicy();
    try {
      final row = await client
          .from('app_update_settings')
          .select()
          .eq('singleton_id', 1)
          .maybeSingle();
      if (row == null) return const AppUpdatePolicy();
      return AppUpdatePolicy.fromJson(row);
    } catch (_) {
      return const AppUpdatePolicy();
    }
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final identifier = email.trim();
    if (identifier.contains('@')) {
      return _requireClient().auth.signInWithPassword(
        email: identifier,
        password: password,
      );
    }

    final normalizedMobile = OwnerAccounts.normalizeMobile(identifier);
    if (normalizedMobile.length != 10) {
      throw const AuthException(
        'Enter a valid email address or 10-digit mobile number.',
      );
    }

    try {
      final res = await _requireClient().functions.invoke(
        'mobile-login',
        body: {
          'mobile': normalizedMobile,
          'password': password,
        },
      );
      final data = res.data;
      if (data is! Map) {
        throw const AuthException('Unable to verify mobile login.');
      }
      final errMsg = data['error']?.toString();
      if (errMsg != null && errMsg.isNotEmpty) {
        throw AuthException(errMsg, statusCode: '${res.status}');
      }
      final refreshToken = data['refresh_token']?.toString() ?? '';
      final accessToken = data['access_token']?.toString() ?? '';
      if (refreshToken.isEmpty) {
        throw const AuthException('Invalid mobile number or password.');
      }
      return await _requireClient().auth.setSession(
        refreshToken,
        accessToken: accessToken.isEmpty ? null : accessToken,
      );
    } on FunctionException catch (e) {
      final details = e.details;
      final serverMessage =
          details is Map ? details['error']?.toString() : null;
      throw AuthException(
        (serverMessage != null && serverMessage.isNotEmpty)
            ? serverMessage
            : (e.reasonPhrase ?? 'Invalid mobile number or password.'),
        statusCode: '${e.status}',
      );
    }
  }

  Future<AuthResponse> registerSubVendor({
    required String businessName,
    required String ownerName,
    required String mobile,
    required String email,
    required String address,
    required String gstin,
    required String password,
  }) async {
    return _requireClient().auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'business_name': businessName.trim(),
        'owner_name': ownerName.trim(),
        'mobile': mobile.trim(),
        'address': address.trim(),
        'gstin': gstin.trim().toUpperCase(),
      },
    );
  }

  Future<void> signOut() async {
    await _client?.auth.signOut();
  }

  Future<SessionContext> fetchSessionContext() async {
    final client = _requireClient();
    final deviceId = await _getOrCreateDeviceId();
    final res = await client.rpc(
      'record_login_and_get_session_context',
      params: {
        'p_device_id': deviceId,
        'p_platform': _platformName,
        'p_app_version': AppBranding.currentVersion,
      },
    );
    final map = Map<String, dynamic>.from(res as Map);
    final userMap = map['user'] as Map<String, dynamic>?;
    if (userMap == null) {
      throw StateError('User profile not found. Please contact SIYA INFOTECH.');
    }
    final profileMap = map['profile'] as Map<String, dynamic>?;
    final subMap = map['subscription'] as Map<String, dynamic>?;
    final updateMap = map['update_settings'] as Map<String, dynamic>?;

    return SessionContext(
      user: AppUserProfile.fromJson(userMap),
      vendorProfile:
          profileMap != null ? VendorProfile.fromJson(profileMap) : null,
      subscription:
          subMap != null ? VendorSubscription.fromJson(subMap) : null,
      updatePolicy: updateMap != null
          ? AppUpdatePolicy.fromJson(updateMap)
          : const AppUpdatePolicy(),
    );
  }

  Future<List<PlatformNotification>> fetchMyNotifications() async {
    final client = _requireClient();
    final rows = await client
        .from('notifications')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(PlatformNotification.fromJson)
        .toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    final client = _requireClient();
    await client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  // ---------------------------------------------------------------------------
  // Super Admin Operations (SIYA INFOTECH)
  // ---------------------------------------------------------------------------

  Future<List<AdminVendorSummary>> adminListVendors() async {
    final client = _requireClient();
    final userRows = await client
        .from('app_users')
        .select()
        .eq('role', 'sub_vendor')
        .order('created_at', ascending: false);

    final profileRows = await client.from('vendor_profiles').select();
    final subRows = await client
        .from('subscriptions')
        .select()
        .order('expiry_date', ascending: false);

    final profileMap = <String, VendorProfile>{};
    for (final row in (profileRows as List<dynamic>).cast<Map<String, dynamic>>()) {
      final p = VendorProfile.fromJson(row);
      profileMap[p.vendorId] = p;
    }

    final subMap = <String, VendorSubscription>{};
    for (final row in (subRows as List<dynamic>).cast<Map<String, dynamic>>()) {
      final s = VendorSubscription.fromJson(row);
      subMap.putIfAbsent(s.vendorId, () => s);
    }

    return (userRows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map((row) {
          final user = AppUserProfile.fromJson(row);
          return AdminVendorSummary(
            user: user,
            profile: profileMap[user.id],
            latestSubscription: subMap[user.id],
          );
        })
        .toList();
  }

  Future<void> adminUpdateVendorStatus({
    required String vendorId,
    required AccountStatus status,
    String reason = '',
    bool assignTrialIfMissing = false,
  }) async {
    final client = _requireClient();
    await client.from('app_users').update({
      'status': status.value,
      'status_reason': reason.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', vendorId);

    if (assignTrialIfMissing &&
        (status == AccountStatus.active || status == AccountStatus.approved)) {
      final existingSubs = await client
          .from('subscriptions')
          .select('id')
          .eq('vendor_id', vendorId)
          .limit(1);
      if ((existingSubs as List<dynamic>).isEmpty) {
        final plans = await adminListPlans();
        final trial = plans.where((p) => p.billingCycle == 'trial').firstOrNull;
        final days = trial?.durationDays ?? 14;
        final now = DateTime.now().toUtc();
        await client.from('subscriptions').insert({
          'vendor_id': vendorId,
          'plan_id': trial?.id,
          'plan_name': trial?.name ?? '14-Day Free Trial',
          'price': trial?.price ?? 0,
          'start_date': now.toIso8601String(),
          'expiry_date': now.add(Duration(days: days)).toIso8601String(),
          'status': 'trial',
          'notes': 'Auto-assigned on approval',
        });
      }
    }

    await _logAudit(
      action: 'vendor_status_${status.value}',
      targetType: 'app_users',
      targetId: vendorId,
      details: {'status': status.value, 'reason': reason.trim()},
    );
  }

  Future<void> adminCreateSubVendor({
    required String businessName,
    required String ownerName,
    required String mobile,
    required String email,
    String address = '',
    String gstin = '',
    required String password,
    AccountStatus initialStatus = AccountStatus.active,
    SubscriptionPlan? plan,
    String paymentMode = 'UPI',
    String referenceNote = '',
  }) async {
    final client = _requireClient();
    final res = await client.functions.invoke(
      'admin-create-sub-vendor',
      body: {
        'business_name': businessName.trim(),
        'owner_name': ownerName.trim(),
        'mobile': mobile.trim(),
        'email': email.trim(),
        'address': address.trim(),
        'gstin': gstin.trim().toUpperCase(),
        'password': password,
        'status': initialStatus.value,
        if (plan != null) ...{
          'plan_id': plan.id,
          'plan_name': plan.name,
          'price': plan.price,
          'duration_days': plan.durationDays,
          'payment_mode': paymentMode,
          'reference_note': referenceNote.trim(),
        },
      },
    );
    if (res.status >= 400) {
      final data = res.data;
      final errMsg = data is Map && data['error'] != null
          ? '${data['error']}'
          : 'Failed to create Sub Vendor (${res.status})';
      throw StateError(errMsg);
    }
    if (res.data is Map && (res.data as Map)['error'] != null) {
      throw StateError('${(res.data as Map)['error']}');
    }
  }

  Future<List<SubscriptionPlan>> adminListPlans() async {
    final client = _requireClient();
    final rows = await client
        .from('subscription_plans')
        .select()
        .order('duration_days', ascending: true);
    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(SubscriptionPlan.fromJson)
        .toList();
  }

  Future<void> adminSavePlan({
    String? id,
    required String name,
    required String billingCycle,
    required int durationDays,
    required double price,
    String description = '',
    bool isActive = true,
  }) async {
    final client = _requireClient();
    final payload = {
      'name': name.trim(),
      'billing_cycle': billingCycle,
      'duration_days': durationDays,
      'price': price,
      'description': description.trim(),
      'is_active': isActive,
    };
    if (id == null) {
      await client.from('subscription_plans').insert(payload);
    } else {
      await client.from('subscription_plans').update(payload).eq('id', id);
    }
    await _logAudit(
      action: id == null ? 'create_plan' : 'update_plan',
      targetType: 'subscription_plans',
      targetId: id ?? name,
      details: payload,
    );
  }

  Future<void> adminAssignOrRenewSubscription({
    required String vendorId,
    required String planName,
    String? planId,
    required double price,
    required int durationDays,
    required String subscriptionStatus,
    required String paymentMode,
    String referenceNote = '',
    bool extendFromExistingExpiry = false,
  }) async {
    final client = _requireClient();
    final now = DateTime.now().toUtc();
    DateTime start = now;

    if (extendFromExistingExpiry) {
      final latest = await client
          .from('subscriptions')
          .select()
          .eq('vendor_id', vendorId)
          .order('expiry_date', ascending: false)
          .limit(1)
          .maybeSingle();
      if (latest != null) {
        final prevExpiry = DateTime.tryParse(
          (latest['expiry_date'] as String?) ?? '',
        );
        if (prevExpiry != null && prevExpiry.isAfter(now)) {
          start = prevExpiry;
        }
      }
    }

    final expiry = start.add(Duration(days: durationDays));
    final insertedSub = await client
        .from('subscriptions')
        .insert({
          'vendor_id': vendorId,
          'plan_id': planId,
          'plan_name': planName.trim(),
          'price': price,
          'start_date': now.toIso8601String(),
          'expiry_date': expiry.toIso8601String(),
          'status': subscriptionStatus,
          'notes': referenceNote.trim(),
        })
        .select()
        .single();

    if (price > 0) {
      await client.from('subscription_payments').insert({
        'vendor_id': vendorId,
        'subscription_id': insertedSub['id'],
        'plan_name': planName.trim(),
        'amount': price,
        'payment_date': now.toIso8601String(),
        'payment_mode': paymentMode,
        'reference_note': referenceNote.trim(),
        'recorded_by': currentAuthUser?.id,
      });
    }

    await client.from('app_users').update({
      'status': 'active',
      'status_reason': '',
      'updated_at': now.toIso8601String(),
    }).eq('id', vendorId);

    await _logAudit(
      action: 'assign_subscription',
      targetType: 'subscriptions',
      targetId: vendorId,
      details: {
        'plan_name': planName,
        'price': price,
        'duration_days': durationDays,
        'expiry_date': expiry.toIso8601String(),
      },
    );
  }

  Future<List<SubscriptionPayment>> adminListVendorPayments(
    String vendorId,
  ) async {
    final client = _requireClient();
    final rows = await client
        .from('subscription_payments')
        .select()
        .eq('vendor_id', vendorId)
        .order('payment_date', ascending: false);
    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(SubscriptionPayment.fromJson)
        .toList();
  }

  Future<List<AppVersionRecord>> adminListVersions() async {
    final client = _requireClient();
    final rows = await client
        .from('app_versions')
        .select()
        .order('version_code', ascending: false);
    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(AppVersionRecord.fromJson)
        .toList();
  }

  Future<void> adminPublishVersionAndPolicy({
    required String latestVersion,
    required int latestVersionCode,
    required String minimumSupportedVersion,
    required int minimumVersionCode,
    required bool forceUpdate,
    required bool optionalUpdate,
    required String apkDownloadUrl,
    required String releaseNotes,
    required bool maintenanceMode,
    required String maintenanceMessage,
    required String supportPhone,
    required String supportEmail,
    required String supportWhatsapp,
  }) async {
    final client = _requireClient();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await client.from('app_versions').upsert(
      {
        'version_name': latestVersion.trim(),
        'version_code': latestVersionCode,
        'apk_download_url': apkDownloadUrl.trim(),
        'release_notes': releaseNotes.trim(),
        'release_date': nowIso,
        'is_active': true,
        'created_by': currentAuthUser?.id,
      },
      onConflict: 'version_code',
    );

    await client.from('app_update_settings').update({
      'latest_version': latestVersion.trim(),
      'latest_version_code': latestVersionCode,
      'minimum_supported_version': minimumSupportedVersion.trim(),
      'minimum_version_code': minimumVersionCode,
      'force_update': forceUpdate,
      'optional_update': optionalUpdate,
      'apk_download_url': apkDownloadUrl.trim(),
      'release_notes': releaseNotes.trim(),
      'release_date': nowIso,
      'maintenance_mode': maintenanceMode,
      'maintenance_message': maintenanceMessage.trim(),
      'support_phone': supportPhone.trim(),
      'support_email': supportEmail.trim(),
      'support_whatsapp': supportWhatsapp.trim(),
      'updated_at': nowIso,
    }).eq('singleton_id', 1);

    await _logAudit(
      action: 'update_app_policy',
      targetType: 'app_update_settings',
      targetId: '$latestVersion ($latestVersionCode)',
      details: {
        'force_update': forceUpdate,
        'optional_update': optionalUpdate,
        'maintenance_mode': maintenanceMode,
      },
    );
  }

  Future<void> adminSendNotification({
    String? targetVendorId,
    required String title,
    required String message,
    String type = 'general',
  }) async {
    final client = _requireClient();
    await client.from('notifications').insert({
      'target_vendor_id': targetVendorId,
      'title': title.trim(),
      'message': message.trim(),
      'type': type,
      'created_by': currentAuthUser?.id,
    });
    await _logAudit(
      action: 'send_notification',
      targetType: 'notifications',
      targetId: targetVendorId ?? 'broadcast',
      details: {'title': title.trim(), 'type': type},
    );
  }

  Future<List<AuditLogEntry>> adminListAuditLogs() async {
    final client = _requireClient();
    final rows = await client
        .from('audit_logs')
        .select()
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(AuditLogEntry.fromJson)
        .toList();
  }

  Future<void> _logAudit({
    required String action,
    required String targetType,
    required String targetId,
    Map<String, dynamic> details = const {},
  }) async {
    final client = _client;
    if (client == null || currentAuthUser == null) return;
    try {
      await client.from('audit_logs').insert({
        'actor_user_id': currentAuthUser!.id,
        'actor_email': currentAuthUser!.email ?? '',
        'action': action,
        'target_type': targetType,
        'target_id': targetId,
        'details': details,
      });
    } catch (_) {}
  }
}
