import '../../core/utils/tax_calculator.dart';

class InvoiceItem {
  final int? id;
  final int? invoiceId;
  final int? componentId;
  final String description;
  final String brandName;
  final String modelName;
  final String specification;
  final String hsnCode;
  final double quantity;
  final String unit;
  final double rate;
  final double discount;
  final double amount;
  final int sortOrder;

  const InvoiceItem({
    this.id,
    this.invoiceId,
    this.componentId,
    required this.description,
    this.brandName = '',
    this.modelName = '',
    this.specification = '',
    this.hsnCode = '',
    required this.quantity,
    required this.unit,
    required this.rate,
    this.discount = 0,
    required this.amount,
    this.sortOrder = 0,
  });

  String get displayDetails {
    final parts = [
      if (modelName.trim().isNotEmpty) modelName.trim(),
      if (specification.trim().isNotEmpty) specification.trim(),
    ];
    return parts.join(' • ');
  }

  factory InvoiceItem.fromMap(Map<String, Object?> map) {
    return InvoiceItem(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int?,
      componentId: map['component_id'] as int?,
      description: (map['description'] as String?) ?? '',
      brandName: (map['brand_name'] as String?) ?? '',
      modelName: (map['model_name'] as String?) ?? '',
      specification: (map['specification'] as String?) ?? '',
      hsnCode: (map['hsn_code'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 0).toDouble(),
      unit: (map['unit'] as String?) ?? 'Nos',
      rate: ((map['rate'] as num?) ?? 0).toDouble(),
      discount: ((map['discount'] as num?) ?? 0).toDouble(),
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      sortOrder: (map['sort_order'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toMap({int? overrideInvoiceId}) => {
        if (id != null) 'id': id,
        'invoice_id': overrideInvoiceId ?? invoiceId,
        'component_id': componentId,
        'description': description,
        'brand_name': brandName,
        'model_name': modelName,
        'specification': specification,
        'hsn_code': hsnCode,
        'quantity': quantity,
        'unit': unit,
        'rate': rate,
        'discount': discount,
        'amount': amount,
        'sort_order': sortOrder,
      };

  InvoiceItem copyWith({
    int? id,
    int? invoiceId,
    int? componentId,
    String? description,
    String? brandName,
    String? modelName,
    String? specification,
    String? hsnCode,
    double? quantity,
    String? unit,
    double? rate,
    double? discount,
    double? amount,
    int? sortOrder,
  }) {
    return InvoiceItem(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      componentId: componentId ?? this.componentId,
      description: description ?? this.description,
      brandName: brandName ?? this.brandName,
      modelName: modelName ?? this.modelName,
      specification: specification ?? this.specification,
      hsnCode: hsnCode ?? this.hsnCode,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      rate: rate ?? this.rate,
      discount: discount ?? this.discount,
      amount: amount ?? this.amount,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class PaymentRecord {
  final int? id;
  final int invoiceId;
  final double amount;
  final String paymentDate;
  final String paymentMode;
  final String referenceNote;
  final String createdAt;

  const PaymentRecord({
    this.id,
    required this.invoiceId,
    required this.amount,
    required this.paymentDate,
    this.paymentMode = 'Cash / UPI',
    this.referenceNote = '',
    this.createdAt = '',
  });

  factory PaymentRecord.fromMap(Map<String, Object?> map) {
    return PaymentRecord(
      id: map['id'] as int?,
      invoiceId: (map['invoice_id'] as int?) ?? 0,
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      paymentDate: (map['payment_date'] as String?) ?? '',
      paymentMode: (map['payment_mode'] as String?) ?? 'Cash / UPI',
      referenceNote: (map['reference_note'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'invoice_id': invoiceId,
        'amount': amount,
        'payment_date': paymentDate,
        'payment_mode': paymentMode,
        'reference_note': referenceNote,
        'created_at': createdAt,
      };
}

class Invoice {
  final int? id;
  final String invoiceNumber;
  final String invoiceDate;
  final int? customerId;
  final String customerName;
  final String customerMobile;
  final String customerAddress;
  final String customerGstNumber;
  final String consumerNumber;
  final bool isGstInvoice;
  final double gstPercentage;
  final GstSupplyType supplyType;
  final double subtotal;
  final double discount;
  final double taxableAmount;
  final double cgst;
  final double sgst;
  final double igst;
  final bool applyRoundOff;
  final double roundOff;
  final double grandTotal;
  final double receivedAmount;
  final double balanceAmount;
  final PaymentStatus paymentStatus;
  final String notes;
  final List<InvoiceItem> items;
  final List<PaymentRecord> payments;
  final int? siteId;
  final String createdAt;
  final String updatedAt;

  const Invoice({
    this.id,
    required this.invoiceNumber,
    required this.invoiceDate,
    this.customerId,
    required this.customerName,
    required this.customerMobile,
    this.customerAddress = '',
    this.customerGstNumber = '',
    this.consumerNumber = '',
    this.isGstInvoice = true,
    this.gstPercentage = 5.0,
    this.supplyType = GstSupplyType.intraState,
    this.subtotal = 0,
    this.discount = 0,
    this.taxableAmount = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.applyRoundOff = true,
    this.roundOff = 0,
    this.grandTotal = 0,
    this.receivedAmount = 0,
    this.balanceAmount = 0,
    this.paymentStatus = PaymentStatus.unpaid,
    this.notes = '',
    this.items = const [],
    this.payments = const [],
    this.siteId,
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory Invoice.fromMap(
    Map<String, Object?> map, {
    List<InvoiceItem> items = const [],
    List<PaymentRecord> payments = const [],
  }) {
    return Invoice(
      id: map['id'] as int?,
      invoiceNumber: (map['invoice_number'] as String?) ?? '',
      invoiceDate: (map['invoice_date'] as String?) ?? '',
      customerId: map['customer_id'] as int?,
      customerName: (map['customer_name'] as String?) ?? '',
      customerMobile: (map['customer_mobile'] as String?) ?? '',
      customerAddress: (map['customer_address'] as String?) ?? '',
      customerGstNumber: (map['customer_gst_number'] as String?) ?? '',
      consumerNumber: (map['consumer_number'] as String?) ?? '',
      isGstInvoice: ((map['is_gst_invoice'] as int?) ?? 1) == 1,
      gstPercentage: ((map['gst_percentage'] as num?) ?? 0).toDouble(),
      supplyType: (map['supply_type'] as String?) == 'inter'
          ? GstSupplyType.interState
          : GstSupplyType.intraState,
      subtotal: ((map['subtotal'] as num?) ?? 0).toDouble(),
      discount: ((map['discount'] as num?) ?? 0).toDouble(),
      taxableAmount: ((map['taxable_amount'] as num?) ?? 0).toDouble(),
      cgst: ((map['cgst'] as num?) ?? 0).toDouble(),
      sgst: ((map['sgst'] as num?) ?? 0).toDouble(),
      igst: ((map['igst'] as num?) ?? 0).toDouble(),
      applyRoundOff: ((map['apply_round_off'] as int?) ?? 1) == 1,
      roundOff: ((map['round_off'] as num?) ?? 0).toDouble(),
      grandTotal: ((map['grand_total'] as num?) ?? 0).toDouble(),
      receivedAmount: ((map['received_amount'] as num?) ?? 0).toDouble(),
      balanceAmount: ((map['balance_amount'] as num?) ?? 0).toDouble(),
      paymentStatus: PaymentStatus.fromString(map['payment_status'] as String?),
      notes: (map['notes'] as String?) ?? '',
      items: items,
      payments: payments,
      siteId: map['site_id'] as int?,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'invoice_number': invoiceNumber,
        'invoice_date': invoiceDate,
        'customer_id': customerId,
        'site_id': siteId,
        'customer_name': customerName,
        'customer_mobile': customerMobile,
        'customer_address': customerAddress,
        'customer_gst_number': customerGstNumber,
        'consumer_number': consumerNumber,
        'is_gst_invoice': isGstInvoice ? 1 : 0,
        'gst_percentage': gstPercentage,
        'supply_type': supplyType == GstSupplyType.interState ? 'inter' : 'intra',
        'subtotal': subtotal,
        'discount': discount,
        'taxable_amount': taxableAmount,
        'cgst': cgst,
        'sgst': sgst,
        'igst': igst,
        'apply_round_off': applyRoundOff ? 1 : 0,
        'round_off': roundOff,
        'grand_total': grandTotal,
        'received_amount': receivedAmount,
        'balance_amount': balanceAmount,
        'payment_status': paymentStatus.label,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Invoice copyWith({
    int? id,
    String? invoiceNumber,
    String? invoiceDate,
    int? customerId,
    String? customerName,
    String? customerMobile,
    String? customerAddress,
    String? customerGstNumber,
    String? consumerNumber,
    bool? isGstInvoice,
    double? gstPercentage,
    GstSupplyType? supplyType,
    double? subtotal,
    double? discount,
    double? taxableAmount,
    double? cgst,
    double? sgst,
    double? igst,
    bool? applyRoundOff,
    double? roundOff,
    double? grandTotal,
    double? receivedAmount,
    double? balanceAmount,
    PaymentStatus? paymentStatus,
    String? notes,
    List<InvoiceItem>? items,
    List<PaymentRecord>? payments,
    int? siteId,
    String? createdAt,
    String? updatedAt,
  }) {
    return Invoice(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      invoiceDate: invoiceDate ?? this.invoiceDate,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerMobile: customerMobile ?? this.customerMobile,
      customerAddress: customerAddress ?? this.customerAddress,
      customerGstNumber: customerGstNumber ?? this.customerGstNumber,
      consumerNumber: consumerNumber ?? this.consumerNumber,
      isGstInvoice: isGstInvoice ?? this.isGstInvoice,
      gstPercentage: gstPercentage ?? this.gstPercentage,
      supplyType: supplyType ?? this.supplyType,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      taxableAmount: taxableAmount ?? this.taxableAmount,
      cgst: cgst ?? this.cgst,
      sgst: sgst ?? this.sgst,
      igst: igst ?? this.igst,
      applyRoundOff: applyRoundOff ?? this.applyRoundOff,
      roundOff: roundOff ?? this.roundOff,
      grandTotal: grandTotal ?? this.grandTotal,
      receivedAmount: receivedAmount ?? this.receivedAmount,
      balanceAmount: balanceAmount ?? this.balanceAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes ?? this.notes,
      items: items ?? this.items,
      payments: payments ?? this.payments,
      siteId: siteId ?? this.siteId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
