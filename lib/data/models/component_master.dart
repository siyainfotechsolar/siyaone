class MasterOption {
  final int id;
  final String name;
  final int? parentId; // e.g., brandId for models
  final int sortOrder;
  final bool isActive;
  final String createdAt;

  const MasterOption({
    required this.id,
    required this.name,
    this.parentId,
    this.sortOrder = 0,
    this.isActive = true,
    this.createdAt = '',
  });

  factory MasterOption.fromMap(
    Map<String, Object?> map, {
    String? parentColumn,
  }) {
    return MasterOption(
      id: (map['id'] as int?) ?? 0,
      name: (map['name'] as String?) ?? '',
      parentId: parentColumn != null ? map[parentColumn] as int? : null,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }
}

class SolarComponent {
  final int? id;
  final int categoryId;
  final String categoryName;
  final String componentName;
  final int? brandId;
  final String brandName;
  final int? modelId;
  final String modelName;
  final int? specificationId;
  final String specificationName;
  final int? unitId;
  final String unitName;
  final String wattageCapacity;
  final double purchaseRate;
  final double sellingRate;
  final double gstRate;
  final String description;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  const SolarComponent({
    this.id,
    required this.categoryId,
    this.categoryName = '',
    required this.componentName,
    this.brandId,
    this.brandName = '',
    this.modelId,
    this.modelName = '',
    this.specificationId,
    this.specificationName = '',
    this.unitId,
    this.unitName = 'Nos',
    this.wattageCapacity = '',
    this.purchaseRate = 0,
    this.sellingRate = 0,
    this.gstRate = 5,
    this.description = '',
    this.isActive = true,
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory SolarComponent.fromMap(Map<String, Object?> map) {
    return SolarComponent(
      id: map['id'] as int?,
      categoryId: (map['category_id'] as int?) ?? 0,
      categoryName: (map['category_name'] as String?) ?? '',
      componentName: (map['component_name'] as String?) ?? '',
      brandId: map['brand_id'] as int?,
      brandName: (map['brand_name'] as String?) ?? '',
      modelId: map['model_id'] as int?,
      modelName: (map['model_name'] as String?) ?? '',
      specificationId: map['specification_id'] as int?,
      specificationName: (map['specification_name'] as String?) ?? '',
      unitId: map['unit_id'] as int?,
      unitName: (map['unit_name'] as String?) ?? 'Nos',
      wattageCapacity: (map['wattage_capacity'] as String?) ?? '',
      purchaseRate: ((map['purchase_rate'] as num?) ?? 0).toDouble(),
      sellingRate: ((map['selling_rate'] as num?) ?? 0).toDouble(),
      gstRate: ((map['gst_rate'] as num?) ?? 0).toDouble(),
      description: (map['description'] as String?) ?? '',
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'category_id': categoryId,
        'component_name': componentName,
        'brand_id': brandId,
        'model_id': modelId,
        'specification_id': specificationId,
        'unit_id': unitId,
        'wattage_capacity': wattageCapacity,
        'purchase_rate': purchaseRate,
        'selling_rate': sellingRate,
        'gst_rate': gstRate,
        'description': description,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  SolarComponent copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    String? componentName,
    int? brandId,
    String? brandName,
    int? modelId,
    String? modelName,
    int? specificationId,
    String? specificationName,
    int? unitId,
    String? unitName,
    String? wattageCapacity,
    double? purchaseRate,
    double? sellingRate,
    double? gstRate,
    String? description,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return SolarComponent(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      componentName: componentName ?? this.componentName,
      brandId: brandId ?? this.brandId,
      brandName: brandName ?? this.brandName,
      modelId: modelId ?? this.modelId,
      modelName: modelName ?? this.modelName,
      specificationId: specificationId ?? this.specificationId,
      specificationName: specificationName ?? this.specificationName,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      wattageCapacity: wattageCapacity ?? this.wattageCapacity,
      purchaseRate: purchaseRate ?? this.purchaseRate,
      sellingRate: sellingRate ?? this.sellingRate,
      gstRate: gstRate ?? this.gstRate,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ComponentPriceHistory {
  final int id;
  final int componentId;
  final double purchaseRate;
  final double sellingRate;
  final double gstRate;
  final String effectiveFrom;
  final bool isCurrent;

  const ComponentPriceHistory({
    required this.id,
    required this.componentId,
    required this.purchaseRate,
    required this.sellingRate,
    required this.gstRate,
    required this.effectiveFrom,
    required this.isCurrent,
  });

  factory ComponentPriceHistory.fromMap(Map<String, Object?> map) {
    return ComponentPriceHistory(
      id: (map['id'] as int?) ?? 0,
      componentId: (map['component_id'] as int?) ?? 0,
      purchaseRate: ((map['purchase_rate'] as num?) ?? 0).toDouble(),
      sellingRate: ((map['selling_rate'] as num?) ?? 0).toDouble(),
      gstRate: ((map['gst_rate'] as num?) ?? 0).toDouble(),
      effectiveFrom: (map['effective_from'] as String?) ?? '',
      isCurrent: ((map['is_current'] as int?) ?? 0) == 1,
    );
  }
}
