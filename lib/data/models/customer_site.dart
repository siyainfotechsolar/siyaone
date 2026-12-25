import 'dart:convert';
import 'dart:math' as math;

class ElectricalMaterialItem {
  final String name;
  final String specification;
  final double quantity;
  final String unit;
  final double rate;

  const ElectricalMaterialItem({
    required this.name,
    this.specification = '',
    this.quantity = 0,
    this.unit = 'Nos',
    this.rate = 0,
  });

  double get amount => double.parse((quantity * rate).toStringAsFixed(2));

  factory ElectricalMaterialItem.fromJson(Map<String, dynamic> json) {
    return ElectricalMaterialItem(
      name: (json['name'] as String?) ?? '',
      specification: (json['specification'] as String?) ?? '',
      quantity: ((json['quantity'] as num?) ?? 0).toDouble(),
      unit: (json['unit'] as String?) ?? 'Nos',
      rate: ((json['rate'] as num?) ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'specification': specification,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'amount': amount,
      };

  ElectricalMaterialItem copyWith({
    String? name,
    String? specification,
    double? quantity,
    String? unit,
    double? rate,
  }) {
    return ElectricalMaterialItem(
      name: name ?? this.name,
      specification: specification ?? this.specification,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      rate: rate ?? this.rate,
    );
  }

  static List<ElectricalMaterialItem> defaultChecklist() => const [
        ElectricalMaterialItem(
          name: 'DC Cable',
          specification: '4 sq.mm UV Solar Cable (Red + Black)',
          quantity: 40,
          unit: 'Mtr',
          rate: 55,
        ),
        ElectricalMaterialItem(
          name: 'AC Cable',
          specification: 'Armoured / Flexible AC Cable',
          quantity: 20,
          unit: 'Mtr',
          rate: 110,
        ),
        ElectricalMaterialItem(
          name: 'ACDB / DCDB',
          specification: 'With SPD, MCB & Fuse Protection',
          quantity: 1,
          unit: 'Set',
          rate: 4500,
        ),
        ElectricalMaterialItem(
          name: 'Earthing',
          specification: 'GI / Copper Chemical Earthing Kit',
          quantity: 3,
          unit: 'Set',
          rate: 1800,
        ),
        ElectricalMaterialItem(
          name: 'Lightning Arrester',
          specification: 'ESE / Conventional LA Spike + Down Conductor',
          quantity: 1,
          unit: 'Set',
          rate: 2500,
        ),
        ElectricalMaterialItem(
          name: 'MC4 Connectors',
          specification: 'IP68 Male/Female Pair',
          quantity: 4,
          unit: 'Pair',
          rate: 120,
        ),
        ElectricalMaterialItem(
          name: 'Cable Tray / Conduit',
          specification: 'PVC / GI Conduit & Saddles',
          quantity: 1,
          unit: 'Lot',
          rate: 1500,
        ),
        ElectricalMaterialItem(
          name: 'Other Materials',
          specification: 'Lugs, Glands, Ferrules, Fasteners',
          quantity: 1,
          unit: 'Lot',
          rate: 1000,
        ),
      ];
}

class CustomerSite {
  static const List<String> roofTypes = ['RCC', 'Tin Shed', 'Ground Mount'];
  static const List<String> siteStatuses = ['Running', 'Completed', 'Pending'];

  final int? id;
  final int customerId;
  final String customerName;
  final String siteName;
  final String siteAddress;
  final double? gpsLat;
  final double? gpsLng;
  final String gpsAddress;
  final String roofType;
  final double roofLength;
  final double roofWidth;
  final List<String> photoUrls;
  final double proposedCapacityKw;

  // Solar Panel Calculation
  final String panelBrand;
  final String panelModel;
  final double panelWattage;
  final int panelQuantity;
  final double totalDcKw;

  // Inverter Details
  final String inverterBrand;
  final String inverterModel;
  final String inverterAcKw;
  final int inverterQuantity;

  // Structure Calculation
  final double giPipe40x40;
  final double giPipe80x40;
  final double rafterLength;
  final double purlinLength;
  final int purlinQty;
  final double structureHeight;
  final double panelGap;
  final double totalPipeQty;
  final double estimatedPipeWeight;
  final double structureCost;

  // Electrical Material BOM
  final List<ElectricalMaterialItem> electricalMaterials;

  // Site Cost Breakdown
  final double materialCost;
  final double labourCost;
  final double transportCost;
  final double installationCost;
  final double otherCost;
  final double totalSiteCost;
  final double agreedAmount;

  final String siteStatus;
  final String notes;
  final String createdAt;
  final String updatedAt;

  const CustomerSite({
    this.id,
    required this.customerId,
    this.customerName = '',
    required this.siteName,
    this.siteAddress = '',
    this.gpsLat,
    this.gpsLng,
    this.gpsAddress = '',
    this.roofType = 'RCC',
    this.roofLength = 0,
    this.roofWidth = 0,
    this.photoUrls = const [],
    this.proposedCapacityKw = 0,
    this.panelBrand = '',
    this.panelModel = '',
    this.panelWattage = 0,
    this.panelQuantity = 0,
    this.totalDcKw = 0,
    this.inverterBrand = '',
    this.inverterModel = '',
    this.inverterAcKw = '',
    this.inverterQuantity = 1,
    this.giPipe40x40 = 0,
    this.giPipe80x40 = 0,
    this.rafterLength = 0,
    this.purlinLength = 0,
    this.purlinQty = 0,
    this.structureHeight = 0,
    this.panelGap = 0,
    this.totalPipeQty = 0,
    this.estimatedPipeWeight = 0,
    this.structureCost = 0,
    this.electricalMaterials = const [],
    this.materialCost = 0,
    this.labourCost = 0,
    this.transportCost = 0,
    this.installationCost = 0,
    this.otherCost = 0,
    this.totalSiteCost = 0,
    this.agreedAmount = 0,
    this.siteStatus = 'Running',
    this.notes = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  /// Formula from Section 8: Total DC Capacity = Panel Wattage * Panel Quantity / 1000.
  static double calculateTotalDcKw(double wattage, int quantity) {
    if (wattage <= 0 || quantity <= 0) return 0;
    return double.parse(((wattage * quantity) / 1000.0).toStringAsFixed(3));
  }

  /// Calculates estimated structure pipe quantities & weight from actual roof/array measurements.
  /// All returned values can be manually adjusted by the user before saving.
  static ({
    double rafterLength,
    double purlinLength,
    int purlinQty,
    double giPipe40x40,
    double giPipe80x40,
    double totalPipeQty,
    double estimatedPipeWeight,
    double structureCost,
  }) estimateStructureFromSite({
    required String roofType,
    required double roofLengthFt,
    required double roofWidthFt,
    required int panelQty,
    required double structureHeightFt,
    required double panelGapIn,
    double costPerKg = 92,
  }) {
    final safePanels = math.max(1, panelQty);
    // Standard 540-600Wp panel width ~ 3.72 ft + user-specified gap in inches
    final panelWidthFt = 3.72 + (math.max(0, panelGapIn) / 12.0);
    final arraySpanFt = roofLengthFt > 0
        ? math.min(roofLengthFt, safePanels * panelWidthFt)
        : safePanels * panelWidthFt;
    final depthFt = roofWidthFt > 0 ? math.min(roofWidthFt, 7.6) : 7.5;
    final heightFt = structureHeightFt > 0 ? structureHeightFt : (roofType == 'Tin Shed' ? 1.5 : 4.5);

    // Purlin runs horizontally across panels; single portrait row needs 2 purlins, wide array adds 2 per extra row
    final rows = roofLengthFt > 0
        ? math.max(1, (safePanels * panelWidthFt / math.max(6, roofLengthFt)).ceil())
        : 1;
    final purlinQty = rows * 2;
    final purlinLenEach = double.parse((arraySpanFt / math.max(1, rows)).toStringAsFixed(2));
    final rafterLenEach = double.parse((depthFt + 0.5).toStringAsFixed(2));

    // Standard GI pipe length = 20 ft (6m)
    final legSpacingFt = roofType == 'Tin Shed' ? 6.0 : 8.0;
    final columnPairs = math.max(2, (purlinLenEach / legSpacingFt).ceil() + 1) * rows;

    // 40x40 purlins + braces
    final total40x40Ft = (purlinQty * purlinLenEach) + (roofType == 'Tin Shed' ? 0 : columnPairs * 3.0);
    final gi40x40Pipes = double.parse((total40x40Ft / 20.0).toStringAsFixed(2));

    // 80x40 rafters + vertical legs (reduced for Tin Shed short legs)
    final legTotalFt = columnPairs * 2 * heightFt;
    final rafterTotalFt = columnPairs * rafterLenEach;
    final total80x40Ft = legTotalFt + rafterTotalFt;
    final gi80x40Pipes = double.parse((total80x40Ft / 20.0).toStringAsFixed(2));

    final totalPipes = double.parse((gi40x40Pipes + gi80x40Pipes).toStringAsFixed(2));
    // Approx weight per 20ft GI pipe: 40x40 (2mm) ~ 15kg, 80x40 (2mm) ~ 23kg
    final weightKg = double.parse(
      ((gi40x40Pipes * 15.0) + (gi80x40Pipes * 23.0)).toStringAsFixed(2),
    );
    final estCost = double.parse((weightKg * costPerKg).toStringAsFixed(2));

    return (
      rafterLength: rafterLenEach,
      purlinLength: purlinLenEach,
      purlinQty: purlinQty,
      giPipe40x40: gi40x40Pipes,
      giPipe80x40: gi80x40Pipes,
      totalPipeQty: totalPipes,
      estimatedPipeWeight: weightKg,
      structureCost: estCost,
    );
  }

  static List<String> _decodeStringList(Object? raw) {
    if (raw is List) {
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  static List<ElectricalMaterialItem> _decodeMaterials(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => ElectricalMaterialItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        }
      } catch (_) {}
    } else if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => ElectricalMaterialItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  factory CustomerSite.fromMap(Map<String, Object?> map) {
    final wattage = ((map['panel_wattage'] as num?) ?? 0).toDouble();
    final qty = ((map['panel_quantity'] as num?) ?? 0).toInt();
    final storedDc = ((map['total_dc_kw'] as num?) ?? 0).toDouble();
    return CustomerSite(
      id: map['id'] as int?,
      customerId: ((map['customer_id'] as num?) ?? 0).toInt(),
      customerName: (map['customer_name'] as String?) ?? '',
      siteName: (map['site_name'] as String?) ?? '',
      siteAddress: (map['site_address'] as String?) ?? '',
      gpsLat: (map['gps_lat'] as num?)?.toDouble(),
      gpsLng: (map['gps_lng'] as num?)?.toDouble(),
      gpsAddress: (map['gps_address'] as String?) ?? '',
      roofType: (map['roof_type'] as String?) ?? 'RCC',
      roofLength: ((map['roof_length'] as num?) ?? 0).toDouble(),
      roofWidth: ((map['roof_width'] as num?) ?? 0).toDouble(),
      photoUrls: _decodeStringList(map['photo_urls']),
      proposedCapacityKw: ((map['proposed_capacity_kw'] as num?) ?? 0).toDouble(),
      panelBrand: (map['panel_brand'] as String?) ?? '',
      panelModel: (map['panel_model'] as String?) ?? '',
      panelWattage: wattage,
      panelQuantity: qty,
      totalDcKw: storedDc > 0 ? storedDc : calculateTotalDcKw(wattage, qty),
      inverterBrand: (map['inverter_brand'] as String?) ?? '',
      inverterModel: (map['inverter_model'] as String?) ?? '',
      inverterAcKw: (map['inverter_ac_kw'] as String?) ?? '',
      inverterQuantity: ((map['inverter_quantity'] as num?) ?? 1).toInt(),
      giPipe40x40: ((map['gi_pipe_40x40'] as num?) ?? 0).toDouble(),
      giPipe80x40: ((map['gi_pipe_80x40'] as num?) ?? 0).toDouble(),
      rafterLength: ((map['rafter_length'] as num?) ?? 0).toDouble(),
      purlinLength: ((map['purlin_length'] as num?) ?? 0).toDouble(),
      purlinQty: ((map['purlin_qty'] as num?) ?? 0).toInt(),
      structureHeight: ((map['structure_height'] as num?) ?? 0).toDouble(),
      panelGap: ((map['panel_gap'] as num?) ?? 0).toDouble(),
      totalPipeQty: ((map['total_pipe_qty'] as num?) ?? 0).toDouble(),
      estimatedPipeWeight: ((map['estimated_pipe_weight'] as num?) ?? 0).toDouble(),
      structureCost: ((map['structure_cost'] as num?) ?? 0).toDouble(),
      electricalMaterials: _decodeMaterials(map['electrical_materials']),
      materialCost: ((map['material_cost'] as num?) ?? 0).toDouble(),
      labourCost: ((map['labour_cost'] as num?) ?? 0).toDouble(),
      transportCost: ((map['transport_cost'] as num?) ?? 0).toDouble(),
      installationCost: ((map['installation_cost'] as num?) ?? 0).toDouble(),
      otherCost: ((map['other_cost'] as num?) ?? 0).toDouble(),
      totalSiteCost: ((map['total_site_cost'] as num?) ?? 0).toDouble(),
      agreedAmount: ((map['agreed_amount'] as num?) ?? 0).toDouble(),
      siteStatus: (map['site_status'] as String?) ?? 'Running',
      notes: (map['notes'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'site_name': siteName,
        'site_address': siteAddress,
        'gps_lat': gpsLat,
        'gps_lng': gpsLng,
        'gps_address': gpsAddress,
        'roof_type': roofType,
        'roof_length': roofLength,
        'roof_width': roofWidth,
        'photo_urls': jsonEncode(photoUrls),
        'proposed_capacity_kw': proposedCapacityKw,
        'panel_brand': panelBrand,
        'panel_model': panelModel,
        'panel_wattage': panelWattage,
        'panel_quantity': panelQuantity,
        'total_dc_kw': totalDcKw,
        'inverter_brand': inverterBrand,
        'inverter_model': inverterModel,
        'inverter_ac_kw': inverterAcKw,
        'inverter_quantity': inverterQuantity,
        'gi_pipe_40x40': giPipe40x40,
        'gi_pipe_80x40': giPipe80x40,
        'rafter_length': rafterLength,
        'purlin_length': purlinLength,
        'purlin_qty': purlinQty,
        'structure_height': structureHeight,
        'panel_gap': panelGap,
        'total_pipe_qty': totalPipeQty,
        'estimated_pipe_weight': estimatedPipeWeight,
        'structure_cost': structureCost,
        'electrical_materials': jsonEncode(
          electricalMaterials.map((e) => e.toJson()).toList(),
        ),
        'material_cost': materialCost,
        'labour_cost': labourCost,
        'transport_cost': transportCost,
        'installation_cost': installationCost,
        'other_cost': otherCost,
        'total_site_cost': totalSiteCost,
        'agreed_amount': agreedAmount,
        'site_status': siteStatus,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  CustomerSite copyWith({
    int? id,
    int? customerId,
    String? customerName,
    String? siteName,
    String? siteAddress,
    double? gpsLat,
    double? gpsLng,
    String? gpsAddress,
    String? roofType,
    double? roofLength,
    double? roofWidth,
    List<String>? photoUrls,
    double? proposedCapacityKw,
    String? panelBrand,
    String? panelModel,
    double? panelWattage,
    int? panelQuantity,
    double? totalDcKw,
    String? inverterBrand,
    String? inverterModel,
    String? inverterAcKw,
    int? inverterQuantity,
    double? giPipe40x40,
    double? giPipe80x40,
    double? rafterLength,
    double? purlinLength,
    int? purlinQty,
    double? structureHeight,
    double? panelGap,
    double? totalPipeQty,
    double? estimatedPipeWeight,
    double? structureCost,
    List<ElectricalMaterialItem>? electricalMaterials,
    double? materialCost,
    double? labourCost,
    double? transportCost,
    double? installationCost,
    double? otherCost,
    double? totalSiteCost,
    double? agreedAmount,
    String? siteStatus,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return CustomerSite(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      siteName: siteName ?? this.siteName,
      siteAddress: siteAddress ?? this.siteAddress,
      gpsLat: gpsLat ?? this.gpsLat,
      gpsLng: gpsLng ?? this.gpsLng,
      gpsAddress: gpsAddress ?? this.gpsAddress,
      roofType: roofType ?? this.roofType,
      roofLength: roofLength ?? this.roofLength,
      roofWidth: roofWidth ?? this.roofWidth,
      photoUrls: photoUrls ?? this.photoUrls,
      proposedCapacityKw: proposedCapacityKw ?? this.proposedCapacityKw,
      panelBrand: panelBrand ?? this.panelBrand,
      panelModel: panelModel ?? this.panelModel,
      panelWattage: panelWattage ?? this.panelWattage,
      panelQuantity: panelQuantity ?? this.panelQuantity,
      totalDcKw: totalDcKw ?? this.totalDcKw,
      inverterBrand: inverterBrand ?? this.inverterBrand,
      inverterModel: inverterModel ?? this.inverterModel,
      inverterAcKw: inverterAcKw ?? this.inverterAcKw,
      inverterQuantity: inverterQuantity ?? this.inverterQuantity,
      giPipe40x40: giPipe40x40 ?? this.giPipe40x40,
      giPipe80x40: giPipe80x40 ?? this.giPipe80x40,
      rafterLength: rafterLength ?? this.rafterLength,
      purlinLength: purlinLength ?? this.purlinLength,
      purlinQty: purlinQty ?? this.purlinQty,
      structureHeight: structureHeight ?? this.structureHeight,
      panelGap: panelGap ?? this.panelGap,
      totalPipeQty: totalPipeQty ?? this.totalPipeQty,
      estimatedPipeWeight: estimatedPipeWeight ?? this.estimatedPipeWeight,
      structureCost: structureCost ?? this.structureCost,
      electricalMaterials: electricalMaterials ?? this.electricalMaterials,
      materialCost: materialCost ?? this.materialCost,
      labourCost: labourCost ?? this.labourCost,
      transportCost: transportCost ?? this.transportCost,
      installationCost: installationCost ?? this.installationCost,
      otherCost: otherCost ?? this.otherCost,
      totalSiteCost: totalSiteCost ?? this.totalSiteCost,
      agreedAmount: agreedAmount ?? this.agreedAmount,
      siteStatus: siteStatus ?? this.siteStatus,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
