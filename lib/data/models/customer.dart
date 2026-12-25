class Customer {
  final int? id;
  final String name;
  final String mobile;
  final String address;
  final String villageCity;
  final String district;
  final String consumerNumber;
  final String gstNumber;
  final String createdAt;
  final String updatedAt;

  const Customer({
    this.id,
    required this.name,
    required this.mobile,
    this.address = '',
    this.villageCity = '',
    this.district = '',
    this.consumerNumber = '',
    this.gstNumber = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  String get fullAddress {
    final parts = [address, villageCity, district]
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.join(', ');
  }

  factory Customer.fromMap(Map<String, Object?> map) {
    return Customer(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      villageCity: (map['village_city'] as String?) ?? '',
      district: (map['district'] as String?) ?? '',
      consumerNumber: (map['consumer_number'] as String?) ?? '',
      gstNumber: (map['gst_number'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'mobile': mobile,
        'address': address,
        'village_city': villageCity,
        'district': district,
        'consumer_number': consumerNumber,
        'gst_number': gstNumber,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Customer copyWith({
    int? id,
    String? name,
    String? mobile,
    String? address,
    String? villageCity,
    String? district,
    String? consumerNumber,
    String? gstNumber,
    String? createdAt,
    String? updatedAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      address: address ?? this.address,
      villageCity: villageCity ?? this.villageCity,
      district: district ?? this.district,
      consumerNumber: consumerNumber ?? this.consumerNumber,
      gstNumber: gstNumber ?? this.gstNumber,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
