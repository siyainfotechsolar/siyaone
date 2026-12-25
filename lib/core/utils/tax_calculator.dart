import 'formatters.dart';

enum GstSupplyType {
  intraState, // CGST + SGST
  interState, // IGST
}

enum PaymentStatus {
  unpaid('Unpaid'),
  partial('Partial'),
  paid('Paid');

  const PaymentStatus(this.label);
  final String label;

  static PaymentStatus fromString(String? value) {
    switch (value) {
      case 'Paid':
        return PaymentStatus.paid;
      case 'Partial':
        return PaymentStatus.partial;
      default:
        return PaymentStatus.unpaid;
    }
  }
}

class LineItemInput {
  final double quantity;
  final double rate;
  final double discountAmount;

  const LineItemInput({
    required this.quantity,
    required this.rate,
    this.discountAmount = 0,
  });

  double get grossAmount => AppFormatters.round2(
        (quantity < 0 ? 0 : quantity) * (rate < 0 ? 0 : rate),
      );

  double get clampedDiscount {
    final d = discountAmount < 0 ? 0.0 : discountAmount;
    return AppFormatters.round2(d > grossAmount ? grossAmount : d);
  }

  double get netAmount => AppFormatters.round2(grossAmount - clampedDiscount);
}

class TaxCalculationResult {
  final double subtotal;
  final double itemDiscountTotal;
  final double extraDiscount;
  final double totalDiscount;
  final double taxableAmount;
  final bool gstEnabled;
  final double gstRate;
  final GstSupplyType supplyType;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double totalTax;
  final double totalBeforeRoundOff;
  final double roundOff;
  final double grandTotal;
  final double paidOrAdvanceAmount;
  final double balanceAmount;
  final PaymentStatus paymentStatus;

  const TaxCalculationResult({
    required this.subtotal,
    required this.itemDiscountTotal,
    required this.extraDiscount,
    required this.totalDiscount,
    required this.taxableAmount,
    required this.gstEnabled,
    required this.gstRate,
    required this.supplyType,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.igstAmount,
    required this.totalTax,
    required this.totalBeforeRoundOff,
    required this.roundOff,
    required this.grandTotal,
    required this.paidOrAdvanceAmount,
    required this.balanceAmount,
    required this.paymentStatus,
  });
}

class GstAllocationResult {
  final double enteredFinalPrice;
  final double discountApplied;
  final double effectiveFinalPrice;
  final double taxableBase;
  final double goodsAllocationPct;
  final double goodsGstRate;
  final double goodsTaxable;
  final double goodsGstAmount;
  final double servicesAllocationPct;
  final double servicesGstRate;
  final double servicesTaxable;
  final double servicesGstAmount;
  final double totalTax;
  final GstSupplyType supplyType;
  final double totalCgst;
  final double totalSgst;
  final double totalIgst;
  final double roundOff;
  final double grandTotal;
  final double advanceAmount;
  final double balanceAmount;

  const GstAllocationResult({
    required this.enteredFinalPrice,
    required this.discountApplied,
    required this.effectiveFinalPrice,
    required this.taxableBase,
    required this.goodsAllocationPct,
    required this.goodsGstRate,
    required this.goodsTaxable,
    required this.goodsGstAmount,
    required this.servicesAllocationPct,
    required this.servicesGstRate,
    required this.servicesTaxable,
    required this.servicesGstAmount,
    required this.totalTax,
    required this.supplyType,
    required this.totalCgst,
    required this.totalSgst,
    required this.totalIgst,
    required this.roundOff,
    required this.grandTotal,
    required this.advanceAmount,
    required this.balanceAmount,
  });
}

class TaxCalculator {
  TaxCalculator._();

  /// Total DC Capacity (kW) = Panel Wattage × Panel Quantity ÷ 1000
  static double calculateDcCapacityKw({
    required double panelWattage,
    required int panelQuantity,
  }) {
    if (panelWattage <= 0 || panelQuantity <= 0) return 0;
    return AppFormatters.round2((panelWattage * panelQuantity) / 1000.0);
  }

  /// Effective customer cost after eligible government subsidy (clamped >= 0).
  static double calculateEffectiveCostAfterSubsidy({
    required double finalSystemPrice,
    required bool subsidyEnabled,
    required double subsidyAmount,
  }) {
    if (!subsidyEnabled || subsidyAmount <= 0) {
      return AppFormatters.round2(
        finalSystemPrice < 0 ? 0.0 : finalSystemPrice,
      );
    }
    return AppFormatters.round2(
      (finalSystemPrice - subsidyAmount).clamp(0.0, double.infinity),
    );
  }

  /// Computes deterministic Subtotal, Discounts, Taxable Amount, CGST/SGST/IGST,
  /// optional Round-Off, Grand Total, Balance, and Payment Status without double-counting GST.
  static TaxCalculationResult calculate({
    required List<LineItemInput> items,
    double extraDiscountAmount = 0,
    bool extraDiscountIsPercent = false,
    required bool gstEnabled,
    required double gstRate,
    required GstSupplyType supplyType,
    bool applyRoundOff = true,
    double paidOrAdvanceAmount = 0,
  }) {
    double subtotal = 0;
    double itemDiscounts = 0;

    for (final item in items) {
      subtotal += item.grossAmount;
      itemDiscounts += item.clampedDiscount;
    }

    subtotal = AppFormatters.round2(subtotal);
    itemDiscounts = AppFormatters.round2(itemDiscounts);
    final afterItemDiscount = AppFormatters.round2(subtotal - itemDiscounts);

    double extraDiscount = 0;
    if (extraDiscountAmount > 0 && afterItemDiscount > 0) {
      if (extraDiscountIsPercent) {
        final pct = extraDiscountAmount.clamp(0.0, 100.0);
        extraDiscount = AppFormatters.round2(afterItemDiscount * pct / 100.0);
      } else {
        extraDiscount = AppFormatters.round2(
          extraDiscountAmount > afterItemDiscount
              ? afterItemDiscount
              : extraDiscountAmount,
        );
      }
    }

    final totalDiscount = AppFormatters.round2(itemDiscounts + extraDiscount);
    final taxableAmount = AppFormatters.round2(
      (subtotal - totalDiscount).clamp(0.0, double.infinity),
    );

    final safeRate = gstEnabled ? gstRate.clamp(0.0, 100.0) : 0.0;
    double cgst = 0;
    double sgst = 0;
    double igst = 0;

    if (gstEnabled && safeRate > 0 && taxableAmount > 0) {
      if (supplyType == GstSupplyType.intraState) {
        cgst = AppFormatters.round2(taxableAmount * (safeRate / 2.0) / 100.0);
        sgst = AppFormatters.round2(taxableAmount * (safeRate / 2.0) / 100.0);
      } else {
        igst = AppFormatters.round2(taxableAmount * safeRate / 100.0);
      }
    }

    final totalTax = AppFormatters.round2(cgst + sgst + igst);
    final totalBeforeRoundOff = AppFormatters.round2(taxableAmount + totalTax);

    double roundOff = 0;
    double grandTotal = totalBeforeRoundOff;
    if (applyRoundOff) {
      grandTotal = totalBeforeRoundOff.roundToDouble();
      roundOff = AppFormatters.round2(grandTotal - totalBeforeRoundOff);
    }

    final safePaid = AppFormatters.round2(
      paidOrAdvanceAmount < 0 ? 0.0 : paidOrAdvanceAmount,
    );
    final balance = AppFormatters.round2(
      (grandTotal - safePaid).clamp(0.0, double.infinity),
    );

    final PaymentStatus status;
    if (grandTotal <= 0) {
      status = safePaid > 0 ? PaymentStatus.paid : PaymentStatus.unpaid;
    } else if (balance <= 0.009) {
      status = PaymentStatus.paid;
    } else if (safePaid > 0.009) {
      status = PaymentStatus.partial;
    } else {
      status = PaymentStatus.unpaid;
    }

    return TaxCalculationResult(
      subtotal: subtotal,
      itemDiscountTotal: itemDiscounts,
      extraDiscount: extraDiscount,
      totalDiscount: totalDiscount,
      taxableAmount: taxableAmount,
      gstEnabled: gstEnabled && safeRate > 0,
      gstRate: safeRate,
      supplyType: supplyType,
      cgstAmount: cgst,
      sgstAmount: sgst,
      igstAmount: igst,
      totalTax: totalTax,
      totalBeforeRoundOff: totalBeforeRoundOff,
      roundOff: roundOff,
      grandTotal: grandTotal,
      paidOrAdvanceAmount: safePaid,
      balanceAmount: balance,
      paymentStatus: status,
    );
  }

  /// Configurable Goods & Services GST Allocation on a GST-inclusive Final Price.
  ///
  /// Example (70% Goods @ 5% GST, 30% Services @ 18% GST):
  ///   Taxable Base = Final Price / (0.70 * 1.05 + 0.30 * 1.18)
  ///   Goods Taxable = Taxable Base * 0.70; Goods GST = Goods Taxable * 0.05
  ///   Services Taxable = Taxable Base * 0.30; Services GST = Services Taxable * 0.18
  static GstAllocationResult calculateGoodsAndServicesAllocation({
    required double finalPrice,
    double discountAmount = 0,
    bool discountIsPercent = false,
    double goodsAllocationPct = 70,
    double goodsGstRate = 5,
    double servicesAllocationPct = 30,
    double servicesGstRate = 18,
    required bool gstEnabled,
    required GstSupplyType supplyType,
    bool applyRoundOff = true,
    double advanceAmount = 0,
  }) {
    final safeFinal = AppFormatters.round2(finalPrice < 0 ? 0.0 : finalPrice);
    double discountApplied = 0;
    if (discountAmount > 0 && safeFinal > 0) {
      if (discountIsPercent) {
        discountApplied = AppFormatters.round2(
          safeFinal * discountAmount.clamp(0.0, 100.0) / 100.0,
        );
      } else {
        discountApplied = AppFormatters.round2(
          discountAmount > safeFinal ? safeFinal : discountAmount,
        );
      }
    }

    final effectiveFinal = AppFormatters.round2(
      (safeFinal - discountApplied).clamp(0.0, double.infinity),
    );

    final safeGoodsPct = goodsAllocationPct.clamp(0.0, 100.0);
    final safeServicesPct = servicesAllocationPct.clamp(0.0, 100.0);
    final pctSum = safeGoodsPct + safeServicesPct;
    final goodsShare = pctSum > 0 ? safeGoodsPct / pctSum : 1.0;
    final servicesShare = pctSum > 0 ? safeServicesPct / pctSum : 0.0;

    final safeGoodsRate = gstEnabled ? goodsGstRate.clamp(0.0, 100.0) : 0.0;
    final safeServicesRate =
        gstEnabled ? servicesGstRate.clamp(0.0, 100.0) : 0.0;

    final divisor = (goodsShare * (1 + safeGoodsRate / 100.0)) +
        (servicesShare * (1 + safeServicesRate / 100.0));

    final rawTaxableBase =
        (effectiveFinal > 0 && divisor > 0) ? (effectiveFinal / divisor) : 0.0;
    final goodsTaxable = AppFormatters.round2(rawTaxableBase * goodsShare);
    final servicesTaxable =
        AppFormatters.round2(rawTaxableBase * servicesShare);
    final taxableBase = AppFormatters.round2(goodsTaxable + servicesTaxable);

    final goodsGst = gstEnabled
        ? AppFormatters.round2(goodsTaxable * safeGoodsRate / 100.0)
        : 0.0;
    final servicesGst = gstEnabled
        ? AppFormatters.round2(servicesTaxable * safeServicesRate / 100.0)
        : 0.0;
    final totalTax = AppFormatters.round2(goodsGst + servicesGst);

    double cgst = 0;
    double sgst = 0;
    double igst = 0;
    if (gstEnabled && totalTax > 0) {
      if (supplyType == GstSupplyType.intraState) {
        cgst = AppFormatters.round2(totalTax / 2.0);
        sgst = AppFormatters.round2(totalTax - cgst);
      } else {
        igst = totalTax;
      }
    }

    final sumTotal = AppFormatters.round2(taxableBase + totalTax);
    double roundOff = 0;
    double grandTotal = sumTotal;
    if (applyRoundOff) {
      // Snap back to exact effectiveFinal if within 2 rupees from component rounding,
      // or round to nearest rupee cleanly.
      grandTotal = sumTotal.roundToDouble();
      roundOff = AppFormatters.round2(grandTotal - sumTotal);
    }

    final safeAdvance = AppFormatters.round2(
      advanceAmount < 0 ? 0.0 : advanceAmount,
    );
    final balance = AppFormatters.round2(
      (grandTotal - safeAdvance).clamp(0.0, double.infinity),
    );

    return GstAllocationResult(
      enteredFinalPrice: safeFinal,
      discountApplied: discountApplied,
      effectiveFinalPrice: effectiveFinal,
      taxableBase: taxableBase,
      goodsAllocationPct: safeGoodsPct,
      goodsGstRate: safeGoodsRate,
      goodsTaxable: goodsTaxable,
      goodsGstAmount: goodsGst,
      servicesAllocationPct: safeServicesPct,
      servicesGstRate: safeServicesRate,
      servicesTaxable: servicesTaxable,
      servicesGstAmount: servicesGst,
      totalTax: totalTax,
      supplyType: supplyType,
      totalCgst: cgst,
      totalSgst: sgst,
      totalIgst: igst,
      roundOff: roundOff,
      grandTotal: grandTotal,
      advanceAmount: safeAdvance,
      balanceAmount: balance,
    );
  }
}
