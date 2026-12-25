class OwnerAccount {
  final String name;
  final String mobile;
  final String authEmail;

  const OwnerAccount({
    required this.name,
    required this.mobile,
    required this.authEmail,
  });
}

class OwnerAccounts {
  OwnerAccounts._();

  static const List<OwnerAccount> allowed = [
    OwnerAccount(
      name: 'VIKAS',
      mobile: '8000094676',
      authEmail: '8000094676@sunurja.local',
    ),
    OwnerAccount(
      name: 'KEVAL',
      mobile: '9558385505',
      authEmail: '9558385505@sunurja.local',
    ),
  ];

  /// Normalizes a typed Indian mobile number (strips spaces, dashes, +91/91/0).
  static String normalizeMobile(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return digits;
  }

  static OwnerAccount? findByMobile(String rawMobile) {
    final normalized = normalizeMobile(rawMobile);
    for (final owner in allowed) {
      if (owner.mobile == normalized) return owner;
    }
    return null;
  }

  static OwnerAccount? findByEmail(String? email) {
    if (email == null) return null;
    final normalized = email.trim().toLowerCase();
    for (final owner in allowed) {
      if (owner.authEmail.toLowerCase() == normalized) return owner;
    }
    return null;
  }
}
