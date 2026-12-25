import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/tax_calculator.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/pdf_service.dart';
import '../../widgets/component_picker_sheet.dart';
import '../../widgets/customer_picker_sheet.dart';
import '../../widgets/searchable_master_dropdown.dart';
import '../../widgets/section_header.dart';
import '../pdf/pdf_preview_screen.dart';

class _ProposalItemDraft {
  int? componentId;
  final TextEditingController descCtrl;
  String brandName;
  String modelName;
  String specification;
  final TextEditingController qtyCtrl;
  String unit;
  final TextEditingController purchaseRateCtrl;
  final TextEditingController rateCtrl;
  String itemCategory;
  bool expanded;

  _ProposalItemDraft({
    this.componentId,
    String description = '',
    this.brandName = '',
    this.modelName = '',
    this.specification = '',
    double quantity = 1,
    this.unit = 'Nos',
    double purchaseRate = 0,
    double rate = 0,
    this.itemCategory = 'Other Components',
    this.expanded = true,
  })  : descCtrl = TextEditingController(text: description),
        qtyCtrl = TextEditingController(
          text: quantity == quantity.roundToDouble()
              ? quantity.toInt().toString()
              : quantity.toString(),
        ),
        purchaseRateCtrl = TextEditingController(
          text: purchaseRate == 0
              ? ''
              : (purchaseRate == purchaseRate.roundToDouble()
                  ? purchaseRate.toInt().toString()
                  : purchaseRate.toString()),
        ),
        rateCtrl = TextEditingController(
          text: rate == 0
              ? ''
              : (rate == rate.roundToDouble()
                  ? rate.toInt().toString()
                  : rate.toString()),
        );

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0;
  double get purchaseRate => double.tryParse(purchaseRateCtrl.text.trim()) ?? 0;
  double get rate => double.tryParse(rateCtrl.text.trim()) ?? 0;
  double get amount => AppFormatters.round2(
        (qty < 0 ? 0 : qty) * (rate < 0 ? 0 : rate),
      );

  bool get isPanelOrInverter {
    final inferred = ProposalItem.inferCategory(descCtrl.text, itemCategory);
    return inferred == 'Solar Panels' || inferred == 'Inverters';
  }

  Map<String, dynamic> toJson() => {
        'component_id': componentId,
        'description': descCtrl.text,
        'brand_name': brandName,
        'model_name': modelName,
        'specification': specification,
        'quantity': qty,
        'unit': unit,
        'purchase_rate': purchaseRate,
        'rate': rate,
        'item_category': itemCategory,
      };

  void dispose() {
    descCtrl.dispose();
    qtyCtrl.dispose();
    purchaseRateCtrl.dispose();
    rateCtrl.dispose();
  }
}

class ProposalFormScreen extends StatefulWidget {
  const ProposalFormScreen({
    super.key,
    required this.appState,
    this.existingProposal,
    this.initialCustomer,
    this.isCloneSeed = false,
    this.panelInverterOnlyMode = false,
  });

  final AppState appState;
  final Proposal? existingProposal;
  final Customer? initialCustomer;
  final bool isCloneSeed;
  final bool panelInverterOnlyMode;

  @override
  State<ProposalFormScreen> createState() => _ProposalFormScreenState();
}

class _ProposalFormScreenState extends State<ProposalFormScreen> {
  static const _draftKey = 'proposal_new_draft';
  final _formKey = GlobalKey<FormState>();

  int? _customerId;
  late DateTime _proposalDate;
  late DateTime _validityDate;

  late final TextEditingController _proposalNoCtrl;
  late final TextEditingController _custNameCtrl;
  late final TextEditingController _custMobileCtrl;
  late final TextEditingController _custAddressCtrl;
  late final TextEditingController _consumerNoCtrl;

  // Solar Specs
  String _systemType = 'On-grid';
  int? _panelBrandId;
  String _panelBrandName = '';
  String _panelModelName = '';
  late final TextEditingController _panelWattageCtrl;
  late final TextEditingController _panelQtyCtrl;
  late final TextEditingController _capacityKwCtrl;

  int? _inverterBrandId;
  String _inverterBrandName = '';
  String _inverterModelName = '';
  late final TextEditingController _inverterCapCtrl;
  String _structureType = '';
  late final TextEditingController _estGenCtrl;

  // Pricing & GST
  String _pricingMode = 'manual_final'; // 'manual_final' or 'itemized'
  late final TextEditingController _manualFinalPriceCtrl;
  final _priceFocusNode = FocusNode();
  late final TextEditingController _discountCtrl;
  bool _discountIsPercent = false;
  bool _gstEnabled = false;
  bool _gstAllocationEnabled = false;
  late final TextEditingController _gstRateCtrl;
  late final TextEditingController _goodsAllocCtrl;
  late final TextEditingController _goodsGstCtrl;
  late final TextEditingController _servicesAllocCtrl;
  late final TextEditingController _servicesGstCtrl;
  GstSupplyType _supplyType = GstSupplyType.intraState;
  bool _applyRoundOff = true;
  bool _subsidyEnabled = true;
  late final TextEditingController _subsidyCtrl;
  late final TextEditingController _advanceCtrl;
  late final TextEditingController _termsCtrl;

  final List<_ProposalItemDraft> _items = [];
  int? _savedProposalId;
  int? _siteId;
  int? _copiedFromProposalId;
  String _createdAt = '';
  bool _editMaterialList = false;
  bool _initializing = true;
  bool _saving = false;

  bool get _isEditing => _savedProposalId != null;
  bool get _piOnly => widget.panelInverterOnlyMode;

  @override
  void initState() {
    super.initState();
    _proposalNoCtrl = TextEditingController();
    _custNameCtrl = TextEditingController();
    _custMobileCtrl = TextEditingController();
    _custAddressCtrl = TextEditingController();
    _consumerNoCtrl = TextEditingController();
    _panelWattageCtrl = TextEditingController();
    _panelQtyCtrl = TextEditingController();
    _capacityKwCtrl = TextEditingController();
    _inverterCapCtrl = TextEditingController();
    _estGenCtrl = TextEditingController();
    _manualFinalPriceCtrl = TextEditingController();
    _discountCtrl = TextEditingController(text: '0');
    _gstRateCtrl = TextEditingController(text: '5');
    _goodsAllocCtrl = TextEditingController(text: '70');
    _goodsGstCtrl = TextEditingController(text: '5');
    _servicesAllocCtrl = TextEditingController(text: '30');
    _servicesGstCtrl = TextEditingController(text: '18');
    _subsidyCtrl = TextEditingController(text: '78000');
    _advanceCtrl = TextEditingController(text: '0');
    _termsCtrl = TextEditingController();
    _initData();
  }

  Future<void> _initData() async {
    final existing = widget.existingProposal;
    if (existing != null) {
      if (!widget.isCloneSeed && existing.id != null) {
        _savedProposalId = existing.id;
        _createdAt = existing.createdAt;
      }
      _siteId = existing.siteId;
      _copiedFromProposalId = existing.copiedFromProposalId;
      _customerId = existing.customerId;
      _proposalDate =
          DateTime.tryParse(existing.proposalDate) ?? DateTime.now();
      _validityDate = DateTime.tryParse(existing.validityDate) ??
          _proposalDate.add(const Duration(days: 15));
      _proposalNoCtrl.text = existing.proposalNumber;
      _custNameCtrl.text = existing.customerName;
      _custMobileCtrl.text = existing.customerMobile;
      _custAddressCtrl.text = existing.customerAddress;
      _consumerNoCtrl.text = existing.consumerNumber;

      _systemType = existing.systemType;
      _panelBrandName = existing.panelBrand;
      _panelModelName = existing.panelModel;
      _panelWattageCtrl.text = existing.panelWattage > 0
          ? AppFormatters.quantity(existing.panelWattage)
          : '';
      _panelQtyCtrl.text =
          existing.panelQuantity > 0 ? '${existing.panelQuantity}' : '';
      _capacityKwCtrl.text = existing.systemCapacityKw > 0
          ? AppFormatters.quantity(existing.systemCapacityKw)
          : '';

      _inverterBrandName = existing.inverterBrand;
      _inverterModelName = existing.inverterModel;
      _inverterCapCtrl.text = existing.inverterCapacity;
      _structureType = existing.structureType;
      _estGenCtrl.text = existing.estimatedGeneration;

      _pricingMode = existing.pricingMode;
      _manualFinalPriceCtrl.text = existing.manualFinalPrice > 0
          ? AppFormatters.quantity(existing.manualFinalPrice).replaceAll(',', '')
          : '';
      _discountCtrl.text =
          existing.discount > 0 ? existing.discount.toString() : '0';
      _discountIsPercent = existing.discountIsPercent;
      _gstEnabled = existing.gstEnabled;
      _gstAllocationEnabled = existing.gstAllocationEnabled;
      _gstRateCtrl.text =
          existing.gstRate > 0 ? existing.gstRate.toString() : '5';
      _goodsAllocCtrl.text = AppFormatters.quantity(existing.goodsAllocationPct);
      _goodsGstCtrl.text = AppFormatters.quantity(existing.goodsGstRate);
      _servicesAllocCtrl.text =
          AppFormatters.quantity(existing.servicesAllocationPct);
      _servicesGstCtrl.text = AppFormatters.quantity(existing.servicesGstRate);
      _supplyType = existing.supplyType;
      _applyRoundOff = existing.applyRoundOff;
      _subsidyEnabled = existing.subsidyEnabled;
      _subsidyCtrl.text = existing.subsidyAmount > 0
          ? AppFormatters.quantity(existing.subsidyAmount).replaceAll(',', '')
          : '78000';
      _advanceCtrl.text =
          existing.advanceAmount > 0 ? existing.advanceAmount.toString() : '0';
      _termsCtrl.text = existing.termsAndConditions;

      for (final item in existing.items) {
        _items.add(
          _ProposalItemDraft(
            componentId: item.componentId,
            description: item.description,
            brandName: item.brandName,
            modelName: item.modelName,
            specification: item.specification,
            quantity: item.quantity,
            unit: item.unit,
            purchaseRate: item.purchaseRate,
            rate: item.rate,
            itemCategory: ProposalItem.inferCategory(
              item.description,
              item.itemCategory,
            ),
          ),
        );
      }
      if (_items.isEmpty ||
          _items.every((e) => e.descCtrl.text.trim().isEmpty)) {
        for (final d in _items) {
          d.dispose();
        }
        _items
          ..clear()
          ..addAll(_buildDefaultItemDrafts());
      }
    } else {
      _proposalDate = DateTime.now();
      _validityDate = _proposalDate.add(const Duration(days: 15));
      _proposalNoCtrl.text =
          await DatabaseHelper.instance.generateNextProposalNumber();
      _termsCtrl.text = widget.appState.settings.termsAndConditions;

      if (widget.initialCustomer != null) {
        _applyCustomer(widget.initialCustomer!);
      } else {
        await _tryRestoreDraft();
      }
      final hasNoNamedItems =
          _items.every((e) => e.descCtrl.text.trim().isEmpty);
      if (_items.isEmpty || hasNoNamedItems) {
        for (final d in _items) {
          d.dispose();
        }
        _items
          ..clear()
          ..addAll(_buildDefaultItemDrafts());
      }
    }

    if (mounted) {
      setState(() => _initializing = false);
    }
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
      _consumerNoCtrl.text = (map['consumer_number'] as String?) ?? '';
      _systemType = (map['system_type'] as String?) ?? 'On-grid';
      _panelBrandName = (map['panel_brand'] as String?) ?? '';
      _panelModelName = (map['panel_model'] as String?) ?? '';
      _panelWattageCtrl.text = (map['panel_wattage'] as String?) ?? '';
      _panelQtyCtrl.text = (map['panel_qty'] as String?) ?? '';
      _capacityKwCtrl.text = (map['capacity_kw'] as String?) ?? '';
      _inverterBrandName = (map['inverter_brand'] as String?) ?? '';
      _inverterModelName = (map['inverter_model'] as String?) ?? '';
      _inverterCapCtrl.text = (map['inverter_cap'] as String?) ?? '';
      _structureType = (map['structure_type'] as String?) ?? '';
      _estGenCtrl.text = (map['est_gen'] as String?) ?? '';
      _pricingMode = (map['pricing_mode'] as String?) ?? 'manual_final';
      final savedManualPrice = (map['manual_final_price'] as String?) ?? '';
      _manualFinalPriceCtrl.text =
          savedManualPrice == '0' ? '' : savedManualPrice;
      _discountCtrl.text = (map['discount'] as String?) ?? '0';
      _discountIsPercent = map['discount_pct'] == true;
      _gstEnabled = map['gst_enabled'] == true;
      _gstAllocationEnabled = map['gst_alloc_enabled'] == true;
      _gstRateCtrl.text = (map['gst_rate'] as String?) ?? '5';
      _goodsAllocCtrl.text = (map['goods_alloc'] as String?) ?? '70';
      _goodsGstCtrl.text = (map['goods_gst'] as String?) ?? '5';
      _servicesAllocCtrl.text = (map['services_alloc'] as String?) ?? '30';
      _servicesGstCtrl.text = (map['services_gst'] as String?) ?? '18';
      _supplyType = map['supply_type'] == 'inter'
          ? GstSupplyType.interState
          : GstSupplyType.intraState;
      _applyRoundOff = map['round_off'] != false;
      _subsidyEnabled = map['subsidy_enabled'] != false;
      _subsidyCtrl.text = (map['subsidy_amount'] as String?) ?? '78000';
      _advanceCtrl.text = (map['advance'] as String?) ?? '0';
      final savedTerms = (map['terms'] as String?) ?? '';
      if (savedTerms.isNotEmpty) _termsCtrl.text = savedTerms;
      final list = (map['items'] as List<dynamic>?) ?? [];
      for (final rawItem in list) {
        final item = rawItem as Map<String, dynamic>;
        _items.add(
          _ProposalItemDraft(
            componentId: item['component_id'] as int?,
            description: (item['description'] as String?) ?? '',
            brandName: (item['brand_name'] as String?) ?? '',
            modelName: (item['model_name'] as String?) ?? '',
            specification: (item['specification'] as String?) ?? '',
            quantity: ((item['quantity'] as num?) ?? 1).toDouble(),
            unit: (item['unit'] as String?) ?? 'Nos',
            purchaseRate: ((item['purchase_rate'] as num?) ?? 0).toDouble(),
            rate: ((item['rate'] as num?) ?? 0).toDouble(),
          ),
        );
      }
      if (_pricingMode == 'itemized' &&
          _items.every((e) => e.rate == 0) &&
          (double.tryParse(_manualFinalPriceCtrl.text.trim()) ?? 0) == 0) {
        _pricingMode = 'manual_final';
      }
    } catch (_) {
      // Ignore corrupted draft
    }
  }

  Future<void> _autoSaveDraft() async {
    if (_isEditing || widget.isCloneSeed || _initializing) return;
    final payload = jsonEncode({
      'customer_id': _customerId,
      'customer_name': _custNameCtrl.text,
      'customer_mobile': _custMobileCtrl.text,
      'customer_address': _custAddressCtrl.text,
      'consumer_number': _consumerNoCtrl.text,
      'system_type': _systemType,
      'panel_brand': _panelBrandName,
      'panel_model': _panelModelName,
      'panel_wattage': _panelWattageCtrl.text,
      'panel_qty': _panelQtyCtrl.text,
      'capacity_kw': _capacityKwCtrl.text,
      'inverter_brand': _inverterBrandName,
      'inverter_model': _inverterModelName,
      'inverter_cap': _inverterCapCtrl.text,
      'structure_type': _structureType,
      'est_gen': _estGenCtrl.text,
      'pricing_mode': _pricingMode,
      'manual_final_price': _manualFinalPriceCtrl.text,
      'discount': _discountCtrl.text,
      'discount_pct': _discountIsPercent,
      'gst_enabled': _gstEnabled,
      'gst_alloc_enabled': _gstAllocationEnabled,
      'gst_rate': _gstRateCtrl.text,
      'goods_alloc': _goodsAllocCtrl.text,
      'goods_gst': _goodsGstCtrl.text,
      'services_alloc': _servicesAllocCtrl.text,
      'services_gst': _servicesGstCtrl.text,
      'supply_type': _supplyType == GstSupplyType.interState ? 'inter' : 'intra',
      'round_off': _applyRoundOff,
      'subsidy_enabled': _subsidyEnabled,
      'subsidy_amount': _subsidyCtrl.text,
      'advance': _advanceCtrl.text,
      'terms': _termsCtrl.text,
      'items': _items.map((e) => e.toJson()).toList(),
    });
    await DatabaseHelper.instance.saveDraft(_draftKey, payload);
  }

  void _applyCustomer(Customer c) {
    _customerId = c.id;
    _custNameCtrl.text = c.name;
    _custMobileCtrl.text = c.mobile;
    _custAddressCtrl.text = c.fullAddress;
    _consumerNoCtrl.text = c.consumerNumber;
  }

  void _recalculateDcCapacity() {
    final wattage = double.tryParse(_panelWattageCtrl.text.trim()) ?? 0;
    final qty = int.tryParse(_panelQtyCtrl.text.trim()) ?? 0;
    final kw = TaxCalculator.calculateDcCapacityKw(
      panelWattage: wattage,
      panelQuantity: qty,
    );
    if (kw > 0) {
      _capacityKwCtrl.text = kw.toStringAsFixed(2);
    }
    _syncSpecsToDefaultItems();
    setState(() {});
    _autoSaveDraft();
  }

  @override
  void dispose() {
    _proposalNoCtrl.dispose();
    _custNameCtrl.dispose();
    _custMobileCtrl.dispose();
    _custAddressCtrl.dispose();
    _consumerNoCtrl.dispose();
    _panelWattageCtrl.dispose();
    _panelQtyCtrl.dispose();
    _capacityKwCtrl.dispose();
    _inverterCapCtrl.dispose();
    _estGenCtrl.dispose();
    _manualFinalPriceCtrl.dispose();
    _priceFocusNode.dispose();
    _discountCtrl.dispose();
    _gstRateCtrl.dispose();
    _goodsAllocCtrl.dispose();
    _goodsGstCtrl.dispose();
    _servicesAllocCtrl.dispose();
    _servicesGstCtrl.dispose();
    _subsidyCtrl.dispose();
    _advanceCtrl.dispose();
    _termsCtrl.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  double get _itemsSubtotal => AppFormatters.round2(
        _items.fold<double>(0, (sum, e) => sum + e.amount),
      );

  double get _totalPurchaseCost => AppFormatters.round2(
        _items.fold<double>(0, (sum, e) => sum + (e.purchaseRate * e.qty)),
      );

  ({
    double subtotal,
    double discountApplied,
    double taxableAmount,
    double cgst,
    double sgst,
    double igst,
    double roundOff,
    double grandTotal,
    double advanceAmount,
    double balanceAmount,
    GstAllocationResult? allocation,
  }) _computeTotals() {
    final advance = double.tryParse(_advanceCtrl.text.trim()) ?? 0;
    final discountInput = double.tryParse(_discountCtrl.text.trim()) ?? 0;

    if (_pricingMode == 'manual_final' && _gstEnabled && _gstAllocationEnabled) {
      final finalPrice =
          double.tryParse(_manualFinalPriceCtrl.text.trim()) ?? 0;
      final alloc = TaxCalculator.calculateGoodsAndServicesAllocation(
        finalPrice: finalPrice,
        discountAmount: discountInput,
        discountIsPercent: _discountIsPercent,
        goodsAllocationPct: double.tryParse(_goodsAllocCtrl.text.trim()) ?? 70,
        goodsGstRate: double.tryParse(_goodsGstCtrl.text.trim()) ?? 5,
        servicesAllocationPct:
            double.tryParse(_servicesAllocCtrl.text.trim()) ?? 30,
        servicesGstRate: double.tryParse(_servicesGstCtrl.text.trim()) ?? 18,
        gstEnabled: _gstEnabled,
        supplyType: _supplyType,
        applyRoundOff: _applyRoundOff,
        advanceAmount: advance,
      );
      return (
        subtotal: alloc.enteredFinalPrice,
        discountApplied: alloc.discountApplied,
        taxableAmount: alloc.taxableBase,
        cgst: alloc.totalCgst,
        sgst: alloc.totalSgst,
        igst: alloc.totalIgst,
        roundOff: alloc.roundOff,
        grandTotal: alloc.grandTotal,
        advanceAmount: alloc.advanceAmount,
        balanceAmount: alloc.balanceAmount,
        allocation: alloc,
      );
    }

    final List<LineItemInput> lineInputs;
    if (_pricingMode == 'manual_final') {
      final finalPrice =
          double.tryParse(_manualFinalPriceCtrl.text.trim()) ?? 0;
      lineInputs = [LineItemInput(quantity: 1, rate: finalPrice)];
    } else {
      lineInputs = _items
          .map((e) => LineItemInput(quantity: e.qty, rate: e.rate))
          .toList();
    }

    final calc = TaxCalculator.calculate(
      items: lineInputs,
      extraDiscountAmount: discountInput,
      extraDiscountIsPercent: _discountIsPercent,
      gstEnabled: _gstEnabled,
      gstRate: double.tryParse(_gstRateCtrl.text.trim()) ?? 0,
      supplyType: _supplyType,
      applyRoundOff: _applyRoundOff,
      paidOrAdvanceAmount: advance,
    );

    return (
      subtotal: calc.subtotal,
      discountApplied: calc.totalDiscount,
      taxableAmount: calc.taxableAmount,
      cgst: calc.cgstAmount,
      sgst: calc.sgstAmount,
      igst: calc.igstAmount,
      roundOff: calc.roundOff,
      grandTotal: calc.grandTotal,
      advanceAmount: calc.paidOrAdvanceAmount,
      balanceAmount: calc.balanceAmount,
      allocation: null,
    );
  }

  Future<void> _pickDate({required bool isValidity}) async {
    final initial = isValidity ? _validityDate : _proposalDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isValidity) {
        _validityDate = picked;
      } else {
        _proposalDate = picked;
        if (_validityDate.isBefore(_proposalDate)) {
          _validityDate = _proposalDate.add(const Duration(days: 15));
        }
      }
    });
  }

  List<_ProposalItemDraft> _buildDefaultItemDrafts() {
    final wattage = _panelWattageCtrl.text.trim();
    final panelQty = int.tryParse(_panelQtyCtrl.text.trim()) ?? 1;
    final invCap = _inverterCapCtrl.text.trim();
    final companyName = widget.appState.settings.companyName;

    return [
      _ProposalItemDraft(
        description: 'Solar PV Modules',
        brandName: _panelBrandName,
        modelName: _panelModelName,
        specification: wattage.isNotEmpty
            ? '$wattage Wp Solar PV Modules'
            : 'Mono PERC / TOPCon DCR Solar PV Modules',
        quantity: panelQty > 0 ? panelQty.toDouble() : 1,
        unit: 'Nos',
      ),
      _ProposalItemDraft(
        description: '$_systemType Solar Inverter',
        brandName: _inverterBrandName,
        modelName: _inverterModelName,
        specification: invCap.isNotEmpty
            ? '$invCap $_systemType Inverter'
            : 'Single / Three Phase MPPT IP65 Inverter',
        quantity: 1,
        unit: 'Nos',
      ),
      _ProposalItemDraft(
        description: 'Mounting Structure',
        brandName: 'Sunurja Standard',
        modelName: 'GI Elevated',
        specification: 'Hot-Dip Galvanized 80x40x2.0 mm GI Pipe',
        quantity: 1,
        unit: 'Set',
      ),
      _ProposalItemDraft(
        description: 'DC Cable',
        brandName: 'Polycab',
        modelName: '4 sq.mm',
        specification: 'Solar UV Protected TUV Certified Cable',
        quantity: 1,
        unit: 'As Required',
      ),
      _ProposalItemDraft(
        description: 'AC Cable',
        brandName: 'Polycab',
        modelName: '2 Core 4 sq.mm',
        specification: 'Armoured Copper AC Cable',
        quantity: 1,
        unit: 'As Required',
      ),
      _ProposalItemDraft(
        description: 'ACDB & DCDB',
        brandName: 'L&T',
        modelName: 'IP65 Protection Box',
        specification: 'Type-2 SPD, MCB & DC Fuse Isolator',
        quantity: 1,
        unit: 'Set',
      ),
      _ProposalItemDraft(
        description: 'Earthing Electrodes & LA',
        brandName: 'TruePower',
        modelName: 'Chemical Earthing',
        specification: '3x Copper Bonded Rod + Lightning Arrester',
        quantity: 1,
        unit: 'Set',
      ),
      _ProposalItemDraft(
        description: 'Installation & Commissioning',
        brandName: companyName,
        specification:
            'Complete Turnkey Installation & Net Metering Assistance',
        quantity: 1,
        unit: 'Lot',
      ),
    ];
  }

  void _syncSpecsToDefaultItems() {
    final wattage = _panelWattageCtrl.text.trim();
    final panelQty = int.tryParse(_panelQtyCtrl.text.trim()) ?? 0;
    final invCap = _inverterCapCtrl.text.trim();

    for (final item in _items) {
      final desc = item.descCtrl.text.trim().toLowerCase();
      if (desc == 'solar pv modules') {
        item.brandName = _panelBrandName;
        item.modelName = _panelModelName;
        if (panelQty > 0) {
          item.qtyCtrl.text = AppFormatters.quantity(panelQty.toDouble());
        }
        if (wattage.isNotEmpty &&
            (item.specification.isEmpty ||
                item.specification.endsWith('Solar PV Modules'))) {
          item.specification = '$wattage Wp Solar PV Modules';
        }
      } else if (desc.endsWith('solar inverter') ||
          desc == 'grid-tied inverter') {
        if (desc.endsWith('solar inverter')) {
          item.descCtrl.text = '$_systemType Solar Inverter';
        }
        item.brandName = _inverterBrandName;
        item.modelName = _inverterModelName;
        if (invCap.isNotEmpty &&
            (item.specification.isEmpty ||
                item.specification.contains('Inverter'))) {
          item.specification = '$invCap $_systemType Inverter';
        }
      }
    }
  }

  void _autoPopulateItemsFromSpecs() {
    setState(() {
      for (final d in _items) {
        d.dispose();
      }
      _items
        ..clear()
        ..addAll(_buildDefaultItemDrafts());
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
        _ProposalItemDraft(
          componentId: comp.id,
          description: comp.componentName,
          brandName: comp.brandName,
          modelName: comp.modelName,
          specification: comp.specificationName.isNotEmpty
              ? comp.specificationName
              : comp.wattageCapacity,
          quantity: 1,
          unit: comp.unitName,
          purchaseRate: comp.purchaseRate,
          rate: comp.sellingRate,
        ),
      );
    });
    _autoSaveDraft();
  }

  Proposal _buildProposalObject() {
    final totals = _computeTotals();
    final proposalItems = _items
        .where((e) => e.descCtrl.text.trim().isNotEmpty)
        .toList()
        .asMap()
        .entries
        .map(
          (entry) => ProposalItem(
            componentId: entry.value.componentId,
            description: entry.value.descCtrl.text.trim(),
            brandName: entry.value.brandName,
            modelName: entry.value.modelName,
            specification: entry.value.specification,
            quantity: entry.value.qty,
            unit: entry.value.unit,
            purchaseRate: entry.value.purchaseRate,
            rate: entry.value.rate,
            amount: entry.value.amount,
            sortOrder: entry.key,
            itemCategory: ProposalItem.inferCategory(
              entry.value.descCtrl.text.trim(),
              entry.value.itemCategory,
            ),
          ),
        )
        .toList();

    final alloc = totals.allocation;
    return Proposal(
      id: _savedProposalId,
      proposalNumber: _proposalNoCtrl.text.trim(),
      proposalDate: AppFormatters.dateIso(_proposalDate),
      validityDate: AppFormatters.dateIso(_validityDate),
      customerId: _customerId,
      customerName: _custNameCtrl.text.trim(),
      customerMobile: _custMobileCtrl.text.trim(),
      customerAddress: _custAddressCtrl.text.trim(),
      consumerNumber: _consumerNoCtrl.text.trim(),
      siteId: _siteId,
      copiedFromProposalId: _copiedFromProposalId,
      systemCapacityKw: double.tryParse(_capacityKwCtrl.text.trim()) ?? 0,
      panelBrand: _panelBrandName,
      panelModel: _panelModelName,
      panelWattage: double.tryParse(_panelWattageCtrl.text.trim()) ?? 0,
      panelQuantity: int.tryParse(_panelQtyCtrl.text.trim()) ?? 0,
      inverterBrand: _inverterBrandName,
      inverterModel: _inverterModelName,
      inverterCapacity: _inverterCapCtrl.text.trim(),
      structureType: _structureType,
      systemType: _systemType,
      estimatedGeneration: _estGenCtrl.text.trim(),
      pricingMode: _pricingMode,
      manualFinalPrice:
          double.tryParse(_manualFinalPriceCtrl.text.trim()) ?? 0,
      gstAllocationEnabled: _gstEnabled && _gstAllocationEnabled,
      goodsAllocationPct: double.tryParse(_goodsAllocCtrl.text.trim()) ?? 70,
      goodsGstRate: double.tryParse(_goodsGstCtrl.text.trim()) ?? 5,
      servicesAllocationPct:
          double.tryParse(_servicesAllocCtrl.text.trim()) ?? 30,
      servicesGstRate: double.tryParse(_servicesGstCtrl.text.trim()) ?? 18,
      goodsTaxable: alloc?.goodsTaxable ?? 0,
      goodsGstAmount: alloc?.goodsGstAmount ?? 0,
      servicesTaxable: alloc?.servicesTaxable ?? 0,
      servicesGstAmount: alloc?.servicesGstAmount ?? 0,
      subtotal: totals.subtotal,
      discount: double.tryParse(_discountCtrl.text.trim()) ?? 0,
      discountIsPercent: _discountIsPercent,
      gstEnabled: _gstEnabled,
      gstRate: _gstAllocationEnabled
          ? 0
          : (double.tryParse(_gstRateCtrl.text.trim()) ?? 0),
      supplyType: _supplyType,
      cgst: totals.cgst,
      sgst: totals.sgst,
      igst: totals.igst,
      applyRoundOff: _applyRoundOff,
      roundOff: totals.roundOff,
      grandTotal: totals.grandTotal,
      subsidyEnabled: _subsidyEnabled,
      subsidyAmount: double.tryParse(_subsidyCtrl.text.trim()) ?? 0,
      advanceAmount: totals.advanceAmount,
      balanceAmount: totals.balanceAmount,
      termsAndConditions: _termsCtrl.text.trim(),
      items: proposalItems,
      createdAt: _createdAt,
    );
  }

  Future<Proposal?> _saveProposal() async {
    if (!_formKey.currentState!.validate()) return null;
    if (_items.every((e) => e.descCtrl.text.trim().isEmpty)) {
      _autoPopulateItemsFromSpecs();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Loaded default Components & Material List. Please review and tap Save again.',
          ),
        ),
      );
      return null;
    }

    final checkTotals = _computeTotals();
    if (checkTotals.grandTotal <= 0) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('System Price is ₹0'),
          content: const Text(
            'Total Solar System Price is currently ₹0.00. Would you like to enter the system price first?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save ₹0 Anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Enter Price'),
            ),
          ],
        ),
      );
      if (proceed != true) {
        if (_pricingMode != 'manual_final') {
          setState(() => _pricingMode = 'manual_final');
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _priceFocusNode.requestFocus();
        });
        return null;
      }
    }

    setState(() => _saving = true);
    try {
      final wasNew = !_isEditing;
      final proposal = _buildProposalObject();
      final savedId = await DatabaseHelper.instance.saveProposal(proposal);
      if (wasNew && !widget.isCloneSeed) {
        await DatabaseHelper.instance.clearDraft(_draftKey);
      }
      final loaded = await DatabaseHelper.instance.getProposalById(savedId);
      await widget.appState.refresh();
      if (mounted) {
        setState(() {
          _savedProposalId = savedId;
          _createdAt = loaded?.createdAt ?? _createdAt;
          if (loaded != null) {
            _proposalNoCtrl.text = loaded.proposalNumber;
          }
        });
      } else {
        _savedProposalId = savedId;
      }
      return loaded ?? proposal.copyWith(id: savedId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save proposal: $e'),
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
    final saved = await _saveProposal();
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Proposal ${saved.proposalNumber} saved.'),
        backgroundColor: AppColors.secondaryGreen,
      ),
    );
    Navigator.of(context).pop(saved);
  }

  Future<void> _saveAndPreviewPdf() async {
    final saved = await _saveProposal();
    if (saved == null || !mounted) return;

    final bytes = await PdfService.instance.generateProposalPdf(
      proposal: saved,
      company: widget.appState.settings,
    );
    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Proposal ${saved.proposalNumber}',
          fileName: 'Proposal_${saved.proposalNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.proposalWhatsAppMessage(
            customerName: saved.customerName,
            proposalNumber: saved.proposalNumber,
          ),
          whatsAppButtonLabel: 'Share Proposal on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _cloneThisProposal() async {
    final current = _buildProposalObject();
    final cloned = await DatabaseHelper.instance.prepareClonedProposal(current);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProposalFormScreen(
          appState: widget.appState,
          existingProposal: cloned,
          isCloneSeed: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseHelper.instance;
    final totals = _computeTotals();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _piOnly
              ? 'Change Panel / Inverter'
              : (widget.isCloneSeed
                  ? 'Clone Proposal'
                  : (_isEditing ? 'Edit Proposal' : 'New Solar Proposal')),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Clone / Duplicate Proposal',
              onPressed: _saving ? null : _cloneThisProposal,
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
                        color: _piOnly
                            ? const Color(0xFFFFF8E1)
                            : AppColors.secondaryGreenLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _piOnly
                              ? AppColors.warningAmber
                              : AppColors.secondaryGreen,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _piOnly ? Icons.swap_horiz_rounded : Icons.copy_rounded,
                            color: _piOnly
                                ? AppColors.warningAmber
                                : AppColors.secondaryGreen,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _piOnly
                                  ? 'Panel & Inverter Only Change Mode: Only Solar Panel and Solar Inverter can be modified. Structure, cables, electricals, customer details & terms remain locked. Original proposal stays untouched.'
                                  : 'Cloned Proposal: New number & dates assigned. Edit freely — original proposal will remain unchanged.',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDarkBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SectionHeader(title: 'Proposal Details'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _proposalNoCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Proposal Number *',
                              prefixIcon: Icon(Icons.tag),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _DateField(
                                  label: 'Proposal Date',
                                  date: _proposalDate,
                                  onTap: () => _pickDate(isValidity: false),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _DateField(
                                  label: 'Valid Till',
                                  date: _validityDate,
                                  onTap: () => _pickDate(isValidity: true),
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
                    title: 'Customer Information',
                    trailing: _piOnly
                        ? const Chip(label: Text('Locked'))
                        : TextButton.icon(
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
                  AbsorbPointer(
                    absorbing: _piOnly,
                    child: Opacity(
                      opacity: _piOnly ? 0.72 : 1,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _custNameCtrl,
                                readOnly: _piOnly,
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
                                readOnly: _piOnly,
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
                                readOnly: _piOnly,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Address',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _consumerNoCtrl,
                                readOnly: _piOnly,
                                decoration: const InputDecoration(
                                  labelText: 'Consumer Number (Optional)',
                                  prefixIcon:
                                      Icon(Icons.electric_meter_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(
                    title: 'Solar System Specifications',
                    subtitle: 'DC Capacity = Panel Wattage × Panel Qty ÷ 1000',
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<String>(
                            segments: SolarPresets.systemTypes
                                .map((t) => ButtonSegment(
                                      value: t,
                                      label: Text(t),
                                    ))
                                .toList(),
                            selected: {_systemType},
                            onSelectionChanged: (s) {
                              setState(() {
                                _systemType = s.first;
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Panel Company / Brand',
                            valueText: _panelBrandName,
                            loadOptions: () => db.getBrands(),
                            onAddNew: (name) => db.upsertBrand(name),
                            onSelected: (opt) {
                              setState(() {
                                _panelBrandId = opt.id;
                                _panelBrandName = opt.name;
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                            onClear: () {
                              setState(() {
                                _panelBrandId = null;
                                _panelBrandName = '';
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Panel Model',
                            valueText: _panelModelName,
                            loadOptions: () =>
                                db.getModels(brandId: _panelBrandId),
                            onAddNew: (name) =>
                                db.upsertModel(name, brandId: _panelBrandId),
                            onSelected: (opt) {
                              setState(() {
                                _panelModelName = opt.name;
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                            onClear: () {
                              setState(() {
                                _panelModelName = '';
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _panelWattageCtrl,
                                  onChanged: (_) => _recalculateDcCapacity(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Panel Wattage (Wp)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: _panelQtyCtrl,
                                  onChanged: (_) => _recalculateDcCapacity(),
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Panel Qty (Nos)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _capacityKwCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Total DC Capacity (kW)',
                              helperText:
                                  'Auto-calculated from Wattage × Qty ÷ 1000',
                              prefixIcon: Icon(Icons.bolt_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Inverter Company / Brand',
                            valueText: _inverterBrandName,
                            loadOptions: () => db.getBrands(),
                            onAddNew: (name) => db.upsertBrand(name),
                            onSelected: (opt) {
                              setState(() {
                                _inverterBrandId = opt.id;
                                _inverterBrandName = opt.name;
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                            onClear: () {
                              setState(() {
                                _inverterBrandId = null;
                                _inverterBrandName = '';
                                _syncSpecsToDefaultItems();
                              });
                              _autoSaveDraft();
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: SearchableMasterDropdown(
                                  label: 'Inverter Model',
                                  valueText: _inverterModelName,
                                  loadOptions: () =>
                                      db.getModels(brandId: _inverterBrandId),
                                  onAddNew: (name) => db.upsertModel(
                                    name,
                                    brandId: _inverterBrandId,
                                  ),
                                  onSelected: (opt) {
                                    setState(() {
                                      _inverterModelName = opt.name;
                                      _syncSpecsToDefaultItems();
                                    });
                                    _autoSaveDraft();
                                  },
                                  onClear: () {
                                    setState(() {
                                      _inverterModelName = '';
                                      _syncSpecsToDefaultItems();
                                    });
                                    _autoSaveDraft();
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _inverterCapCtrl,
                                  onChanged: (_) {
                                    setState(() => _syncSpecsToDefaultItems());
                                    _autoSaveDraft();
                                  },
                                  decoration: const InputDecoration(
                                    labelText: 'Inverter AC Cap.',
                                    hintText: 'e.g. 3 kW',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: const EdgeInsets.only(top: 6),
                            initiallyExpanded: _structureType.isNotEmpty ||
                                _estGenCtrl.text.trim().isNotEmpty,
                            title: Text(
                              _piOnly
                                  ? 'Structure & Est. Generation (Locked)'
                                  : 'Optional: Structure & Est. Generation',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            children: [
                              AbsorbPointer(
                                absorbing: _piOnly,
                                child: Opacity(
                                  opacity: _piOnly ? 0.72 : 1,
                                  child: Column(
                                    children: [
                                      SearchableMasterDropdown(
                                        label: 'Structure Type',
                                        valueText: _structureType,
                                        loadOptions: () =>
                                            db.getSpecifications(),
                                        onAddNew: (name) =>
                                            db.upsertSpecification(name),
                                        onSelected: (opt) {
                                          setState(() {
                                            _structureType = opt.name;
                                            _syncSpecsToDefaultItems();
                                          });
                                          _autoSaveDraft();
                                        },
                                        onClear: () {
                                          setState(() {
                                            _structureType = '';
                                            _syncSpecsToDefaultItems();
                                          });
                                          _autoSaveDraft();
                                        },
                                      ),
                                      const SizedBox(height: 12),
                                      TextFormField(
                                        controller: _estGenCtrl,
                                        readOnly: _piOnly,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Estimated Generation (Optional)',
                                          hintText: 'e.g. ~12 Units / Day',
                                        ),
                                      ),
                                    ],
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
                    title: 'Components & Material List (${_items.length})',
                    subtitle: _editMaterialList || _pricingMode == 'itemized'
                        ? 'Tap item tune icon to edit Brand, Model & Spec'
                        : 'Standard solar BOM pre-filled (Panel & Inverter sync automatically)',
                    trailing: TextButton.icon(
                      onPressed: () => setState(
                        () => _editMaterialList = !_editMaterialList,
                      ),
                      icon: Icon(
                        _editMaterialList
                            ? Icons.check_circle_outline
                            : Icons.edit_outlined,
                        size: 17,
                      ),
                      label: Text(_editMaterialList ? 'Done' : 'Edit List'),
                    ),
                  ),
                  if (!_editMaterialList && _pricingMode == 'manual_final') ...[
                    Card(
                      child: Column(
                        children: _items.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final item = entry.value;
                          final qtyLabel =
                              item.unit.trim().toLowerCase() == 'as required'
                                  ? 'As Required'
                                  : '${AppFormatters.quantity(item.qty)} ${item.unit}';
                          final brandText = item.brandName.trim().isNotEmpty
                              ? item.brandName.trim()
                              : 'As Selected';
                          final specParts = [
                            brandText,
                            if (item.modelName.trim().isNotEmpty)
                              item.modelName.trim(),
                            if (item.specification.trim().isNotEmpty)
                              item.specification.trim(),
                          ].join(' • ');
                          return ListTile(
                            dense: true,
                            onTap: () => setState(() {
                              _editMaterialList = true;
                              item.expanded = true;
                            }),
                            leading: CircleAvatar(
                              radius: 13,
                              backgroundColor: AppColors.surfaceTint,
                              child: Text(
                                '${idx + 1}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDarkBlue,
                                ),
                              ),
                            ),
                            title: Text(
                              item.descCtrl.text.trim(),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              specParts,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: Text(
                              qtyLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDarkBlue,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ] else ...[
                    if (!_piOnly) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _autoPopulateItemsFromSpecs,
                          icon: const Icon(
                            Icons.playlist_add_check_outlined,
                            size: 17,
                          ),
                          label: const Text('Reset Default List'),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _addFromComponentMaster,
                              icon: const Icon(
                                Icons.playlist_add_rounded,
                                size: 19,
                              ),
                              label: const Text('From Master'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                setState(
                                  () => _items.add(
                                    _ProposalItemDraft(expanded: true),
                                  ),
                                );
                                _autoSaveDraft();
                              },
                              icon: const Icon(
                                Icons.add_circle_outline,
                                size: 18,
                              ),
                              label: const Text('Custom Item'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    ..._items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      final isItemLocked = _piOnly && !item.isPanelOrInverter;
                      final metaLine = [
                        if (item.brandName.isNotEmpty) item.brandName,
                        if (item.modelName.isNotEmpty) item.modelName,
                        if (item.specification.isNotEmpty) item.specification,
                      ].join(' • ');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          color: isItemLocked ? Colors.grey.shade100 : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      isItemLocked
                                          ? 'Item #${idx + 1} (Locked)'
                                          : 'Item #${idx + 1}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: isItemLocked
                                            ? AppColors.textSecondary
                                            : AppColors.primaryDarkBlue,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      AppFormatters.currency(item.amount),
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
                                    if (_items.length > 1 && !_piOnly)
                                      IconButton(
                                        tooltip: 'Remove Item',
                                        onPressed: () {
                                          setState(() {
                                            final removed =
                                                _items.removeAt(idx);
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
                                AbsorbPointer(
                                  absorbing: isItemLocked,
                                  child: Opacity(
                                    opacity: isItemLocked ? 0.72 : 1,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                if (!item.expanded)
                                  InkWell(
                                    onTap: () =>
                                        setState(() => item.expanded = true),
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Text(
                                        metaLine.isNotEmpty
                                            ? (item.brandName.isEmpty
                                                ? '$metaLine • Tap to select Brand'
                                                : metaLine)
                                            : 'Tap to select Brand, Model & Specification',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: item.brandName.isEmpty
                                              ? AppColors.primaryDarkBlue
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                TextFormField(
                                  controller: item.descCtrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Component / Item Name *',
                                  ),
                                ),
                                if (item.expanded) ...[
                                  const SizedBox(height: 10),
                                  SearchableMasterDropdown(
                                    label: 'Company / Brand',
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
                                              () =>
                                                  item.specification = opt.name,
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
                                    controller: item.purchaseRateCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Purchase Rate (₹) — Internal Cost',
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: item.qtyCtrl,
                                        onChanged: (_) => setState(() {}),
                                        keyboardType: const TextInputType
                                            .numberWithOptions(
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
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 3,
                                      child: TextFormField(
                                        controller: item.rateCtrl,
                                        onChanged: (_) => setState(() {}),
                                        keyboardType: const TextInputType
                                            .numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: const InputDecoration(
                                          labelText: 'Selling Rate (₹)',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 12),
                  const SectionHeader(
                    title: 'System Price, Subsidy & Advance',
                    subtitle: 'Enter final package price & optional subsidy',
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_pricingMode == 'manual_final') ...[
                            TextFormField(
                              controller: _manualFinalPriceCtrl,
                              focusNode: _priceFocusNode,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: _gstAllocationEnabled
                                    ? 'Final Customer Price (GST Inclusive) (₹)'
                                    : 'Total Solar System Price (₹) *',
                                hintText: 'e.g. 185000',
                                prefixIcon: const Icon(Icons.currency_rupee),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: const EdgeInsets.only(top: 6),
                            initiallyExpanded: _gstEnabled ||
                                _pricingMode == 'itemized' ||
                                (double.tryParse(_discountCtrl.text.trim()) ??
                                        0) >
                                    0,
                            title: const Text(
                              'Optional: Discount, GST Split & Pricing Mode',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            children: [
                              SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'manual_final',
                                    label: Text('Final System Price'),
                                  ),
                                  ButtonSegment(
                                    value: 'itemized',
                                    label: Text('Component Sum'),
                                  ),
                                ],
                                selected: {_pricingMode},
                                onSelectionChanged: (s) {
                                  setState(() {
                                    _pricingMode = s.first;
                                    if (_pricingMode == 'itemized') {
                                      _editMaterialList = true;
                                    } else if ((double.tryParse(
                                              _manualFinalPriceCtrl.text.trim(),
                                            ) ??
                                            0) ==
                                        0 &&
                                        _itemsSubtotal > 0) {
                                      _manualFinalPriceCtrl.text =
                                          _itemsSubtotal.toString();
                                    }
                                  });
                                  _autoSaveDraft();
                                },
                              ),
                              if (_totalPurchaseCost > 0) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Internal Purchase Cost: ${AppFormatters.currency(_totalPurchaseCost)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _discountCtrl,
                                      onChanged: (_) => setState(() {}),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: _discountIsPercent
                                            ? 'Discount (%)'
                                            : 'Discount (₹)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  ChoiceChip(
                                    label: const Text('₹'),
                                    selected: !_discountIsPercent,
                                    onSelected: (_) {
                                      setState(() => _discountIsPercent = false);
                                      _autoSaveDraft();
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  ChoiceChip(
                                    label: const Text('%'),
                                    selected: _discountIsPercent,
                                    onSelected: (_) {
                                      setState(() => _discountIsPercent = true);
                                      _autoSaveDraft();
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Include GST Breakdown'),
                                value: _gstEnabled,
                                onChanged: (val) {
                                  setState(() => _gstEnabled = val);
                                  _autoSaveDraft();
                                },
                              ),
                              if (_gstEnabled) ...[
                                if (_pricingMode == 'manual_final')
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Goods & Services GST Allocation',
                                    ),
                                    subtitle: const Text(
                                      'Split inclusive price (e.g. 70% Goods @ 5% + 30% Services @ 18%)',
                                    ),
                                    value: _gstAllocationEnabled,
                                    onChanged: (val) {
                                      setState(
                                        () => _gstAllocationEnabled = val,
                                      );
                                      _autoSaveDraft();
                                    },
                                  ),
                                if (_pricingMode == 'manual_final' &&
                                    _gstAllocationEnabled) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _goodsAllocCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: const InputDecoration(
                                            labelText: 'Goods %',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _goodsGstCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: const InputDecoration(
                                            labelText: 'Goods GST %',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _servicesAllocCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: const InputDecoration(
                                            labelText: 'Services %',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _servicesGstCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: const InputDecoration(
                                            labelText: 'Services GST %',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Note: Verify GST classification & applicable rates before issuing final tax invoices.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.warningAmber,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ] else ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _gstRateCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: const InputDecoration(
                                            labelText: 'GST %',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ...[5.0, 18.0].map(
                                        (rate) => Padding(
                                          padding:
                                              const EdgeInsets.only(left: 6),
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
                                ],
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
                              ],
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Round-off Grand Total'),
                                value: _applyRoundOff,
                                onChanged: (val) {
                                  setState(() => _applyRoundOff = val);
                                  _autoSaveDraft();
                                },
                              ),
                            ],
                          ),
                          const Divider(),
                          if (totals.discountApplied > 0 || _gstEnabled)
                            _TotalRow(
                              _pricingMode == 'manual_final'
                                  ? 'Base / Entered Price'
                                  : 'Subtotal',
                              totals.subtotal,
                            ),
                          if (totals.discountApplied > 0)
                            _TotalRow('Discount', -totals.discountApplied),
                          if (_gstEnabled) ...[
                            _TotalRow('Taxable Base', totals.taxableAmount),
                            if (totals.allocation != null) ...[
                              _TotalRow(
                                'Goods Taxable (${AppFormatters.quantity(totals.allocation!.goodsAllocationPct)}%)',
                                totals.allocation!.goodsTaxable,
                              ),
                              _TotalRow(
                                'Goods GST (${AppFormatters.quantity(totals.allocation!.goodsGstRate)}%)',
                                totals.allocation!.goodsGstAmount,
                              ),
                              _TotalRow(
                                'Services Taxable (${AppFormatters.quantity(totals.allocation!.servicesAllocationPct)}%)',
                                totals.allocation!.servicesTaxable,
                              ),
                              _TotalRow(
                                'Services GST (${AppFormatters.quantity(totals.allocation!.servicesGstRate)}%)',
                                totals.allocation!.servicesGstAmount,
                              ),
                            ],
                            if (_supplyType == GstSupplyType.intraState) ...[
                              _TotalRow('Total CGST', totals.cgst),
                              _TotalRow('Total SGST', totals.sgst),
                            ] else
                              _TotalRow('Total IGST', totals.igst),
                          ],
                          if (totals.roundOff.abs() > 0.001)
                            _TotalRow('Round-off', totals.roundOff),
                          _TotalRow(
                            'Final System Price',
                            totals.grandTotal,
                            highlight: true,
                          ),
                          const Divider(),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'PM Surya Ghar – Eligible Subsidy',
                            ),
                            subtitle: const Text(
                              'Show estimated post-subsidy cost on Proposal PDF',
                            ),
                            value: _subsidyEnabled,
                            onChanged: (val) {
                              setState(() => _subsidyEnabled = val);
                              _autoSaveDraft();
                            },
                          ),
                          if (_subsidyEnabled) ...[
                            TextFormField(
                              controller: _subsidyCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Eligible Government Subsidy (₹)',
                                helperText:
                                    'Default illustrative ₹78,000 — edit per eligibility',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryGreenLight,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.secondaryGreen,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Effective Cost After Subsidy',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondaryGreen,
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.currency(
                                      TaxCalculator
                                          .calculateEffectiveCostAfterSubsidy(
                                        finalSystemPrice: totals.grandTotal,
                                        subsidyEnabled: _subsidyEnabled,
                                        subsidyAmount: double.tryParse(
                                              _subsidyCtrl.text.trim(),
                                            ) ??
                                            0,
                                      ),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondaryGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _advanceCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Advance Amount (₹)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          _TotalRow(
                            'Remaining Payment to Company',
                            totals.balanceAmount,
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      initiallyExpanded: false,
                      title: const Text(
                        'Terms & Conditions (Pre-filled)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      children: [
                        TextFormField(
                          controller: _termsCtrl,
                          readOnly: _piOnly,
                          maxLines: 5,
                          decoration: InputDecoration(
                            labelText: _piOnly
                                ? 'Terms & Conditions (Locked)'
                                : 'Terms & Conditions',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                    ),
                  ),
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

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(AppFormatters.dateDisplay(date)),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(
    this.label,
    this.amount, {
    this.highlight = false,
    this.bold = false,
  });

  final String label;
  final double amount;
  final bool highlight;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: highlight ? 16 : 13.5,
      fontWeight: (highlight || bold) ? FontWeight.w700 : FontWeight.w500,
      color: highlight ? AppColors.primaryDarkBlue : AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label, style: style)),
          Text(AppFormatters.currency(amount), style: style),
        ],
      ),
    );
  }
}
