import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/tax_calculator.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/invoice.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/pdf_service.dart';
import '../../widgets/component_picker_sheet.dart';
import '../../widgets/customer_picker_sheet.dart';
import '../../widgets/searchable_master_dropdown.dart';
import '../../widgets/section_header.dart';
import '../pdf/pdf_preview_screen.dart';

class _InvoiceItemDraft {
  int? componentId;
  final TextEditingController descCtrl;
  String brandName;
  String modelName;
  String specification;
  final TextEditingController hsnCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController rateCtrl;
  final TextEditingController discountCtrl;
  String unit;
  bool expanded = false;

  _InvoiceItemDraft({
    this.componentId,
    String description = '',
    this.brandName = '',
    this.modelName = '',
    this.specification = '',
    String hsnCode = '',
    double quantity = 1,
    this.unit = 'Nos',
    double rate = 0,
    double discount = 0,
  })  : descCtrl = TextEditingController(text: description),
        hsnCtrl = TextEditingController(
          text: hsnCode.isNotEmpty
              ? hsnCode
              : SolarPresets.suggestHsnCode(description),
        ),
        qtyCtrl = TextEditingController(
          text: quantity == quantity.roundToDouble()
              ? quantity.toInt().toString()
              : quantity.toString(),
        ),
        rateCtrl = TextEditingController(
          text: rate == 0
              ? ''
              : (rate == rate.roundToDouble()
                  ? rate.toInt().toString()
                  : rate.toString()),
        ),
        discountCtrl = TextEditingController(
          text: discount == 0
              ? ''
              : (discount == discount.roundToDouble()
                  ? discount.toInt().toString()
                  : discount.toString()),
        );

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0;
  double get rate => double.tryParse(rateCtrl.text.trim()) ?? 0;
  double get discount => double.tryParse(discountCtrl.text.trim()) ?? 0;

  double get netAmount => LineItemInput(
        quantity: qty,
        rate: rate,
        discountAmount: discount,
      ).netAmount;

  Map<String, dynamic> toJson() => {
        'component_id': componentId,
        'description': descCtrl.text,
        'brand_name': brandName,
        'model_name': modelName,
        'specification': specification,
        'hsn_code': hsnCtrl.text.trim(),
        'quantity': qty,
        'unit': unit,
        'rate': rate,
        'discount': discount,
      };

  void dispose() {
    descCtrl.dispose();
    hsnCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
    discountCtrl.dispose();
  }
}

class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({
    super.key,
    required this.appState,
    this.existingInvoice,
    this.initialCustomer,
    this.fromProposal,
    this.isCloneSeed = false,
  });

  final AppState appState;
  final Invoice? existingInvoice;
  final Customer? initialCustomer;
  final Proposal? fromProposal;
  final bool isCloneSeed;

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  static const _draftKey = 'invoice_new_draft';
  final _formKey = GlobalKey<FormState>();

  int? _customerId;
  late DateTime _invoiceDate;

  late final TextEditingController _invoiceNoCtrl;
  late final TextEditingController _custNameCtrl;
  late final TextEditingController _custMobileCtrl;
  late final TextEditingController _custAddressCtrl;
  late final TextEditingController _custGstCtrl;
  late final TextEditingController _consumerNoCtrl;

  late final TextEditingController _extraDiscountCtrl;
  late final TextEditingController _gstRateCtrl;
  late final TextEditingController _receivedCtrl;
  late final TextEditingController _notesCtrl;

  bool _isGstInvoice = true;
  GstSupplyType _supplyType = GstSupplyType.intraState;
  bool _applyRoundOff = true;
  bool _extraDiscountIsPercent = false;

  final List<_InvoiceItemDraft> _items = [];
  int? _savedInvoiceId;
  String _createdAt = '';
  List<PaymentRecord> _payments = [];
  bool _initializing = true;
  bool _saving = false;

  bool get _isEditing => _savedInvoiceId != null;

  @override
  void initState() {
    super.initState();
    _invoiceNoCtrl = TextEditingController();
    _custNameCtrl = TextEditingController();
    _custMobileCtrl = TextEditingController();
    _custAddressCtrl = TextEditingController();
    _custGstCtrl = TextEditingController();
    _consumerNoCtrl = TextEditingController();
    _extraDiscountCtrl = TextEditingController(text: '0');
    _gstRateCtrl = TextEditingController(text: '5');
    _receivedCtrl = TextEditingController(text: '0');
    _notesCtrl = TextEditingController();
    _initData();
  }

  Future<void> _initData() async {
    final existing = widget.existingInvoice;
    if (existing != null) {
      if (!widget.isCloneSeed && existing.id != null) {
        _savedInvoiceId = existing.id;
        _createdAt = existing.createdAt;
      }
      _customerId = existing.customerId;
      _invoiceDate = DateTime.tryParse(existing.invoiceDate) ?? DateTime.now();
      _invoiceNoCtrl.text = existing.invoiceNumber;
      _custNameCtrl.text = existing.customerName;
      _custMobileCtrl.text = existing.customerMobile;
      _custAddressCtrl.text = existing.customerAddress;
      _custGstCtrl.text = existing.customerGstNumber;
      _consumerNoCtrl.text = existing.consumerNumber;
      _isGstInvoice = existing.isGstInvoice;
      _gstRateCtrl.text =
          existing.gstPercentage > 0 ? existing.gstPercentage.toString() : '5';
      _supplyType = existing.supplyType;
      _applyRoundOff = existing.applyRoundOff;

      final itemDiscountsSum = existing.items.fold<double>(
        0,
        (sum, item) => sum + item.discount,
      );
      final extraDisc =
          (existing.discount - itemDiscountsSum).clamp(0.0, double.infinity);
      _extraDiscountCtrl.text =
          extraDisc > 0 ? AppFormatters.round2(extraDisc).toString() : '0';

      _receivedCtrl.text = widget.isCloneSeed
          ? '0'
          : (existing.receivedAmount > 0
              ? existing.receivedAmount.toString()
              : '0');
      _notesCtrl.text = existing.notes;
      _payments = widget.isCloneSeed ? const [] : existing.payments;

      for (final item in existing.items) {
        _items.add(
          _InvoiceItemDraft(
            componentId: item.componentId,
            description: item.description,
            brandName: item.brandName,
            modelName: item.modelName,
            specification: item.specification,
            hsnCode: item.hsnCode,
            quantity: item.quantity,
            unit: item.unit,
            rate: item.rate,
            discount: item.discount,
          ),
        );
      }
      if (_items.isEmpty) {
        _items.add(_InvoiceItemDraft(unit: 'Set', hsnCode: '8541'));
      }
    } else {
      _invoiceDate = DateTime.now();
      _invoiceNoCtrl.text =
          await DatabaseHelper.instance.generateNextInvoiceNumber();

      if (widget.fromProposal != null) {
        await _applyProposal(widget.fromProposal!);
      } else if (widget.initialCustomer != null) {
        _applyCustomer(widget.initialCustomer!);
      } else {
        await _tryRestoreDraft();
      }

      if (_items.isEmpty) {
        _items.add(
          _InvoiceItemDraft(
            description: 'Solar Rooftop System Supply & Installation',
            hsnCode: '8541',
            quantity: 1,
            unit: 'Set',
          ),
        );
      }
    }

    if (mounted) {
      setState(() => _initializing = false);
    }
  }

  Future<void> _applyProposal(Proposal p) async {
    _customerId = p.customerId;
    _custNameCtrl.text = p.customerName;
    _custMobileCtrl.text = p.customerMobile;
    _custAddressCtrl.text = p.customerAddress;
    _consumerNoCtrl.text = p.consumerNumber;
    if (p.customerId != null) {
      final cust = await DatabaseHelper.instance.getCustomerById(p.customerId!);
      if (cust != null) {
        _custGstCtrl.text = cust.gstNumber;
      }
    }
    _isGstInvoice = p.gstEnabled;
    _gstRateCtrl.text = p.gstRate > 0 ? p.gstRate.toString() : '5';
    _supplyType = p.supplyType;
    _applyRoundOff = p.applyRoundOff;
    _extraDiscountCtrl.text = p.discount > 0 ? p.discount.toString() : '0';
    _extraDiscountIsPercent = p.discountIsPercent;
    _receivedCtrl.text =
        p.advanceAmount > 0 ? p.advanceAmount.toString() : '0';
    _notesCtrl.text = 'Reference Proposal: ${p.proposalNumber}';

    final hasItemizedRates = p.items.any((e) => e.rate > 0);
    if ((p.pricingMode == 'manual_final' || !hasItemizedRates) &&
        p.grandTotal > 0) {
      final capText = p.systemCapacityKw > 0
          ? '${AppFormatters.quantity(p.systemCapacityKw)} kWp '
          : '';
      final brands = [p.panelBrand, p.inverterBrand]
          .where((e) => e.trim().isNotEmpty)
          .join(' / ');
      final specParts = [
        if (p.panelWattage > 0 && p.panelQuantity > 0)
          '${AppFormatters.quantity(p.panelWattage)} Wp × ${p.panelQuantity} Nos Panels',
        if (p.inverterCapacity.trim().isNotEmpty)
          '${p.inverterCapacity.trim()} Inverter',
        if (p.structureType.trim().isNotEmpty) p.structureType.trim(),
      ];
      final allocTaxable = p.goodsTaxable + p.servicesTaxable;
      final rateToUse = (p.gstEnabled && p.gstAllocationEnabled && allocTaxable > 0)
          ? allocTaxable
          : (p.subtotal > 0 ? p.subtotal : p.grandTotal);
      _items.add(
        _InvoiceItemDraft(
          description:
              '$capText${p.systemType} Solar Power System — Complete Supply & Installation',
          brandName: brands,
          specification: specParts.join(' • '),
          hsnCode: '8541',
          quantity: 1,
          unit: 'Set',
          rate: rateToUse,
        ),
      );
      return;
    }

    for (final item in p.items) {
      _items.add(
        _InvoiceItemDraft(
          componentId: item.componentId,
          description: item.description,
          brandName: item.brandName,
          modelName: item.modelName,
          specification: item.specification,
          hsnCode: SolarPresets.suggestHsnCode(item.description),
          quantity: item.quantity,
          unit: item.unit,
          rate: item.rate,
        ),
      );
    }
  }

  void _applyCustomer(Customer c) {
    _customerId = c.id;
    _custNameCtrl.text = c.name;
    _custMobileCtrl.text = c.mobile;
    _custAddressCtrl.text = c.fullAddress;
    _custGstCtrl.text = c.gstNumber;
    _consumerNoCtrl.text = c.consumerNumber;
  }

  Future<void> _tryRestoreDraft() async {
    final raw = await DatabaseHelper.instance.loadDraft(_draftKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _customerId = map['customer_id'] as int?;
      _custNameCtrl.text = (map['customer_name'] as String?) ?? '';
      _custMobileCtrl.text = (map['customer_mobile'] as String?) ?? '';
      _custAddressCtrl.text = (map['customer_address'] as String?) ?? '';
      _custGstCtrl.text = (map['customer_gst'] as String?) ?? '';
      _consumerNoCtrl.text = (map['consumer_number'] as String?) ?? '';
      _isGstInvoice = map['is_gst'] != false;
      _gstRateCtrl.text = (map['gst_rate'] as String?) ?? '5';
      _supplyType = map['supply_type'] == 'inter'
          ? GstSupplyType.interState
          : GstSupplyType.intraState;
      _applyRoundOff = map['round_off'] != false;
      _extraDiscountCtrl.text = (map['extra_discount'] as String?) ?? '0';
      _extraDiscountIsPercent = map['extra_discount_pct'] == true;
      _receivedCtrl.text = (map['received'] as String?) ?? '0';
      _notesCtrl.text = (map['notes'] as String?) ?? '';
      final list = (map['items'] as List<dynamic>?) ?? [];
      for (final rawItem in list) {
        final item = rawItem as Map<String, dynamic>;
        _items.add(
          _InvoiceItemDraft(
            componentId: item['component_id'] as int?,
            description: (item['description'] as String?) ?? '',
            brandName: (item['brand_name'] as String?) ?? '',
            modelName: (item['model_name'] as String?) ?? '',
            specification: (item['specification'] as String?) ?? '',
            hsnCode: (item['hsn_code'] as String?) ?? '',
            quantity: ((item['quantity'] as num?) ?? 1).toDouble(),
            unit: (item['unit'] as String?) ?? 'Nos',
            rate: ((item['rate'] as num?) ?? 0).toDouble(),
            discount: ((item['discount'] as num?) ?? 0).toDouble(),
          ),
        );
      }
    } catch (_) {
      // Ignore invalid draft
    }
  }

  Future<void> _autoSaveDraft() async {
    if (_isEditing ||
        widget.fromProposal != null ||
        widget.isCloneSeed ||
        _initializing) {
      return;
    }
    final payload = jsonEncode({
      'customer_id': _customerId,
      'customer_name': _custNameCtrl.text,
      'customer_mobile': _custMobileCtrl.text,
      'customer_address': _custAddressCtrl.text,
      'customer_gst': _custGstCtrl.text,
      'consumer_number': _consumerNoCtrl.text,
      'is_gst': _isGstInvoice,
      'gst_rate': _gstRateCtrl.text,
      'supply_type': _supplyType == GstSupplyType.interState ? 'inter' : 'intra',
      'round_off': _applyRoundOff,
      'extra_discount': _extraDiscountCtrl.text,
      'extra_discount_pct': _extraDiscountIsPercent,
      'received': _receivedCtrl.text,
      'notes': _notesCtrl.text,
      'items': _items.map((e) => e.toJson()).toList(),
    });
    await DatabaseHelper.instance.saveDraft(_draftKey, payload);
  }

  @override
  void dispose() {
    _invoiceNoCtrl.dispose();
    _custNameCtrl.dispose();
    _custMobileCtrl.dispose();
    _custAddressCtrl.dispose();
    _custGstCtrl.dispose();
    _consumerNoCtrl.dispose();
    _extraDiscountCtrl.dispose();
    _gstRateCtrl.dispose();
    _receivedCtrl.dispose();
    _notesCtrl.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  TaxCalculationResult _computeTotals() {
    return TaxCalculator.calculate(
      items: _items
          .map(
            (e) => LineItemInput(
              quantity: e.qty,
              rate: e.rate,
              discountAmount: e.discount,
            ),
          )
          .toList(),
      extraDiscountAmount: double.tryParse(_extraDiscountCtrl.text.trim()) ?? 0,
      extraDiscountIsPercent: _extraDiscountIsPercent,
      gstEnabled: _isGstInvoice,
      gstRate: double.tryParse(_gstRateCtrl.text.trim()) ?? 0,
      supplyType: _supplyType,
      applyRoundOff: _applyRoundOff,
      paidOrAdvanceAmount: double.tryParse(_receivedCtrl.text.trim()) ?? 0,
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _invoiceDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _invoiceDate = picked);
    }
  }

  void _populateDefaultMaterialList() {
    final companyName = widget.appState.settings.companyName;
    setState(() {
      for (final d in _items) {
        d.dispose();
      }
      _items
        ..clear()
        ..addAll([
          _InvoiceItemDraft(
            description: 'Solar PV Modules',
            specification: 'Mono PERC / TOPCon DCR Solar PV Modules',
            hsnCode: '8541',
            quantity: 1,
            unit: 'Nos',
          ),
          _InvoiceItemDraft(
            description: 'On-grid Solar Inverter',
            specification: 'Single / Three Phase MPPT IP65 Inverter',
            hsnCode: '8504',
            quantity: 1,
            unit: 'Nos',
          ),
          _InvoiceItemDraft(
            description: 'Mounting Structure',
            brandName: 'Sunurja Standard',
            modelName: 'GI Elevated',
            specification: 'Hot-Dip Galvanized 80x40x2.0 mm GI Pipe',
            hsnCode: '7308',
            quantity: 1,
            unit: 'Set',
          ),
          _InvoiceItemDraft(
            description: 'DC Cable',
            brandName: 'Polycab',
            modelName: '4 sq.mm',
            specification: 'Solar UV Protected TUV Certified Cable',
            hsnCode: '8544',
            quantity: 1,
            unit: 'As Required',
          ),
          _InvoiceItemDraft(
            description: 'AC Cable',
            brandName: 'Polycab',
            modelName: '2 Core 4 sq.mm',
            specification: 'Armoured Copper AC Cable',
            hsnCode: '8544',
            quantity: 1,
            unit: 'As Required',
          ),
          _InvoiceItemDraft(
            description: 'ACDB & DCDB',
            brandName: 'L&T',
            modelName: 'IP65 Protection Box',
            specification: 'Type-2 SPD, MCB & DC Fuse Isolator',
            hsnCode: '8537',
            quantity: 1,
            unit: 'Set',
          ),
          _InvoiceItemDraft(
            description: 'Earthing Electrodes & LA',
            brandName: 'TruePower',
            modelName: 'Chemical Earthing',
            specification: '3x Copper Bonded Rod + Lightning Arrester',
            hsnCode: '8535',
            quantity: 1,
            unit: 'Set',
          ),
          _InvoiceItemDraft(
            description: 'Installation & Commissioning',
            brandName: companyName,
            specification:
                'Complete Turnkey Installation & Net Metering Assistance',
            hsnCode: '9954',
            quantity: 1,
            unit: 'Lot',
          ),
        ]);
    });
    _autoSaveDraft();
  }

  Future<void> _addFromComponentMaster() async {
    final comp = await ComponentPickerSheet.show(context);
    if (comp == null) return;
    setState(() {
      if (_items.length == 1 &&
          _items.first.descCtrl.text.trim().isEmpty &&
          _items.first.rate == 0) {
        _items.removeAt(0).dispose();
      }
      _items.add(
        _InvoiceItemDraft(
          componentId: comp.id,
          description: comp.componentName,
          brandName: comp.brandName,
          modelName: comp.modelName,
          specification: comp.specificationName.isNotEmpty
              ? comp.specificationName
              : comp.wattageCapacity,
          hsnCode: SolarPresets.suggestHsnCode(
            comp.componentName,
            category: comp.categoryName,
          ),
          quantity: 1,
          unit: comp.unitName,
          rate: comp.sellingRate,
        ),
      );
    });
    _autoSaveDraft();
  }

  Invoice _buildInvoiceObject() {
    final calc = _computeTotals();
    final invoiceItems = _items
        .where((e) => e.descCtrl.text.trim().isNotEmpty)
        .toList()
        .asMap()
        .entries
        .map(
          (entry) => InvoiceItem(
            componentId: entry.value.componentId,
            description: entry.value.descCtrl.text.trim(),
            brandName: entry.value.brandName,
            modelName: entry.value.modelName,
            specification: entry.value.specification,
            hsnCode: entry.value.hsnCtrl.text.trim(),
            quantity: entry.value.qty,
            unit: entry.value.unit,
            rate: entry.value.rate,
            discount: entry.value.discount,
            amount: entry.value.netAmount,
            sortOrder: entry.key,
          ),
        )
        .toList();

    return Invoice(
      id: _savedInvoiceId,
      invoiceNumber: _invoiceNoCtrl.text.trim(),
      invoiceDate: AppFormatters.dateIso(_invoiceDate),
      customerId: _customerId,
      customerName: _custNameCtrl.text.trim(),
      customerMobile: _custMobileCtrl.text.trim(),
      customerAddress: _custAddressCtrl.text.trim(),
      customerGstNumber: _custGstCtrl.text.trim().toUpperCase(),
      consumerNumber: _consumerNoCtrl.text.trim(),
      isGstInvoice: _isGstInvoice,
      gstPercentage: calc.gstRate,
      supplyType: calc.supplyType,
      subtotal: calc.subtotal,
      discount: calc.totalDiscount,
      taxableAmount: calc.taxableAmount,
      cgst: calc.cgstAmount,
      sgst: calc.sgstAmount,
      igst: calc.igstAmount,
      applyRoundOff: _applyRoundOff,
      roundOff: calc.roundOff,
      grandTotal: calc.grandTotal,
      receivedAmount: calc.paidOrAdvanceAmount,
      balanceAmount: calc.balanceAmount,
      paymentStatus: calc.paymentStatus,
      notes: _notesCtrl.text.trim(),
      items: invoiceItems,
      payments: _payments,
      createdAt: _createdAt,
    );
  }

  Future<Invoice?> _saveInvoice() async {
    if (!_formKey.currentState!.validate()) return null;
    if (_items.every((e) => e.descCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one invoice item.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return null;
    }

    final checkTotals = _computeTotals();
    if (checkTotals.grandTotal <= 0) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Invoice Total is ₹0'),
          content: const Text(
            'Grand Total is currently ₹0.00. Do you want to enter item rate first?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save ₹0 Anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Enter Rate'),
            ),
          ],
        ),
      );
      if (proceed != true) return null;
    }

    setState(() => _saving = true);
    try {
      final wasNew = !_isEditing;
      final invoice = _buildInvoiceObject();
      final savedId = await DatabaseHelper.instance.saveInvoice(invoice);
      if (wasNew &&
          widget.fromProposal == null &&
          !widget.isCloneSeed) {
        await DatabaseHelper.instance.clearDraft(_draftKey);
      }
      final loaded = await DatabaseHelper.instance.getInvoiceById(savedId);
      await widget.appState.refresh();
      if (mounted) {
        setState(() {
          _savedInvoiceId = savedId;
          _createdAt = loaded?.createdAt ?? _createdAt;
          if (loaded != null) {
            _invoiceNoCtrl.text = loaded.invoiceNumber;
            _payments = loaded.payments;
          }
        });
      } else {
        _savedInvoiceId = savedId;
      }
      return loaded ?? invoice.copyWith(id: savedId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save invoice: $e'),
            backgroundColor: AppColors.dangerRed,
          ),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveAndClose() async {
    final saved = await _saveInvoice();
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Invoice ${saved.invoiceNumber} saved.'),
        backgroundColor: AppColors.secondaryGreen,
      ),
    );
    Navigator.of(context).pop(saved);
  }

  Future<void> _saveAndPreviewPdf() async {
    final saved = await _saveInvoice();
    if (saved == null || !mounted) return;

    final bytes = await PdfService.instance.generateInvoicePdf(
      invoice: saved,
      company: widget.appState.settings,
    );
    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Invoice ${saved.invoiceNumber}',
          fileName: 'Invoice_${saved.invoiceNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.invoiceWhatsAppMessage(
            customerName: saved.customerName,
            invoiceNumber: saved.invoiceNumber,
          ),
          whatsAppButtonLabel: 'Share Invoice on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _cloneThisInvoice() async {
    final current = _buildInvoiceObject();
    final cloned = await DatabaseHelper.instance.prepareClonedInvoice(current);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => InvoiceFormScreen(
          appState: widget.appState,
          existingInvoice: cloned,
          isCloneSeed: true,
        ),
      ),
    );
  }

  Future<void> _recordPaymentOnExisting() async {
    if (_savedInvoiceId == null) return;
    final invoiceId = _savedInvoiceId!;
    final calc = _computeTotals();

    final amountCtrl = TextEditingController(
      text: calc.balanceAmount > 0 ? calc.balanceAmount.toString() : '',
    );
    final noteCtrl = TextEditingController();
    String mode = 'UPI';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount Received (₹)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Payment Mode'),
                items: const ['UPI', 'Cash', 'Bank Transfer / NEFT', 'Cheque']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => mode = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reference / Note (Optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Payment'),
            ),
          ],
        ),
      ),
    );

    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    final note = noteCtrl.text.trim();
    amountCtrl.dispose();
    noteCtrl.dispose();

    if (confirmed == true && amount > 0) {
      await DatabaseHelper.instance.addInvoicePayment(
        invoiceId: invoiceId,
        amount: amount,
        paymentDate: AppFormatters.dateIso(DateTime.now()),
        paymentMode: mode,
        referenceNote: note,
      );
      final refreshed = await DatabaseHelper.instance.getInvoiceById(invoiceId);
      await widget.appState.refresh();
      if (refreshed != null && mounted) {
        setState(() {
          _payments = refreshed.payments;
          _receivedCtrl.text = refreshed.receivedAmount.toString();
        });
      }
    }
  }

  Future<void> _deletePayment(PaymentRecord payment) async {
    if (payment.id == null || _savedInvoiceId == null) return;
    final invoiceId = _savedInvoiceId!;
    await DatabaseHelper.instance.deleteInvoicePayment(
      paymentId: payment.id!,
      invoiceId: invoiceId,
    );
    final refreshed = await DatabaseHelper.instance.getInvoiceById(invoiceId);
    await widget.appState.refresh();
    if (refreshed != null && mounted) {
      setState(() {
        _payments = refreshed.payments;
        _receivedCtrl.text = refreshed.receivedAmount.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseHelper.instance;
    final calc = _computeTotals();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isCloneSeed
              ? 'Clone Invoice'
              : (_isEditing ? 'Edit Invoice' : 'New Invoice'),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Clone / Duplicate Invoice',
              onPressed: _saving ? null : _cloneThisInvoice,
              icon: const Icon(Icons.copy_all_rounded),
            ),
          TextButton.icon(
            onPressed: _saving ? null : _saveAndClose,
            icon: const Icon(Icons.save_outlined, color: Colors.white),
            label: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              onChanged: _autoSaveDraft,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.isCloneSeed)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryGreenLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.secondaryGreen),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            color: AppColors.secondaryGreen,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Cloned Invoice: New number & date assigned. Received amount reset to ₹0 (no old payments copied).',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDarkBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SectionHeader(title: 'Invoice Type & Details'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: true,
                                label: Text('GST Invoice'),
                                icon: Icon(Icons.verified_outlined, size: 18),
                              ),
                              ButtonSegment(
                                value: false,
                                label: Text('Non-GST Invoice'),
                                icon: Icon(Icons.receipt_outlined, size: 18),
                              ),
                            ],
                            selected: {_isGstInvoice},
                            onSelectionChanged: (s) {
                              setState(() => _isGstInvoice = s.first);
                              _autoSaveDraft();
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _invoiceNoCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Invoice Number *',
                                    prefixIcon: Icon(Icons.tag),
                                  ),
                                  validator: (v) => v == null || v.trim().isEmpty
                                      ? 'Required'
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: InkWell(
                                  onTap: _pickDate,
                                  borderRadius: BorderRadius.circular(10),
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Date',
                                      suffixIcon: Icon(
                                        Icons.calendar_today_outlined,
                                        size: 16,
                                      ),
                                    ),
                                    child: Text(
                                      AppFormatters.dateDisplay(_invoiceDate),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: 'Customer Details',
                    trailing: TextButton.icon(
                      onPressed: () async {
                        final picked = await CustomerPickerSheet.show(
                          context,
                          widget.appState,
                        );
                        if (picked != null) {
                          setState(() => _applyCustomer(picked));
                          _autoSaveDraft();
                        }
                      },
                      icon: const Icon(Icons.people_alt_outlined, size: 18),
                      label: const Text('Select Customer'),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _custNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Customer Name *',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _custMobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Mobile Number *',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _custAddressCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Billing Address',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                          const SizedBox(height: 6),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: const EdgeInsets.only(top: 6),
                            initiallyExpanded:
                                _custGstCtrl.text.trim().isNotEmpty ||
                                    _consumerNoCtrl.text.trim().isNotEmpty,
                            title: const Text(
                              'Optional: Customer GSTIN & Consumer No.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _custGstCtrl,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      decoration: const InputDecoration(
                                        labelText: 'Customer GSTIN',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _consumerNoCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Consumer No.',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: 'Invoice Items',
                    trailing: TextButton.icon(
                      onPressed: _populateDefaultMaterialList,
                      icon: const Icon(
                        Icons.playlist_add_check_outlined,
                        size: 17,
                      ),
                      label: const Text('Default List'),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _addFromComponentMaster,
                          icon: const Icon(Icons.playlist_add_rounded, size: 19),
                          label: const Text('From Master'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(
                              () => _items.add(
                                _InvoiceItemDraft(hsnCode: '8541'),
                              ),
                            );
                            _autoSaveDraft();
                          },
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text('Add Item'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._items.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final item = entry.value;
                    final metaLine = [
                      if (item.brandName.isNotEmpty) item.brandName,
                      if (item.modelName.isNotEmpty) item.modelName,
                      if (item.specification.isNotEmpty) item.specification,
                    ].join(' • ');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Item #${idx + 1}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDarkBlue,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    AppFormatters.currency(item.netAmount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondaryGreen,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: item.expanded
                                        ? 'Hide Brand/Spec'
                                        : 'Edit Brand/Model/Spec',
                                    onPressed: () => setState(
                                      () => item.expanded = !item.expanded,
                                    ),
                                    icon: Icon(
                                      item.expanded
                                          ? Icons.expand_less
                                          : Icons.tune,
                                      size: 20,
                                    ),
                                  ),
                                  if (_items.length > 1)
                                    IconButton(
                                      onPressed: () {
                                        setState(() {
                                          final removed = _items.removeAt(idx);
                                          removed.dispose();
                                        });
                                        _autoSaveDraft();
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: AppColors.dangerRed,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                               if (metaLine.isNotEmpty && !item.expanded)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    metaLine,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              TextFormField(
                                controller: item.descCtrl,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Item Description *',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      controller: item.hsnCtrl,
                                      keyboardType: TextInputType.number,
                                      onChanged: (_) => _autoSaveDraft(),
                                      decoration: const InputDecoration(
                                        labelText: 'HSN / SAC',
                                        hintText: '8541',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      controller: item.qtyCtrl,
                                      onChanged: (_) => setState(() {}),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Qty',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: SearchableMasterDropdown(
                                      label: 'Unit',
                                      valueText: item.unit,
                                      allowClear: false,
                                      loadOptions: () => db.getUnits(),
                                      onAddNew: (n) => db.upsertUnit(n),
                                      onSelected: (opt) {
                                        setState(() => item.unit = opt.name);
                                        _autoSaveDraft();
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: item.rateCtrl,
                                onChanged: (_) => setState(() {}),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Rate (₹)',
                                  hintText: 'Enter amount per unit',
                                  prefixIcon: Icon(Icons.currency_rupee),
                                ),
                              ),
                              if (item.expanded) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: SolarPresets.commonHsnCodes
                                      .map(
                                        (code) => ActionChip(
                                          label: Text('HSN $code'),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            setState(
                                              () => item.hsnCtrl.text = code,
                                            );
                                            _autoSaveDraft();
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 8),
                                SearchableMasterDropdown(
                                  label: 'Company / Brand (Optional)',
                                  valueText: item.brandName,
                                  loadOptions: () => db.getBrands(),
                                  onAddNew: (n) => db.upsertBrand(n),
                                  onSelected: (opt) {
                                    setState(() => item.brandName = opt.name);
                                    _autoSaveDraft();
                                  },
                                  onClear: () {
                                    setState(() => item.brandName = '');
                                    _autoSaveDraft();
                                  },
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SearchableMasterDropdown(
                                        label: 'Model',
                                        valueText: item.modelName,
                                        loadOptions: () => db.getModels(),
                                        onAddNew: (n) => db.upsertModel(n),
                                        onSelected: (opt) {
                                          setState(
                                            () => item.modelName = opt.name,
                                          );
                                          _autoSaveDraft();
                                        },
                                        onClear: () {
                                          setState(() => item.modelName = '');
                                          _autoSaveDraft();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: SearchableMasterDropdown(
                                        label: 'Specification',
                                        valueText: item.specification,
                                        loadOptions: () =>
                                            db.getSpecifications(),
                                        onAddNew: (n) =>
                                            db.upsertSpecification(n),
                                        onSelected: (opt) {
                                          setState(
                                            () => item.specification = opt.name,
                                          );
                                          _autoSaveDraft();
                                        },
                                        onClear: () {
                                          setState(
                                            () => item.specification = '',
                                          );
                                          _autoSaveDraft();
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: item.discountCtrl,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Item Discount (₹) — Optional',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  const SectionHeader(title: 'GST & Payment Summary'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isGstInvoice) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _gstRateCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'GST %',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ...[5.0, 12.0, 18.0].map(
                                  (rate) => Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: ActionChip(
                                      label: Text('${rate.toInt()}%'),
                                      onPressed: () {
                                        setState(() {
                                          _gstRateCtrl.text =
                                              rate.toInt().toString();
                                        });
                                        _autoSaveDraft();
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<GstSupplyType>(
                              segments: const [
                                ButtonSegment(
                                  value: GstSupplyType.intraState,
                                  label: Text('CGST + SGST'),
                                ),
                                ButtonSegment(
                                  value: GstSupplyType.interState,
                                  label: Text('IGST'),
                                ),
                              ],
                              selected: {_supplyType},
                              onSelectionChanged: (s) {
                                setState(() => _supplyType = s.first);
                                _autoSaveDraft();
                              },
                            ),
                            const SizedBox(height: 10),
                          ],
                          _SummaryRow('Subtotal', calc.subtotal),
                          if (calc.totalDiscount > 0)
                            _SummaryRow('Discount', -calc.totalDiscount),
                          if (_isGstInvoice) ...[
                            _SummaryRow('Taxable Amount', calc.taxableAmount),
                            if (calc.supplyType == GstSupplyType.intraState) ...[
                              _SummaryRow(
                                'CGST (${AppFormatters.quantity(calc.gstRate / 2)}%)',
                                calc.cgstAmount,
                              ),
                              _SummaryRow(
                                'SGST (${AppFormatters.quantity(calc.gstRate / 2)}%)',
                                calc.sgstAmount,
                              ),
                            ] else
                              _SummaryRow(
                                'IGST (${AppFormatters.quantity(calc.gstRate)}%)',
                                calc.igstAmount,
                              ),
                          ],
                          if (calc.roundOff.abs() > 0.001)
                            _SummaryRow('Round-off', calc.roundOff),
                          const SizedBox(height: 4),
                          _SummaryRow(
                            'Grand Total',
                            calc.grandTotal,
                            highlight: true,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _receivedCtrl,
                                  readOnly: _isEditing && _payments.isNotEmpty,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Received Amount (₹)',
                                    helperText: (_isEditing &&
                                            _payments.isNotEmpty)
                                        ? 'Managed via Payment History below'
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (!(_isEditing && _payments.isNotEmpty))
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _receivedCtrl.text =
                                          calc.grandTotal.toString();
                                    });
                                    _autoSaveDraft();
                                  },
                                  child: const Text('Full Paid'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Status: ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  _StatusBadge(status: calc.paymentStatus),
                                ],
                              ),
                              Text(
                                'Balance: ${AppFormatters.currency(calc.balanceAmount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: calc.balanceAmount > 0
                                      ? AppColors.dangerRed
                                      : AppColors.secondaryGreen,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: const EdgeInsets.only(top: 6),
                            initiallyExpanded:
                                (double.tryParse(_extraDiscountCtrl.text.trim()) ??
                                            0) >
                                        0 ||
                                    _notesCtrl.text.trim().isNotEmpty,
                            title: const Text(
                              'Optional: Discount, Round-off & Notes',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _extraDiscountCtrl,
                                      onChanged: (_) => setState(() {}),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: _extraDiscountIsPercent
                                            ? 'Additional Discount (%)'
                                            : 'Additional Discount (₹)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: const Text('₹'),
                                    selected: !_extraDiscountIsPercent,
                                    onSelected: (_) {
                                      setState(
                                        () => _extraDiscountIsPercent = false,
                                      );
                                      _autoSaveDraft();
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  ChoiceChip(
                                    label: const Text('%'),
                                    selected: _extraDiscountIsPercent,
                                    onSelected: (_) {
                                      setState(
                                        () => _extraDiscountIsPercent = true,
                                      );
                                      _autoSaveDraft();
                                    },
                                  ),
                                ],
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Round-off Grand Total'),
                                value: _applyRoundOff,
                                onChanged: (val) {
                                  setState(() => _applyRoundOff = val);
                                  _autoSaveDraft();
                                },
                              ),
                              TextFormField(
                                controller: _notesCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Invoice Notes (Optional)',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 18),
                    SectionHeader(
                      title: 'Payment History (${_payments.length})',
                      trailing: TextButton.icon(
                        onPressed: _recordPaymentOnExisting,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Payment'),
                      ),
                    ),
                    Card(
                      child: _payments.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: Text(
                                'No payments recorded yet. Tap "Add Payment" to log partial or full payments.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          : Column(
                              children: _payments.map((pay) {
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.payments_outlined,
                                    color: AppColors.secondaryGreen,
                                  ),
                                  title: Text(
                                    '${AppFormatters.currency(pay.amount)} • ${pay.paymentMode}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                      AppFormatters.dateDisplayFromIso(
                                        pay.paymentDate,
                                      ),
                                      if (pay.referenceNote.isNotEmpty)
                                        pay.referenceNote,
                                    ].join(' • '),
                                  ),
                                  trailing: IconButton(
                                    tooltip: 'Remove Payment',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: AppColors.dangerRed,
                                    ),
                                    onPressed: () => _deletePayment(pay),
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _saving ? null : _saveAndClose,
                          icon: const Icon(Icons.save_rounded),
                          label: const Text('Save'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _saveAndPreviewPdf,
                          icon: const Icon(Icons.picture_as_pdf_rounded),
                          label: const Text('Generate PDF & Share'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                ],
              ),
            ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.amount, {this.highlight = false});

  final String label;
  final double amount;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: highlight ? 16 : 14,
      fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
      color: highlight ? AppColors.primaryDarkBlue : AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(AppFormatters.currency(amount), style: style),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final PaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (status) {
      case PaymentStatus.paid:
        bg = AppColors.secondaryGreenLight;
        fg = AppColors.secondaryGreen;
      case PaymentStatus.partial:
        bg = const Color(0xFFFEF3C7);
        fg = AppColors.warningAmber;
      case PaymentStatus.unpaid:
        bg = const Color(0xFFFEE2E2);
        fg = AppColors.dangerRed;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
