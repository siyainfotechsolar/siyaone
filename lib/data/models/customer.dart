class Customer {
  final int? id;
  final String name;
  final String mobile;
  final String alternateMobile;
  final String address;
  final String village;
  final String villageCity;
  final String taluka;
  final String district;
  final String consumerNumber;
  final String sanctionLoad;
  final double monthlyUnits;
  final String customerType;
  final String gstNumber;
  final String remarks;
  final String createdAt;
  final String updatedAt;

  static const List<String> customerTypes = [
    'Residential',
    'Commercial',
    'Industrial',
    'Agricultural',
  ];

  const Customer({
    this.id,
    required this.name,
    required this.mobile,
    this.alternateMobile = '',
    this.address = '',
    this.village = '',
    this.villageCity = '',
    this.taluka = '',
    this.district = '',
    this.consumerNumber = '',
    this.sanctionLoad = '',
    this.monthlyUnits = 0,
    this.customerType = 'Residential',
    this.gstNumber = '',
    this.remarks = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  String get effectiveVillage =>
      village.trim().isNotEmpty ? village.trim() : villageCity.trim();

  String get fullAddress {
    final parts = [address, effectiveVillage, taluka, district]
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.join(', ');
  }

  factory Customer.fromMap(Map<String, Object?> map) {
    final villageRaw = (map['village'] as String?) ?? '';
    final legacyCity = (map['village_city'] as String?) ?? '';
    final effectiveV = villageRaw.trim().isNotEmpty ? villageRaw : legacyCity;
    return Customer(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      alternateMobile: (map['alternate_mobile'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      village: effectiveV,
      villageCity: legacyCity.trim().isNotEmpty ? legacyCity : effectiveV,
      taluka: (map['taluka'] as String?) ?? '',
      district: (map['district'] as String?) ?? '',
      consumerNumber: (map['consumer_number'] as String?) ?? '',
      sanctionLoad: (map['sanction_load'] as String?) ?? '',
      monthlyUnits: ((map['monthly_units'] as num?) ?? 0).toDouble(),
      customerType: (map['customer_type'] as String?) ?? 'Residential',
      gstNumber: (map['gst_number'] as String?) ?? '',
      remarks: (map['remarks'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() {
    final v = effectiveVillage;
    return {
      if (id != null) 'id': id,
      'name': name,
      'mobile': mobile,
      'alternate_mobile': alternateMobile,
      'address': address,
      'village': v,
      'village_city': v,
      'taluka': taluka,
      'district': district,
      'consumer_number': consumerNumber,
      'sanction_load': sanctionLoad,
      'monthly_units': monthlyUnits,
      'customer_type': customerType,
      'gst_number': gstNumber,
      'remarks': remarks,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  Customer copyWith({
    int? id,
    String? name,
    String? mobile,
    String? alternateMobile,
    String? address,
    String? village,
    String? villageCity,
    String? taluka,
    String? district,
    String? consumerNumber,
    String? sanctionLoad,
    double? monthlyUnits,
    String? customerType,
    String? gstNumber,
    String? remarks,
    String? createdAt,
    String? updatedAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      alternateMobile: alternateMobile ?? this.alternateMobile,
      address: address ?? this.address,
      village: village ?? this.village,
      villageCity: villageCity ?? this.villageCity,
      taluka: taluka ?? this.taluka,
      district: district ?? this.district,
      consumerNumber: consumerNumber ?? this.consumerNumber,
      sanctionLoad: sanctionLoad ?? this.sanctionLoad,
      monthlyUnits: monthlyUnits ?? this.monthlyUnits,
      customerType: customerType ?? this.customerType,
      gstNumber: gstNumber ?? this.gstNumber,
      remarks: remarks ?? this.remarks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
