class SitePayment {
  static const List<String> categories = [
    'Booking Advance',
    'Material Payment',
    'Installation Payment',
    'Partial Payment',
    'Final Payment',
    'Other Payment',
  ];

  static const List<String> modes = ['Cash', 'UPI', 'Bank', 'Cheque'];

  final int? id;
  final int? customerId;
  final String customerName;
  final int? siteId;
  final String siteName;
  final int? invoiceId;
  final String category;
  final double amount;
  final String paymentDate;
  final String paymentMode;
  final String transactionRef;
  final String receivedBy;
  final String remarks;
  final String receiptUrl;
  final bool isConfirmed;
  final String createdAt;
  final String updatedAt;

  const SitePayment({
    this.id,
    this.customerId,
    this.customerName = '',
    this.siteId,
    this.siteName = '',
    this.invoiceId,
    this.category = 'Partial Payment',
    required this.amount,
    required this.paymentDate,
    this.paymentMode = 'Cash',
    this.transactionRef = '',
    this.receivedBy = '',
    this.remarks = '',
    this.receiptUrl = '',
    this.isConfirmed = true,
    this.createdAt = '',
    this.updatedAt = '',
  });

  factory SitePayment.fromMap(Map<String, Object?> map) {
    return SitePayment(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int?,
      customerName: (map['customer_name'] as String?) ?? '',
      siteId: map['site_id'] as int?,
      siteName: (map['site_name'] as String?) ?? '',
      invoiceId: map['invoice_id'] as int?,
      category: (map['category'] as String?) ?? 'Partial Payment',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      paymentDate: (map['payment_date'] as String?) ?? '',
      paymentMode: (map['payment_mode'] as String?) ?? 'Cash',
      transactionRef: (map['transaction_ref'] as String?) ?? '',
      receivedBy: (map['received_by'] as String?) ?? '',
      remarks: (map['remarks'] as String?) ?? '',
      receiptUrl: (map['receipt_url'] as String?) ?? '',
      isConfirmed: ((map['is_confirmed'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'site_id': siteId,
        'invoice_id': invoiceId,
        'category': category,
        'amount': amount,
        'payment_date': paymentDate,
        'payment_mode': paymentMode,
        'transaction_ref': transactionRef,
        'received_by': receivedBy,
        'remarks': remarks,
        'receipt_url': receiptUrl,
        'is_confirmed': isConfirmed ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  SitePayment copyWith({
    int? id,
    int? customerId,
    String? customerName,
    int? siteId,
    String? siteName,
    int? invoiceId,
    String? category,
    double? amount,
    String? paymentDate,
    String? paymentMode,
    String? transactionRef,
    String? receivedBy,
    String? remarks,
    String? receiptUrl,
    bool? isConfirmed,
    String? createdAt,
    String? updatedAt,
  }) {
    return SitePayment(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      siteId: siteId ?? this.siteId,
      siteName: siteName ?? this.siteName,
      invoiceId: invoiceId ?? this.invoiceId,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      paymentMode: paymentMode ?? this.paymentMode,
      transactionRef: transactionRef ?? this.transactionRef,
      receivedBy: receivedBy ?? this.receivedBy,
      remarks: remarks ?? this.remarks,
      receiptUrl: receiptUrl ?? this.receiptUrl,
      isConfirmed: isConfirmed ?? this.isConfirmed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SiteExpense {
  static const List<String> categories = [
    'Solar Panel Purchase',
    'Inverter Purchase',
    'Structure Material',
    'Electrical Material',
    'Labour',
    'Transportation',
    'Loading / Unloading',
    'Food / Stay',
    'Installation',
    'Other Expenses',
  ];

  static const List<String> paymentStatuses = ['Paid', 'Pending'];
  static const List<String> modes = ['Cash', 'UPI', 'Bank', 'Cheque'];

  final int? id;
  final int? siteId;
  final String siteName;
  final int? supplierId;
  final String supplierName;
  final String expenseDate;
  final String category;
  final String description;
  final double amount; // Pre-GST business expense amount
  final double gstAmount; // Separated GST so business profit excludes GST
  final String paymentStatus; // 'Paid' or 'Pending'
  final String paymentMode;
  final String supplierOrPerson;
  final String billUrl;
  final String remarks;
  final String createdAt;
  final String updatedAt;

  const SiteExpense({
    this.id,
    this.siteId,
    this.siteName = '',
    this.supplierId,
    this.supplierName = '',
    required this.expenseDate,
    required this.category,
    this.description = '',
    required this.amount,
    this.gstAmount = 0,
    this.paymentStatus = 'Paid',
    this.paymentMode = 'Cash',
    this.supplierOrPerson = '',
    this.billUrl = '',
    this.remarks = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  bool get isPaid => paymentStatus.toLowerCase() == 'paid';
  double get totalWithGst => amount + gstAmount;

  bool get isMaterialCategory =>
      category == 'Solar Panel Purchase' ||
      category == 'Inverter Purchase' ||
      category == 'Structure Material' ||
      category == 'Electrical Material';

  bool get isLabourCategory =>
      category == 'Labour' || category == 'Installation';

  bool get isTransportCategory =>
      category == 'Transportation' || category == 'Loading / Unloading';

  factory SiteExpense.fromMap(Map<String, Object?> map) {
    return SiteExpense(
      id: map['id'] as int?,
      siteId: map['site_id'] as int?,
      siteName: (map['site_name'] as String?) ?? '',
      supplierId: map['supplier_id'] as int?,
      supplierName: (map['supplier_name'] as String?) ?? '',
      expenseDate: (map['expense_date'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'Other Expenses',
      description: (map['description'] as String?) ?? '',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      gstAmount: ((map['gst_amount'] as num?) ?? 0).toDouble(),
      paymentStatus: (map['payment_status'] as String?) ?? 'Paid',
      paymentMode: (map['payment_mode'] as String?) ?? 'Cash',
      supplierOrPerson: (map['supplier_or_person'] as String?) ?? '',
      billUrl: (map['bill_url'] as String?) ?? '',
      remarks: (map['remarks'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'site_id': siteId,
        'supplier_id': supplierId,
        'expense_date': expenseDate,
        'category': category,
        'description': description,
        'amount': amount,
        'gst_amount': gstAmount,
        'payment_status': paymentStatus,
        'payment_mode': paymentMode,
        'supplier_or_person': supplierOrPerson,
        'bill_url': billUrl,
        'remarks': remarks,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  SiteExpense copyWith({
    int? id,
    int? siteId,
    String? siteName,
    int? supplierId,
    String? supplierName,
    String? expenseDate,
    String? category,
    String? description,
    double? amount,
    double? gstAmount,
    String? paymentStatus,
    String? paymentMode,
    String? supplierOrPerson,
    String? billUrl,
    String? remarks,
    String? createdAt,
    String? updatedAt,
  }) {
    return SiteExpense(
      id: id ?? this.id,
      siteId: siteId ?? this.siteId,
      siteName: siteName ?? this.siteName,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      expenseDate: expenseDate ?? this.expenseDate,
      category: category ?? this.category,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      gstAmount: gstAmount ?? this.gstAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMode: paymentMode ?? this.paymentMode,
      supplierOrPerson: supplierOrPerson ?? this.supplierOrPerson,
      billUrl: billUrl ?? this.billUrl,
      remarks: remarks ?? this.remarks,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class Supplier {
  final int? id;
  final String name;
  final String mobile;
  final String address;
  final String gstin;
  final double openingBalance;
  final String notes;
  final double totalPurchases;
  final double totalPaid;
  final String createdAt;
  final String updatedAt;

  const Supplier({
    this.id,
    required this.name,
    this.mobile = '',
    this.address = '',
    this.gstin = '',
    this.openingBalance = 0,
    this.notes = '',
    this.totalPurchases = 0,
    this.totalPaid = 0,
    this.createdAt = '',
    this.updatedAt = '',
  });

  /// Formula (Section 14): Supplier Outstanding = Opening Balance + Purchases - Payments.
  double get outstandingBalance => openingBalance + totalPurchases - totalPaid;

  factory Supplier.fromMap(Map<String, Object?> map) {
    return Supplier(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      gstin: (map['gstin'] as String?) ?? '',
      openingBalance: ((map['opening_balance'] as num?) ?? 0).toDouble(),
      notes: (map['notes'] as String?) ?? '',
      totalPurchases: ((map['total_purchases'] as num?) ?? 0).toDouble(),
      totalPaid: ((map['total_paid'] as num?) ?? 0).toDouble(),
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'mobile': mobile,
        'address': address,
        'gstin': gstin,
        'opening_balance': openingBalance,
        'notes': notes,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Supplier copyWith({
    int? id,
    String? name,
    String? mobile,
    String? address,
    String? gstin,
    double? openingBalance,
    String? notes,
    double? totalPurchases,
    double? totalPaid,
    String? createdAt,
    String? updatedAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      name: name ?? this.name,
      mobile: mobile ?? this.mobile,
      address: address ?? this.address,
      gstin: gstin ?? this.gstin,
      openingBalance: openingBalance ?? this.openingBalance,
      notes: notes ?? this.notes,
      totalPurchases: totalPurchases ?? this.totalPurchases,
      totalPaid: totalPaid ?? this.totalPaid,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SupplierTransaction {
  static const String typePurchase = 'purchase';
  static const String typePayment = 'payment';

  final int? id;
  final int supplierId;
  final String supplierName;
  final int? siteId;
  final String siteName;
  final String txnType; // 'purchase' or 'payment'
  final double amount;
  final String txnDate;
  final String paymentMode;
  final String transactionRef;
  final String description;
  final String createdAt;
  final String updatedAt;

  const SupplierTransaction({
    this.id,
    required this.supplierId,
    this.supplierName = '',
    this.siteId,
    this.siteName = '',
    this.txnType = typePurchase,
    required this.amount,
    required this.txnDate,
    this.paymentMode = '',
    this.transactionRef = '',
    this.description = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  bool get isPurchase => txnType == typePurchase;

  factory SupplierTransaction.fromMap(Map<String, Object?> map) {
    return SupplierTransaction(
      id: map['id'] as int?,
      supplierId: ((map['supplier_id'] as num?) ?? 0).toInt(),
      supplierName: (map['supplier_name'] as String?) ?? '',
      siteId: map['site_id'] as int?,
      siteName: (map['site_name'] as String?) ?? '',
      txnType: (map['txn_type'] as String?) ?? typePurchase,
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      txnDate: (map['txn_date'] as String?) ?? '',
      paymentMode: (map['payment_mode'] as String?) ?? '',
      transactionRef: (map['transaction_ref'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
      updatedAt: (map['updated_at'] as String?) ?? '',
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'supplier_id': supplierId,
        'site_id': siteId,
        'txn_type': txnType,
        'amount': amount,
        'txn_date': txnDate,
        'payment_mode': paymentMode,
        'transaction_ref': transactionRef,
        'description': description,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  SupplierTransaction copyWith({
    int? id,
    int? supplierId,
    String? supplierName,
    int? siteId,
    String? siteName,
    String? txnType,
    double? amount,
    String? txnDate,
    String? paymentMode,
    String? transactionRef,
    String? description,
    String? createdAt,
    String? updatedAt,
  }) {
    return SupplierTransaction(
      id: id ?? this.id,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      siteId: siteId ?? this.siteId,
      siteName: siteName ?? this.siteName,
      txnType: txnType ?? this.txnType,
      amount: amount ?? this.amount,
      txnDate: txnDate ?? this.txnDate,
      paymentMode: paymentMode ?? this.paymentMode,
      transactionRef: transactionRef ?? this.transactionRef,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SiteProfitLossSummary {
  final int siteId;
  final int customerId;
  final String siteName;
  final String customerName;
  final String siteStatus;
  final double agreedAmount;
  final double netRevenue; // Excluding applicable taxes
  final double customerReceived;
  final double customerOutstanding;
  final double materialCost;
  final double labourCost;
  final double transportCost;
  final double otherExpenses;
  final double totalSiteExpenses;
  final double paidExpenses;
  final double unpaidExpenses;
  final double supplierOutstanding;
  final double estimatedCost;
  final double estimatedProfit;
  final double cashPaymentsMade;

  const SiteProfitLossSummary({
    required this.siteId,
    required this.customerId,
    required this.siteName,
    required this.customerName,
    required this.siteStatus,
    required this.agreedAmount,
    required this.netRevenue,
    required this.customerReceived,
    required this.customerOutstanding,
    required this.materialCost,
    required this.labourCost,
    required this.transportCost,
    required this.otherExpenses,
    required this.totalSiteExpenses,
    required this.paidExpenses,
    required this.unpaidExpenses,
    required this.supplierOutstanding,
    required this.estimatedCost,
    required this.estimatedProfit,
    required this.cashPaymentsMade,
  });

  /// Actual Site Profit = Net Revenue - Material Cost - Labour Cost - Other Expenses.
  double get actualProfit => netRevenue - totalSiteExpenses;

  /// Net Cash Position = Total Customer Receipts - Total Cash Payments Made.
  double get netCashPosition => customerReceived - cashPaymentsMade;
}
