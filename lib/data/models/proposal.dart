import '../../core/utils/tax_calculator.dart';

class ProposalItem {
  final int? id;
  final int? proposalId;
  final int? componentId;
  final String description;
  final String brandName;
  final String modelName;
  final String specification;
  final double quantity;
  final String unit;
  final double purchaseRate;
  final double rate;
  final double amount;
  final int sortOrder;
  final String itemCategory;

  const ProposalItem({
    this.id,
    this.proposalId,
    this.componentId,
    required this.description,
    this.brandName = '',
    this.modelName = '',
    this.specification = '',
    required this.quantity,
    required this.unit,
    this.purchaseRate = 0,
    required this.rate,
    required this.amount,
    this.sortOrder = 0,
    this.itemCategory = 'Other Components',
  });

  bool get isPanelOrInverter {
    final cat = itemCategory.trim().toLowerCase();
    if (cat == 'solar panels' || cat == 'inverters') return true;
    final desc = description.trim().toLowerCase();
    if (cat.isEmpty || cat == 'other components') {
      return desc.contains('solar panel') ||
          desc.contains('pv module') ||
          desc.contains('bifacial') ||
          desc.contains('mono perc') ||
          desc.contains('topcon') ||
          desc.contains('inverter');
    }
    return false;
  }

  static String inferCategory(String description, [String? explicitCategory]) {
    final cat = (explicitCategory ?? '').trim();
    if (cat.isNotEmpty && cat != 'Other Components') return cat;
    final d = description.trim().toLowerCase();
    if (d.contains('panel') ||
        d.contains('module') ||
        d.contains('topcon') ||
        d.contains('mono perc') ||
        d.contains('bifacial')) {
      return 'Solar Panels';
    }
    if (d.contains('inverter')) return 'Inverters';
    if (d.contains('structure') || d.contains('gi pipe') || d.contains('rail')) {
      return 'Structure';
    }
    if (d.contains('acdb') || d.contains('dcdb')) return 'ACDB / DCDB';
    if (d.contains('cable') || d.contains('wire') || d.contains('mc4')) {
      return 'Cables';
    }
    if (d.contains('earth') || d.contains('lightning')) return 'Earthing';
    if (d.contains('install') || d.contains('labour') || d.contains('commission')) {
      return 'Installation';
    }
    return cat.isNotEmpty ? cat : 'Other Components';
  }

  String get technicalDetails {
    final parts = [
      if (modelName.trim().isNotEmpty) modelName.trim(),
      if (specification.trim().isNotEmpty) specification.trim(),
    ];
    return parts.join(' • ');
  }

  String get displayDetails {
    final parts = [
      if (brandName.trim().isNotEmpty) brandName.trim(),
      if (modelName.trim().isNotEmpty) modelName.trim(),
      if (specification.trim().isNotEmpty) specification.trim(),
    ];
    return parts.join(' • ');
  }

  factory ProposalItem.fromMap(Map<String, Object?> map) {
    return ProposalItem(
      id: map['id'] as int?,
      proposalId: map['proposal_id'] as int?,
      componentId: map['component_id'] as int?,
      description: (map['description'] as String?) ?? '',
      brandName: (map['brand_name'] as String?) ?? '',
      modelName: (map['model_name'] as String?) ?? '',
      specification: (map['specification'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      unit: (map['unit'] as String?) ?? 'Nos',
      purchaseRate: ((map['purchase_rate'] as num?) ?? 0).toDouble(),
      rate: ((map['rate'] as num?) ?? 0).toDouble(),
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      sortOrder: (map['sort_order'] as int?) ?? 0,
      itemCategory: (map['item_category'] as String?) ?? 'Other Components',
    );
  }

  Map<String, Object?> toMap({int? overrideProposalId}) => {
        if (id != null) 'id': id,
        'proposal_id': overrideProposalId ?? proposalId,
        'component_id': componentId,
        'description': description,
        'brand_name': brandName,
        'model_name': modelName,
        'specification': specification,
        'quantity': quantity,
        'unit': unit,
        'purchase_rate': purchaseRate,
        'rate': rate,
        'amount': amount,
        'sort_order': sortOrder,
        'item_category': itemCategory,
      };

  ProposalItem copyWith({
    int? id,
    int? proposalId,
    int? componentId,
    String? description,
    String? brandName,
    String? modelName,
    String? specification,
    double? quantity,
    String? unit,
    double? purchaseRate,
    double? rate,
    double? amount,
    int? sortOrder,
    String? itemCategory,
  }) {
    return ProposalItem(
      id: id ?? this.id,
      proposalId: proposalId ?? this.proposalId,
      componentId: componentId ?? this.componentId,
      description: description ?? this.description,
      brandName: brandName ?? this.brandName,
      modelName: modelName ?? this.modelName,
      specification: specification ?? this.specification,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      purchaseRate: purchaseRate ?? this.purchaseRate,
      rate: rate ?? this.rate,
      amount: amount ?? this.amount,
      sortOrder: sortOrder ?? this.sortOrder,
      itemCategory: itemCategory ?? this.itemCategory,
    );
  }
}

class Proposal {
  final int? id;
  final String proposalNumber;
  final String proposalDate;
  final String validityDate;
  final int? customerId;
  final String customerName;
  final String customerMobile;
  final String customerAddress;
  final String consumerNumber;
  final double systemCapacityKw;
  final String panelBrand;
  final String panelModel;
  final double panelWattage;
  final int panelQuantity;
  final String inverterBrand;
  final String inverterModel;
  final String inverterCapacity;
  final String structureType;
  final String systemType;
  final String estimatedGeneration;
  final String pricingMode; // 'itemized' or 'manual_final'
  final double manualFinalPrice;
  final bool gstAllocationEnabled;
  final double goodsAllocationPct;
  final double goodsGstRate;
  final double servicesAllocationPct;
  final double servicesGstRate;
  final double goodsTaxable;
  final double goodsGstAmount;
  final double servicesTaxable;
  final double servicesGstAmount;
  final double subtotal;
  final double discount;
  final bool discountIsPercent;
  final bool gstEnabled;
  final double gstRate;
  final GstSupplyType supplyType;
  final double cgst;
  final double sgst;
  final double igst;
  final bool applyRoundOff;
  final double roundOff;
  final double grandTotal;
  final bool subsidyEnabled;
  final double subsidyAmount;
  final double advanceAmount;
  final double balanceAmount;
  final String termsAndConditions;
  final List<ProposalItem> items;
  final int? siteId;
  final int? copiedFromProposalId;
  final String createdAt;
  final String updatedAt;

  double get effectiveCostAfterSubsidy =>
      TaxCalculator.calculateEffectiveCostAfterSubsidy(
        finalSystemPrice: grandTotal,
        subsidyEnabled: subsidyEnabled,
        subsidyAmount: subsidyAmount,
      );

  const Proposal({
    this.id,
    required this.proposalNumber,
    required this.proposalDate,
    required this.validityDate,
    this.customerId,
    required this.customerName,
    required this.customerMobile,
    this.customerAddress = '',
    this.consumerNumber = '',
    this.systemCapacityKw = 0,
    this.panelBrand = '',
    this.panelModel = '',
    this.panelWattage = 0,
    this.panelQuantity = 0,
    this.inverterBrand = '',
    this.inverterModel = '',
    this.inverterCapacity = '',
    this.structureType = '',
    this.systemType = 'On-grid',
    this.estimatedGeneration = '',
    this.pricingMode = 'itemized',
    this.manualFinalPrice = 0,
    this.gstAllocationEnabled = false,
    this.goodsAllocationPct = 70,
    this.goodsGstRate = 5,
    this.servicesAllocationPct = 30,
    this.servicesGstRate = 18,
    this.goodsTaxable = 0,
    this.goodsGstAmount = 0,
    this.servicesTaxable = 0,
    this.servicesGstAmount = 0,
    this.subtotal = 0,
    this.discount = 0,
    this.discountIsPercent = false,
    this.gstEnabled = false,
    this.gstRate = 0,
    this.supplyType = GstSupplyType.intraState,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.applyRoundOff = true,
    this.roundOff = 0,
    this.grandTotal = 0,
    this.subsidyEnabled = false,
    this.subsidyAmount = 78000,
    this.advanceAmount = 0,
    this.balanceAmount = 0,
    this.termsAndConditions = '',
    this.items = const [],
    this.siteId,
    this.copiedFromProposalId,
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory Proposal.fromMap(
    Map<String, Object?> map, {
    List<ProposalItem> items = const [],
  }) {
    return Proposal(
      id: map['id'] as int?,
      proposalNumber: (map['proposal_number'] as String?) ?? '',
      proposalDate: (map['proposal_date'] as String?) ?? '',
      validityDate: (map['validity_date'] as String?) ?? '',
      customerId: map['customer_id'] as int?,
      customerName: (map['customer_name'] as String?) ?? '',
      customerMobile: (map['customer_mobile'] as String?) ?? '',
      customerAddress: (map['customer_address'] as String?) ?? '',
      consumerNumber: (map['consumer_number'] as String?) ?? '',
      systemCapacityKw: ((map['system_capacity_kw'] as num?) ?? 0).toDouble(),
      panelBrand: (map['panel_brand'] as String?) ?? '',
      panelModel: (map['panel_model'] as String?) ?? '',
      panelWattage: ((map['panel_wattage'] as num?) ?? 0).toDouble(),
      panelQuantity: (map['panel_quantity'] as int?) ?? 0,
      inverterBrand: (map['inverter_brand'] as String?) ?? '',
      inverterModel: (map['inverter_model'] as String?) ?? '',
      inverterCapacity: (map['inverter_capacity'] as String?) ?? '',
      structureType: (map['structure_type'] as String?) ?? '',
      systemType: (map['system_type'] as String?) ?? 'On-grid',
      estimatedGeneration: (map['estimated_generation'] as String?) ?? '',
      pricingMode: (map['pricing_mode'] as String?) ?? 'itemized',
      manualFinalPrice: ((map['manual_final_price'] as num?) ?? 0).toDouble(),
      gstAllocationEnabled:
          ((map['gst_allocation_enabled'] as int?) ?? 0) == 1,
      goodsAllocationPct:
          ((map['goods_allocation_pct'] as num?) ?? 70).toDouble(),
      goodsGstRate: ((map['goods_gst_rate'] as num?) ?? 5).toDouble(),
      servicesAllocationPct:
          ((map['services_allocation_pct'] as num?) ?? 30).toDouble(),
      servicesGstRate: ((map['services_gst_rate'] as num?) ?? 18).toDouble(),
      goodsTaxable: ((map['goods_taxable'] as num?) ?? 0).toDouble(),
      goodsGstAmount: ((map['goods_gst_amount'] as num?) ?? 0).toDouble(),
      servicesTaxable: ((map['services_taxable'] as num?) ?? 0).toDouble(),
      servicesGstAmount:
          ((map['services_gst_amount'] as num?) ?? 0).toDouble(),
      subtotal: ((map['subtotal'] as num?) ?? 0).toDouble(),
      discount: ((map['discount'] as num?) ?? 0).toDouble(),
      discountIsPercent: ((map['discount_is_percent'] as int?) ?? 0) == 1,
      gstEnabled: ((map['gst_enabled'] as int?) ?? 0) == 1,
      gstRate: ((map['gst_rate'] as num?) ?? 0).toDouble(),
      supplyType: (map['supply_type'] as String?) == 'inter'
          ? GstSupplyType.interState
          : GstSupplyType.intraState,
      cgst: ((map['cgst'] as num?) ?? 0).toDouble(),
      sgst: ((map['sgst'] as num?) ?? 0).toDouble(),
      igst: ((map['igst'] as num?) ?? 0).toDouble(),
      applyRoundOff: ((map['apply_round_off'] as int?) ?? 1) == 1,
      roundOff: ((map['round_off'] as num?) ?? 0).toDouble(),
      grandTotal: ((map['grand_total'] as num?) ?? 0).toDouble(),
      subsidyEnabled: ((map['subsidy_enabled'] as int?) ?? 0) == 1,
      subsidyAmount: ((map['subsidy_amount'] as num?) ?? 78000).toDouble(),
      advanceAmount: ((map['advance_amount'] as num?) ?? 0).toDouble(),
      balanceAmount: ((map['balance_amount'] as num?) ?? 0).toDouble(),
      termsAndConditions: (map['terms_and_conditions'] as String?) ?? '',
      items: items,
      siteId: map['site_id'] as int?,
      copiedFromProposalId: map['copied_from_proposal_id'] as int?,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'proposal_number': proposalNumber,
        'proposal_date': proposalDate,
        'validity_date': validityDate,
        'customer_id': customerId,
        'customer_name': customerName,
        'customer_mobile': customerMobile,
        'customer_address': customerAddress,
        'consumer_number': consumerNumber,
        'site_id': siteId,
        'copied_from_proposal_id': copiedFromProposalId,
        'system_capacity_kw': systemCapacityKw,
        'panel_brand': panelBrand,
        'panel_model': panelModel,
        'panel_wattage': panelWattage,
        'panel_quantity': panelQuantity,
        'inverter_brand': inverterBrand,
        'inverter_model': inverterModel,
        'inverter_capacity': inverterCapacity,
        'structure_type': structureType,
        'system_type': systemType,
        'estimated_generation': estimatedGeneration,
        'pricing_mode': pricingMode,
        'manual_final_price': manualFinalPrice,
        'gst_allocation_enabled': gstAllocationEnabled ? 1 : 0,
        'goods_allocation_pct': goodsAllocationPct,
        'goods_gst_rate': goodsGstRate,
        'services_allocation_pct': servicesAllocationPct,
        'services_gst_rate': servicesGstRate,
        'goods_taxable': goodsTaxable,
        'goods_gst_amount': goodsGstAmount,
        'services_taxable': servicesTaxable,
        'services_gst_amount': servicesGstAmount,
        'subtotal': subtotal,
        'discount': discount,
        'discount_is_percent': discountIsPercent ? 1 : 0,
        'gst_enabled': gstEnabled ? 1 : 0,
        'gst_rate': gstRate,
        'supply_type': supplyType == GstSupplyType.interState ? 'inter' : 'intra',
        'cgst': cgst,
        'sgst': sgst,
        'igst': igst,
        'apply_round_off': applyRoundOff ? 1 : 0,
        'round_off': roundOff,
        'grand_total': grandTotal,
        'subsidy_enabled': subsidyEnabled ? 1 : 0,
        'subsidy_amount': subsidyAmount,
        'advance_amount': advanceAmount,
        'balance_amount': balanceAmount,
        'terms_and_conditions': termsAndConditions,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Proposal copyWith({
    int? id,
    String? proposalNumber,
    String? proposalDate,
    String? validityDate,
    int? customerId,
    String? customerName,
    String? customerMobile,
    String? customerAddress,
    String? consumerNumber,
    double? systemCapacityKw,
    String? panelBrand,
    String? panelModel,
    double? panelWattage,
    int? panelQuantity,
    String? inverterBrand,
    String? inverterModel,
    String? inverterCapacity,
    String? structureType,
    String? systemType,
    String? estimatedGeneration,
    String? pricingMode,
    double? manualFinalPrice,
    bool? gstAllocationEnabled,
    double? goodsAllocationPct,
    double? goodsGstRate,
    double? servicesAllocationPct,
    double? servicesGstRate,
    double? goodsTaxable,
    double? goodsGstAmount,
    double? servicesTaxable,
    double? servicesGstAmount,
    double? subtotal,
    double? discount,
    bool? discountIsPercent,
    bool? gstEnabled,
    double? gstRate,
    GstSupplyType? supplyType,
    double? cgst,
    double? sgst,
    double? igst,
    bool? applyRoundOff,
    double? roundOff,
    double? grandTotal,
    bool? subsidyEnabled,
    double? subsidyAmount,
    double? advanceAmount,
    double? balanceAmount,
    String? termsAndConditions,
    List<ProposalItem>? items,
    int? siteId,
    int? copiedFromProposalId,
    String? createdAt,
    String? updatedAt,
  }) {
    return Proposal(
      id: id ?? this.id,
      proposalNumber: proposalNumber ?? this.proposalNumber,
      proposalDate: proposalDate ?? this.proposalDate,
      validityDate: validityDate ?? this.validityDate,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerMobile: customerMobile ?? this.customerMobile,
      customerAddress: customerAddress ?? this.customerAddress,
      consumerNumber: consumerNumber ?? this.consumerNumber,
      systemCapacityKw: systemCapacityKw ?? this.systemCapacityKw,
      panelBrand: panelBrand ?? this.panelBrand,
      panelModel: panelModel ?? this.panelModel,
      panelWattage: panelWattage ?? this.panelWattage,
      panelQuantity: panelQuantity ?? this.panelQuantity,
      inverterBrand: inverterBrand ?? this.inverterBrand,
      inverterModel: inverterModel ?? this.inverterModel,
      inverterCapacity: inverterCapacity ?? this.inverterCapacity,
      structureType: structureType ?? this.structureType,
      systemType: systemType ?? this.systemType,
      estimatedGeneration: estimatedGeneration ?? this.estimatedGeneration,
      pricingMode: pricingMode ?? this.pricingMode,
      manualFinalPrice: manualFinalPrice ?? this.manualFinalPrice,
      gstAllocationEnabled: gstAllocationEnabled ?? this.gstAllocationEnabled,
      goodsAllocationPct: goodsAllocationPct ?? this.goodsAllocationPct,
      goodsGstRate: goodsGstRate ?? this.goodsGstRate,
      servicesAllocationPct:
          servicesAllocationPct ?? this.servicesAllocationPct,
      servicesGstRate: servicesGstRate ?? this.servicesGstRate,
      goodsTaxable: goodsTaxable ?? this.goodsTaxable,
      goodsGstAmount: goodsGstAmount ?? this.goodsGstAmount,
      servicesTaxable: servicesTaxable ?? this.servicesTaxable,
      servicesGstAmount: servicesGstAmount ?? this.servicesGstAmount,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      discountIsPercent: discountIsPercent ?? this.discountIsPercent,
      gstEnabled: gstEnabled ?? this.gstEnabled,
      gstRate: gstRate ?? this.gstRate,
      supplyType: supplyType ?? this.supplyType,
      cgst: cgst ?? this.cgst,
      sgst: sgst ?? this.sgst,
      igst: igst ?? this.igst,
      applyRoundOff: applyRoundOff ?? this.applyRoundOff,
      roundOff: roundOff ?? this.roundOff,
      grandTotal: grandTotal ?? this.grandTotal,
      subsidyEnabled: subsidyEnabled ?? this.subsidyEnabled,
      subsidyAmount: subsidyAmount ?? this.subsidyAmount,
      advanceAmount: advanceAmount ?? this.advanceAmount,
      balanceAmount: balanceAmount ?? this.balanceAmount,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      items: items ?? this.items,
      siteId: siteId ?? this.siteId,
      copiedFromProposalId: copiedFromProposalId ?? this.copiedFromProposalId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
