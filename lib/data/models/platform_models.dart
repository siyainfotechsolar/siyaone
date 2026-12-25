import '../../core/constants/app_branding.dart';

enum AppUserRole {
  superAdmin('super_admin'),
  subVendor('sub_vendor');

  const AppUserRole(this.value);
  final String value;

  static AppUserRole fromString(String? raw) {
    return raw == 'super_admin'
        ? AppUserRole.superAdmin
        : AppUserRole.subVendor;
  }
}

enum AccountStatus {
  pending('pending', 'Pending Approval'),
  approved('approved', 'Approved'),
  active('active', 'Active'),
  inactive('inactive', 'Inactive'),
  suspended('suspended', 'Suspended'),
  expired('expired', 'Expired'),
  rejected('rejected', 'Rejected');

  const AccountStatus(this.value, this.label);
  final String value;
  final String label;

  bool get canAccessApp =>
      this == AccountStatus.approved || this == AccountStatus.active;

  static AccountStatus fromString(String? raw) {
    for (final s in values) {
      if (s.value == raw) return s;
    }
    return AccountStatus.pending;
  }
}

class AppUserProfile {
  final String id;
  final AppUserRole role;
  final String email;
  final String fullName;
  final String mobile;
  final AccountStatus status;
  final String statusReason;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;

  const AppUserProfile({
    required this.id,
    required this.role,
    required this.email,
    this.fullName = '',
    this.mobile = '',
    this.status = AccountStatus.pending,
    this.statusReason = '',
    this.lastLoginAt,
    this.createdAt,
  });

  factory AppUserProfile.fromJson(Map<String, dynamic> map) {
    return AppUserProfile(
      id: (map['id'] as String?) ?? '',
      role: AppUserRole.fromString(map['role'] as String?),
      email: (map['email'] as String?) ?? '',
      fullName: (map['full_name'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      status: AccountStatus.fromString(map['status'] as String?),
      statusReason: (map['status_reason'] as String?) ?? '',
      lastLoginAt: _parseDate(map['last_login_at']),
      createdAt: _parseDate(map['created_at']),
    );
  }
}

class VendorProfile {
  final String vendorId;
  final String businessName;
  final String ownerName;
  final String mobile;
  final String email;
  final String address;
  final String gstin;
  final String pan;
  final String tagline;
  final String logoUrl;
  final String signatureUrl;
  final String whatsappNumber;
  final String bankName;
  final String accountNumber;
  final String ifscCode;
  final String upiId;
  final String authorizedPersonName;
  final String proposalTerms;
  final String invoiceTerms;

  const VendorProfile({
    required this.vendorId,
    required this.businessName,
    required this.ownerName,
    this.mobile = '',
    this.email = '',
    this.address = '',
    this.gstin = '',
    this.pan = '',
    this.tagline = 'Clean Solar Power • Smart Energy Solutions',
    this.logoUrl = '',
    this.signatureUrl = '',
    this.whatsappNumber = '',
    this.bankName = '',
    this.accountNumber = '',
    this.ifscCode = '',
    this.upiId = '',
    this.authorizedPersonName = '',
    this.proposalTerms = '',
    this.invoiceTerms = '',
  });

  factory VendorProfile.fromJson(Map<String, dynamic> map) {
    return VendorProfile(
      vendorId: (map['vendor_id'] as String?) ?? '',
      businessName: (map['business_name'] as String?) ?? '',
      ownerName: (map['owner_name'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      gstin: (map['gstin'] as String?) ?? '',
      pan: (map['pan'] as String?) ?? '',
      tagline: (map['tagline'] as String?) ??
          'Clean Solar Power • Smart Energy Solutions',
      logoUrl: (map['logo_url'] as String?) ?? '',
      signatureUrl: (map['signature_url'] as String?) ?? '',
      whatsappNumber: (map['whatsapp_number'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      accountNumber: (map['account_number'] as String?) ?? '',
      ifscCode: (map['ifsc_code'] as String?) ?? '',
      upiId: (map['upi_id'] as String?) ?? '',
      authorizedPersonName: (map['authorized_person_name'] as String?) ?? '',
      proposalTerms: (map['proposal_terms'] as String?) ?? '',
      invoiceTerms: (map['invoice_terms'] as String?) ?? '',
    );
  }
}

class SubscriptionPlan {
  final String id;
  final String name;
  final String billingCycle;
  final int durationDays;
  final double price;
  final String description;
  final bool isActive;

  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.billingCycle,
    required this.durationDays,
    required this.price,
    this.description = '',
    this.isActive = true,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> map) {
    return SubscriptionPlan(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      billingCycle: (map['billing_cycle'] as String?) ?? 'monthly',
      durationDays: (map['duration_days'] as int?) ?? 30,
      price: ((map['price'] as num?) ?? 0).toDouble(),
      description: (map['description'] as String?) ?? '',
      isActive: (map['is_active'] as bool?) ?? true,
    );
  }
}

class VendorSubscription {
  final String id;
  final String vendorId;
  final String? planId;
  final String planName;
  final double price;
  final DateTime startDate;
  final DateTime expiryDate;
  final String status;
  final String notes;

  const VendorSubscription({
    required this.id,
    required this.vendorId,
    this.planId,
    required this.planName,
    required this.price,
    required this.startDate,
    required this.expiryDate,
    required this.status,
    this.notes = '',
  });

  bool get isValidNow =>
      (status == 'trial' || status == 'active') &&
      expiryDate.isAfter(DateTime.now().toUtc());

  int get daysRemaining =>
      expiryDate.difference(DateTime.now().toUtc()).inDays;

  factory VendorSubscription.fromJson(Map<String, dynamic> map) {
    return VendorSubscription(
      id: (map['id'] as String?) ?? '',
      vendorId: (map['vendor_id'] as String?) ?? '',
      planId: map['plan_id'] as String?,
      planName: (map['plan_name'] as String?) ?? '',
      price: ((map['price'] as num?) ?? 0).toDouble(),
      startDate: _parseDate(map['start_date']) ?? DateTime.now(),
      expiryDate: _parseDate(map['expiry_date']) ?? DateTime.now(),
      status: (map['status'] as String?) ?? 'expired',
      notes: (map['notes'] as String?) ?? '',
    );
  }
}

class SubscriptionPayment {
  final String id;
  final String vendorId;
  final String? subscriptionId;
  final String planName;
  final double amount;
  final DateTime paymentDate;
  final String paymentMode;
  final String referenceNote;

  const SubscriptionPayment({
    required this.id,
    required this.vendorId,
    this.subscriptionId,
    required this.planName,
    required this.amount,
    required this.paymentDate,
    required this.paymentMode,
    this.referenceNote = '',
  });

  factory SubscriptionPayment.fromJson(Map<String, dynamic> map) {
    return SubscriptionPayment(
      id: (map['id'] as String?) ?? '',
      vendorId: (map['vendor_id'] as String?) ?? '',
      subscriptionId: map['subscription_id'] as String?,
      planName: (map['plan_name'] as String?) ?? '',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      paymentDate: _parseDate(map['payment_date']) ?? DateTime.now(),
      paymentMode: (map['payment_mode'] as String?) ?? 'UPI',
      referenceNote: (map['reference_note'] as String?) ?? '',
    );
  }
}

class AppVersionRecord {
  final String id;
  final String versionName;
  final int versionCode;
  final String apkDownloadUrl;
  final String releaseNotes;
  final DateTime releaseDate;
  final bool isActive;

  const AppVersionRecord({
    required this.id,
    required this.versionName,
    required this.versionCode,
    this.apkDownloadUrl = '',
    this.releaseNotes = '',
    required this.releaseDate,
    this.isActive = true,
  });

  factory AppVersionRecord.fromJson(Map<String, dynamic> map) {
    return AppVersionRecord(
      id: (map['id'] as String?) ?? '',
      versionName: (map['version_name'] as String?) ?? '1.0.0',
      versionCode: (map['version_code'] as int?) ?? 1,
      apkDownloadUrl: (map['apk_download_url'] as String?) ?? '',
      releaseNotes: (map['release_notes'] as String?) ?? '',
      releaseDate: _parseDate(map['release_date']) ?? DateTime.now(),
      isActive: (map['is_active'] as bool?) ?? true,
    );
  }
}

class AppUpdatePolicy {
  final String currentVersion;
  final String latestVersion;
  final String minimumSupportedVersion;
  final int latestVersionCode;
  final int minimumVersionCode;
  final bool forceUpdate;
  final bool optionalUpdate;
  final String apkDownloadUrl;
  final String releaseNotes;
  final DateTime? releaseDate;
  final bool maintenanceMode;
  final String maintenanceMessage;
  final String supportPhone;
  final String supportEmail;
  final String supportWhatsapp;

  const AppUpdatePolicy({
    this.currentVersion = AppBranding.currentVersion,
    this.latestVersion = AppBranding.currentVersion,
    this.minimumSupportedVersion = AppBranding.currentVersion,
    this.latestVersionCode = AppBranding.currentVersionCode,
    this.minimumVersionCode = AppBranding.currentVersionCode,
    this.forceUpdate = false,
    this.optionalUpdate = false,
    this.apkDownloadUrl = '',
    this.releaseNotes = '',
    this.releaseDate,
    this.maintenanceMode = false,
    this.maintenanceMessage =
        'SIYA SOLARONE is under scheduled maintenance. Please check back shortly.',
    this.supportPhone = '',
    this.supportEmail = '',
    this.supportWhatsapp = '',
  });

  bool isForceUpdateRequired({
    int installedVersionCode = AppBranding.currentVersionCode,
  }) {
    if (installedVersionCode < minimumVersionCode) return true;
    return forceUpdate && installedVersionCode < latestVersionCode;
  }

  bool isOptionalUpdateAvailable({
    int installedVersionCode = AppBranding.currentVersionCode,
  }) {
    if (isForceUpdateRequired(installedVersionCode: installedVersionCode)) {
      return false;
    }
    if (installedVersionCode >= latestVersionCode) return false;
    return optionalUpdate || installedVersionCode < latestVersionCode;
  }

  factory AppUpdatePolicy.fromJson(Map<String, dynamic> map) {
    return AppUpdatePolicy(
      currentVersion: (map['current_version'] as String?) ?? '1.0.0',
      latestVersion: (map['latest_version'] as String?) ?? '1.0.0',
      minimumSupportedVersion:
          (map['minimum_supported_version'] as String?) ?? '1.0.0',
      latestVersionCode: (map['latest_version_code'] as int?) ?? 1,
      minimumVersionCode: (map['minimum_version_code'] as int?) ?? 1,
      forceUpdate: (map['force_update'] as bool?) ?? false,
      optionalUpdate: (map['optional_update'] as bool?) ?? false,
      apkDownloadUrl: (map['apk_download_url'] as String?) ?? '',
      releaseNotes: (map['release_notes'] as String?) ?? '',
      releaseDate: _parseDate(map['release_date']),
      maintenanceMode: (map['maintenance_mode'] as bool?) ?? false,
      maintenanceMessage: (map['maintenance_message'] as String?) ??
          'SIYA SOLARONE is under scheduled maintenance.',
      supportPhone: (map['support_phone'] as String?) ?? '',
      supportEmail: (map['support_email'] as String?) ?? '',
      supportWhatsapp: (map['support_whatsapp'] as String?) ?? '',
    );
  }
}

class PlatformNotification {
  final String id;
  final String? targetVendorId;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;

  const PlatformNotification({
    required this.id,
    this.targetVendorId,
    required this.title,
    required this.message,
    this.type = 'general',
    this.isRead = false,
    required this.createdAt,
  });

  factory PlatformNotification.fromJson(Map<String, dynamic> map) {
    return PlatformNotification(
      id: (map['id'] as String?) ?? '',
      targetVendorId: map['target_vendor_id'] as String?,
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'general',
      isRead: (map['is_read'] as bool?) ?? false,
      createdAt: _parseDate(map['created_at']) ?? DateTime.now(),
    );
  }
}

class AuditLogEntry {
  final String id;
  final String actorEmail;
  final String action;
  final String targetType;
  final String targetId;
  final Map<String, dynamic> details;
  final DateTime createdAt;

  const AuditLogEntry({
    required this.id,
    this.actorEmail = '',
    required this.action,
    this.targetType = '',
    this.targetId = '',
    this.details = const {},
    required this.createdAt,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> map) {
    return AuditLogEntry(
      id: (map['id'] as String?) ?? '',
      actorEmail: (map['actor_email'] as String?) ?? '',
      action: (map['action'] as String?) ?? '',
      targetType: (map['target_type'] as String?) ?? '',
      targetId: (map['target_id'] as String?) ?? '',
      details: (map['details'] as Map<String, dynamic>?) ?? const {},
      createdAt: _parseDate(map['created_at']) ?? DateTime.now(),
    );
  }
}

class AdminVendorSummary {
  final AppUserProfile user;
  final VendorProfile? profile;
  final VendorSubscription? latestSubscription;

  const AdminVendorSummary({
    required this.user,
    this.profile,
    this.latestSubscription,
  });
}

class SessionContext {
  final AppUserProfile user;
  final VendorProfile? vendorProfile;
  final VendorSubscription? subscription;
  final AppUpdatePolicy updatePolicy;

  const SessionContext({
    required this.user,
    this.vendorProfile,
    this.subscription,
    required this.updatePolicy,
  });

  bool get isSuperAdmin => user.role == AppUserRole.superAdmin;

  bool get isSubVendorBlocked {
    if (isSuperAdmin) return false;
    if (!user.status.canAccessApp) return true;
    if (subscription == null || !subscription!.isValidNow) return true;
    return false;
  }
}

DateTime? _parseDate(Object? raw) {
  if (raw is String && raw.trim().isNotEmpty) {
    return DateTime.tryParse(raw.trim());
  }
  return null;
}
