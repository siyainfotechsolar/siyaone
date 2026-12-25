import 'package:flutter_test/flutter_test.dart';
import 'package:sunurja_solar/core/utils/formatters.dart';
import 'package:sunurja_solar/core/utils/tax_calculator.dart';

void main() {
  group('Solar DC Capacity Calculator', () {
    test('Calculates 600W x 5 panels = 3.00 kW DC', () {
      final kw = TaxCalculator.calculateDcCapacityKw(
        panelWattage: 600,
        panelQuantity: 5,
      );
      expect(kw, 3.0);
    });

    test('Calculates 550W x 9 panels = 4.95 kW DC', () {
      final kw = TaxCalculator.calculateDcCapacityKw(
        panelWattage: 550,
        panelQuantity: 9,
      );
      expect(kw, 4.95);
    });
  });

  group('TaxCalculator GST, Discount, Round-off & Payment Status', () {
    test(
        'Intra-state 5% GST splits evenly into 2.5% CGST and 2.5% SGST without double counting',
        () {
      final res = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 1, rate: 100000)],
        gstEnabled: true,
        gstRate: 5,
        supplyType: GstSupplyType.intraState,
        applyRoundOff: false,
      );

      expect(res.subtotal, 100000);
      expect(res.taxableAmount, 100000);
      expect(res.cgstAmount, 2500);
      expect(res.sgstAmount, 2500);
      expect(res.igstAmount, 0);
      expect(res.totalTax, 5000);
      expect(res.grandTotal, 105000);
    });

    test('Inter-state 18% GST applies IGST only and zero CGST/SGST', () {
      final res = TaxCalculator.calculate(
        items: const [
          LineItemInput(quantity: 2, rate: 25000),
          LineItemInput(quantity: 1, rate: 10000),
        ],
        gstEnabled: true,
        gstRate: 18,
        supplyType: GstSupplyType.interState,
        applyRoundOff: false,
      );

      expect(res.subtotal, 60000);
      expect(res.taxableAmount, 60000);
      expect(res.cgstAmount, 0);
      expect(res.sgstAmount, 0);
      expect(res.igstAmount, 10800);
      expect(res.grandTotal, 70800);
    });

    test('Non-GST invoice produces zero tax regardless of gstRate', () {
      final res = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 3, rate: 15000)],
        gstEnabled: false,
        gstRate: 18,
        supplyType: GstSupplyType.intraState,
      );

      expect(res.gstEnabled, false);
      expect(res.cgstAmount, 0);
      expect(res.sgstAmount, 0);
      expect(res.igstAmount, 0);
      expect(res.totalTax, 0);
      expect(res.grandTotal, 45000);
    });

    test('Item discount + additional percentage discount apply before GST', () {
      final res = TaxCalculator.calculate(
        items: const [
          LineItemInput(quantity: 2, rate: 10000, discountAmount: 1000),
          LineItemInput(quantity: 1, rate: 5000, discountAmount: 0),
        ],
        extraDiscountAmount: 10,
        extraDiscountIsPercent: true,
        gstEnabled: true,
        gstRate: 12,
        supplyType: GstSupplyType.intraState,
        applyRoundOff: false,
      );

      expect(res.subtotal, 25000);
      expect(res.itemDiscountTotal, 1000);
      expect(res.extraDiscount, 2400);
      expect(res.totalDiscount, 3400);
      expect(res.taxableAmount, 21600);
      expect(res.cgstAmount, 1296);
      expect(res.sgstAmount, 1296);
      expect(res.grandTotal, 24192);
    });

    test('Round-off computes exact signed difference and rounded grand total',
        () {
      final res = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 1, rate: 1001.20)],
        gstEnabled: true,
        gstRate: 5,
        supplyType: GstSupplyType.intraState,
        applyRoundOff: true,
      );

      expect(res.totalBeforeRoundOff, 1051.26);
      expect(res.grandTotal, 1051.0);
      expect(res.roundOff, -0.26);
    });

    test('Advance/Received amount sets balance and PaymentStatus accurately',
        () {
      final unpaid = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 1, rate: 50000)],
        gstEnabled: false,
        gstRate: 0,
        supplyType: GstSupplyType.intraState,
        paidOrAdvanceAmount: 0,
      );
      expect(unpaid.paymentStatus, PaymentStatus.unpaid);
      expect(unpaid.balanceAmount, 50000);

      final partial = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 1, rate: 50000)],
        gstEnabled: false,
        gstRate: 0,
        supplyType: GstSupplyType.intraState,
        paidOrAdvanceAmount: 20000,
      );
      expect(partial.paymentStatus, PaymentStatus.partial);
      expect(partial.balanceAmount, 30000);

      final paid = TaxCalculator.calculate(
        items: const [LineItemInput(quantity: 1, rate: 50000)],
        gstEnabled: false,
        gstRate: 0,
        supplyType: GstSupplyType.intraState,
        paidOrAdvanceAmount: 55000,
      );
      expect(paid.paymentStatus, PaymentStatus.paid);
      expect(paid.balanceAmount, 0);
    });
  });

  group('Configurable Goods & Services GST Allocation', () {
    test('70% Goods @ 5% + 30% Services @ 18% from GST-inclusive ₹108,900',
        () {
      final res = TaxCalculator.calculateGoodsAndServicesAllocation(
        finalPrice: 108900,
        goodsAllocationPct: 70,
        goodsGstRate: 5,
        servicesAllocationPct: 30,
        servicesGstRate: 18,
        gstEnabled: true,
        supplyType: GstSupplyType.intraState,
        applyRoundOff: true,
        advanceAmount: 30000,
      );

      expect(res.taxableBase, 100000);
      expect(res.goodsTaxable, 70000);
      expect(res.goodsGstAmount, 3500);
      expect(res.servicesTaxable, 30000);
      expect(res.servicesGstAmount, 5400);
      expect(res.totalTax, 8900);
      expect(res.totalCgst, 4450);
      expect(res.totalSgst, 4450);
      expect(res.totalIgst, 0);
      expect(res.grandTotal, 108900);
      expect(res.balanceAmount, 78900);
    });

    test('Inter-state Goods & Services allocation puts total tax into IGST', () {
      final res = TaxCalculator.calculateGoodsAndServicesAllocation(
        finalPrice: 108900,
        goodsAllocationPct: 70,
        goodsGstRate: 5,
        servicesAllocationPct: 30,
        servicesGstRate: 18,
        gstEnabled: true,
        supplyType: GstSupplyType.interState,
      );

      expect(res.totalCgst, 0);
      expect(res.totalSgst, 0);
      expect(res.totalIgst, 8900);
      expect(res.grandTotal, 108900);
    });
  });

  group('PM Surya Ghar Subsidy Calculation', () {
    test('Subtracts eligible subsidy when enabled and clamps to zero', () {
      expect(
        TaxCalculator.calculateEffectiveCostAfterSubsidy(
          finalSystemPrice: 185000,
          subsidyEnabled: true,
          subsidyAmount: 78000,
        ),
        107000,
      );
      expect(
        TaxCalculator.calculateEffectiveCostAfterSubsidy(
          finalSystemPrice: 185000,
          subsidyEnabled: false,
          subsidyAmount: 78000,
        ),
        185000,
      );
      expect(
        TaxCalculator.calculateEffectiveCostAfterSubsidy(
          finalSystemPrice: 60000,
          subsidyEnabled: true,
          subsidyAmount: 78000,
        ),
        0,
      );
    });
  });

  group('Indian Formatters', () {
    test('Currency and amountInWords format Indian Lakhs accurately', () {
      expect(AppFormatters.currency(125000), '₹1,25,000.00');
      expect(
        AppFormatters.amountInWords(125450),
        'One Lakh Twenty Five Thousand Four Hundred Fifty Rupees Only',
      );
    });
  });
}
