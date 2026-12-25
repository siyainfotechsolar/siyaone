import '../../core/constants/solar_presets.dart';

class CompanySettings {
  static const String noLogoSentinel = '__NONE__';
  static const String defaultOwnerMobiles = '8000094676 / 9558385505';
  static const String defaultTagline =
      'Clean Solar Power • Smart Energy Solutions';

  final int id;
  final String companyName;
  final String tagline;
  final String logoPath;
  final String address;
  final String mobile;
  final String whatsappNumber;
  final String email;
  final String gstNumber;
  final String panNumber;
  final String bankName;
  final String accountNumber;
  final String ifscCode;
  final String upiId;
  final String authorizedPersonName;
  final String signaturePath;
  final String termsAndConditions;
  final String updatedAt;

  const CompanySettings({
    this.id = 1,
    required this.companyName,
    this.tagline = defaultTagline,
    this.logoPath = '',
    this.address = '',
    this.mobile = '',
    this.whatsappNumber = '',
    this.email = '',
    this.gstNumber = '',
    this.panNumber = '',
    this.bankName = '',
    this.accountNumber = '',
    this.ifscCode = '',
    this.upiId = '',
    this.authorizedPersonName = '',
    this.signaturePath = '',
    this.termsAndConditions = '',
    this.updatedAt = '',
  });

  bool get isLogoRemoved => logoPath == noLogoSentinel;

  factory CompanySettings.defaults() => CompanySettings(
        id: 1,
        companyName: 'SUNURJA ELECTRICAL AND SOLAR',
        tagline: defaultTagline,
        address: 'KIM STATION ROAD, MAIN BAZAR SURAT',
        mobile: defaultOwnerMobiles,
        whatsappNumber: '8000094676',
        gstNumber: '24FCZPS8557J1ZC',
        panNumber: 'FCZPS8557J',
        bankName: 'PUNJAB NATIONAL BANK (BRANCH: KIM)',
        accountNumber: '5989000100008817',
        ifscCode: 'PUNB0598900',
        authorizedPersonName: 'VIKASH LOATN SAWANT',
        termsAndConditions: SolarPresets.defaultTermsAndConditions,
        updatedAt: DateTime.now().toIso8601String(),
      );

  factory CompanySettings.fromMap(Map<String, Object?> map) {
    return CompanySettings(
      id: (map['id'] as int?) ?? 1,
      companyName:
          (map['company_name'] as String?) ?? SolarPresets.defaultCompanyName,
      tagline: (map['tagline'] as String?) ?? defaultTagline,
      logoPath: (map['logo_path'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      whatsappNumber: (map['whatsapp_number'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      gstNumber: (map['gst_number'] as String?) ?? '',
      panNumber: (map['pan_number'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      accountNumber: (map['account_number'] as String?) ?? '',
      ifscCode: (map['ifsc_code'] as String?) ?? '',
      upiId: (map['upi_id'] as String?) ?? '',
      authorizedPersonName: (map['authorized_person_name'] as String?) ?? '',
      signaturePath: (map['signature_path'] as String?) ?? '',
      termsAndConditions: (map['terms_and_conditions'] as String?) ??
          SolarPresets.defaultTermsAndConditions,
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'company_name': companyName,
        'tagline': tagline,
        'logo_path': logoPath,
        'address': address,
        'mobile': mobile,
        'whatsapp_number': whatsappNumber,
        'email': email,
        'gst_number': gstNumber,
        'pan_number': panNumber,
        'bank_name': bankName,
        'account_number': accountNumber,
        'ifsc_code': ifscCode,
        'upi_id': upiId,
        'authorized_person_name': authorizedPersonName,
        'signature_path': signaturePath,
        'terms_and_conditions': termsAndConditions,
        'updated_at': updatedAt,
      };

  CompanySettings copyWith({
    int? id,
    String? companyName,
    String? tagline,
    String? logoPath,
    String? address,
    String? mobile,
    String? whatsappNumber,
    String? email,
    String? gstNumber,
    String? panNumber,
    String? bankName,
    String? accountNumber,
    String? ifscCode,
    String? upiId,
    String? authorizedPersonName,
    String? signaturePath,
    String? termsAndConditions,
    String? updatedAt,
  }) {
    return CompanySettings(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      tagline: tagline ?? this.tagline,
      logoPath: logoPath ?? this.logoPath,
      address: address ?? this.address,
      mobile: mobile ?? this.mobile,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      email: email ?? this.email,
      gstNumber: gstNumber ?? this.gstNumber,
      panNumber: panNumber ?? this.panNumber,
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      upiId: upiId ?? this.upiId,
      authorizedPersonName: authorizedPersonName ?? this.authorizedPersonName,
      signaturePath: signaturePath ?? this.signaturePath,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
