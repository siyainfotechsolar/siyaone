import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_site.dart';
import '../../widgets/component_picker_sheet.dart';
import '../../widgets/customer_picker_sheet.dart';
import '../../widgets/section_header.dart';

class SiteSurveyFormScreen extends StatefulWidget {
  const SiteSurveyFormScreen({
    super.key,
    required this.appState,
    this.existingSite,
    this.initialCustomer,
  });

  final AppState appState;
  final CustomerSite? existingSite;
  final Customer? initialCustomer;

  @override
  State<SiteSurveyFormScreen> createState() => _SiteSurveyFormScreenState();
}

class _SiteSurveyFormScreenState extends State<SiteSurveyFormScreen> {
  final _formKey = GlobalKey<FormState>();

  Customer? _selectedCustomer;
  late final TextEditingController _siteNameCtrl;
  late final TextEditingController _siteAddressCtrl;
  late final TextEditingController _gpsLatCtrl;
  late final TextEditingController _gpsLngCtrl;
  late final TextEditingController _gpsAddressCtrl;
  late final TextEditingController _roofLengthCtrl;
  late final TextEditingController _roofWidthCtrl;
  late final TextEditingController _proposedKwCtrl;

  // Solar Panel Calculation
  late final TextEditingController _panelBrandCtrl;
  late final TextEditingController _panelModelCtrl;
  late final TextEditingController _panelWattageCtrl;
  late final TextEditingController _panelQtyCtrl;

  // Inverter
  late final TextEditingController _inverterBrandCtrl;
  late final TextEditingController _inverterModelCtrl;
  late final TextEditingController _inverterAcKwCtrl;
  late final TextEditingController _inverterQtyCtrl;

  // Structure Calculation
  late final TextEditingController _gi40x40Ctrl;
  late final TextEditingController _gi80x40Ctrl;
  late final TextEditingController _rafterLenCtrl;
  late final TextEditingController _purlinLenCtrl;
  late final TextEditingController _purlinQtyCtrl;
  late final TextEditingController _structureHeightCtrl;
  late final TextEditingController _panelGapCtrl;
  late final TextEditingController _totalPipeQtyCtrl;
  late final TextEditingController _pipeWeightCtrl;
  late final TextEditingController _structureCostCtrl;

  // Site Cost Breakdown
  late final TextEditingController _materialCostCtrl;
  late final TextEditingController _labourCostCtrl;
  late final TextEditingController _transportCostCtrl;
  late final TextEditingController _installationCostCtrl;
  late final TextEditingController _otherCostCtrl;
  late final TextEditingController _totalSiteCostCtrl;
  late final TextEditingController _agreedAmountCtrl;
  late final TextEditingController _notesCtrl;

  late String _roofType;
  late String _siteStatus;
  late List<String> _photoUrls;
  late List<ElectricalMaterialItem> _electricalMaterials;

  bool _manualTotalCostOverride = false;
  bool _capturingGps = false;
  bool _saving = false;

  bool get _isEditing => widget.existingSite != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existingSite;
    _siteNameCtrl = TextEditingController(text: s?.siteName ?? '');
    _siteAddressCtrl = TextEditingController(text: s?.siteAddress ?? '');
    _gpsLatCtrl = TextEditingController(
      text: s?.gpsLat != null ? s!.gpsLat!.toStringAsFixed(6) : '',
    );
    _gpsLngCtrl = TextEditingController(
      text: s?.gpsLng != null ? s!.gpsLng!.toStringAsFixed(6) : '',
    );
    _gpsAddressCtrl = TextEditingController(text: s?.gpsAddress ?? '');
    _roofLengthCtrl = TextEditingController(text: _fmt(s?.roofLength));
    _roofWidthCtrl = TextEditingController(text: _fmt(s?.roofWidth));
    _proposedKwCtrl = TextEditingController(text: _fmt(s?.proposedCapacityKw));

    _panelBrandCtrl = TextEditingController(text: s?.panelBrand ?? '');
    _panelModelCtrl = TextEditingController(text: s?.panelModel ?? '');
    _panelWattageCtrl = TextEditingController(
      text: (s?.panelWattage ?? 0) > 0 ? _fmt(s?.panelWattage) : '550',
    );
    _panelQtyCtrl = TextEditingController(
      text: (s?.panelQuantity ?? 0) > 0 ? '${s!.panelQuantity}' : '6',
    );

    _inverterBrandCtrl = TextEditingController(text: s?.inverterBrand ?? '');
    _inverterModelCtrl = TextEditingController(text: s?.inverterModel ?? '');
    _inverterAcKwCtrl = TextEditingController(text: s?.inverterAcKw ?? '3 kW');
    _inverterQtyCtrl = TextEditingController(
      text: '${s?.inverterQuantity ?? 1}',
    );

    _gi40x40Ctrl = TextEditingController(text: _fmt(s?.giPipe40x40));
    _gi80x40Ctrl = TextEditingController(text: _fmt(s?.giPipe80x40));
    _rafterLenCtrl = TextEditingController(text: _fmt(s?.rafterLength));
    _purlinLenCtrl = TextEditingController(text: _fmt(s?.purlinLength));
    _purlinQtyCtrl = TextEditingController(
      text: (s?.purlinQty ?? 0) > 0 ? '${s!.purlinQty}' : '',
    );
    _structureHeightCtrl = TextEditingController(
      text: (s?.structureHeight ?? 0) > 0 ? _fmt(s?.structureHeight) : '4.5',
    );
    _panelGapCtrl = TextEditingController(
      text: (s?.panelGap ?? 0) > 0 ? _fmt(s?.panelGap) : '1',
    );
    _totalPipeQtyCtrl = TextEditingController(text: _fmt(s?.totalPipeQty));
    _pipeWeightCtrl = TextEditingController(text: _fmt(s?.estimatedPipeWeight));
    _structureCostCtrl = TextEditingController(text: _fmt(s?.structureCost));

    _materialCostCtrl = TextEditingController(text: _fmt(s?.materialCost));
    _labourCostCtrl = TextEditingController(text: _fmt(s?.labourCost));
    _transportCostCtrl = TextEditingController(text: _fmt(s?.transportCost));
    _installationCostCtrl =
        TextEditingController(text: _fmt(s?.installationCost));
    _otherCostCtrl = TextEditingController(text: _fmt(s?.otherCost));
    _totalSiteCostCtrl = TextEditingController(text: _fmt(s?.totalSiteCost));
    _agreedAmountCtrl = TextEditingController(text: _fmt(s?.agreedAmount));
    _notesCtrl = TextEditingController(text: s?.notes ?? '');

    _roofType = CustomerSite.roofTypes.contains(s?.roofType)
        ? s!.roofType
        : CustomerSite.roofTypes.first;
    _siteStatus = CustomerSite.siteStatuses.contains(s?.siteStatus)
        ? s!.siteStatus
        : CustomerSite.siteStatuses.first;
    _photoUrls = List<String>.from(s?.photoUrls ?? const []);
    _electricalMaterials = s != null && s.electricalMaterials.isNotEmpty
        ? List<ElectricalMaterialItem>.from(s.electricalMaterials)
        : ElectricalMaterialItem.defaultChecklist();

    _initCustomer();
  }

  static String _fmt(double? v) {
    if (v == null || v == 0) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  double _num(TextEditingController ctrl) =>
      double.tryParse(ctrl.text.trim()) ?? 0;

  double get _calculatedDcKw => CustomerSite.calculateTotalDcKw(
        _num(_panelWattageCtrl),
        int.tryParse(_panelQtyCtrl.text.trim()) ?? 0,
      );

  double get _electricalTotal => _electricalMaterials.fold<double>(
        0,
        (sum, item) => sum + item.amount,
      );

  Future<void> _initCustomer() async {
    if (widget.initialCustomer != null) {
      setState(() {
        _selectedCustomer = widget.initialCustomer;
        if (_siteAddressCtrl.text.trim().isEmpty) {
          _siteAddressCtrl.text = widget.initialCustomer!.fullAddress;
        }
      });
      return;
    }
    if (widget.existingSite != null) {
      final c = await DatabaseHelper.instance
          .getCustomerById(widget.existingSite!.customerId);
      if (mounted && c != null) {
        setState(() => _selectedCustomer = c);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _siteNameCtrl,
      _siteAddressCtrl,
      _gpsLatCtrl,
      _gpsLngCtrl,
      _gpsAddressCtrl,
      _roofLengthCtrl,
      _roofWidthCtrl,
      _proposedKwCtrl,
      _panelBrandCtrl,
      _panelModelCtrl,
      _panelWattageCtrl,
      _panelQtyCtrl,
      _inverterBrandCtrl,
      _inverterModelCtrl,
      _inverterAcKwCtrl,
      _inverterQtyCtrl,
      _gi40x40Ctrl,
      _gi80x40Ctrl,
      _rafterLenCtrl,
      _purlinLenCtrl,
      _purlinQtyCtrl,
      _structureHeightCtrl,
      _panelGapCtrl,
      _totalPipeQtyCtrl,
      _pipeWeightCtrl,
      _structureCostCtrl,
      _materialCostCtrl,
      _labourCostCtrl,
      _transportCostCtrl,
      _installationCostCtrl,
      _otherCostCtrl,
      _totalSiteCostCtrl,
      _agreedAmountCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCustomer() async {
    final c = await CustomerPickerSheet.show(context, widget.appState);
    if (c == null) return;
    setState(() {
      _selectedCustomer = c;
      if (_siteAddressCtrl.text.trim().isEmpty) {
        _siteAddressCtrl.text = c.fullAddress;
      }
      if (_siteNameCtrl.text.trim().isEmpty) {
        _siteNameCtrl.text = '${c.name} Solar Site';
      }
    });
  }

  Future<void> _captureGps() async {
    setState(() => _capturingGps = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location services are disabled on this device.'),
          ),
        );
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied.')),
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      setState(() {
        _gpsLatCtrl.text = pos.latitude.toStringAsFixed(6);
        _gpsLngCtrl.text = pos.longitude.toStringAsFixed(6);
        if (_gpsAddressCtrl.text.trim().isEmpty) {
          _gpsAddressCtrl.text =
              'GPS (${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)})';
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not read GPS: $e')),
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _addSitePhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _photoUrls.add(picked.path);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to pick site photo: $e')),
      );
    }
  }

  Future<void> _pickComponentFor({required bool isPanel}) async {
    final comp = await ComponentPickerSheet.show(
      context,
      initialCategoryName: isPanel ? 'Solar Panels' : 'Inverters',
    );
    if (comp == null || !mounted) return;
    setState(() {
      if (isPanel) {
        _panelBrandCtrl.text = comp.brandName;
        _panelModelCtrl.text =
            comp.modelName.isNotEmpty ? comp.modelName : comp.componentName;
        final watts = _extractNumber(comp.wattageCapacity);
        if (watts > 0) _panelWattageCtrl.text = _fmt(watts);
      } else {
        _inverterBrandCtrl.text = comp.brandName;
        _inverterModelCtrl.text =
            comp.modelName.isNotEmpty ? comp.modelName : comp.componentName;
        if (comp.wattageCapacity.trim().isNotEmpty) {
          _inverterAcKwCtrl.text = comp.wattageCapacity;
        }
      }
    });
  }

  double _extractNumber(String raw) {
    final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(raw);
    return match == null ? 0 : (double.tryParse(match.group(1)!) ?? 0);
  }

  void _autoCalculateStructure() {
    final res = CustomerSite.estimateStructureFromSite(
      roofType: _roofType,
      roofLengthFt: _num(_roofLengthCtrl),
      roofWidthFt: _num(_roofWidthCtrl),
      panelQty: int.tryParse(_panelQtyCtrl.text.trim()) ?? 6,
      structureHeightFt: _num(_structureHeightCtrl),
      panelGapIn: _num(_panelGapCtrl),
    );
    setState(() {
      _rafterLenCtrl.text = _fmt(res.rafterLength);
      _purlinLenCtrl.text = _fmt(res.purlinLength);
      _purlinQtyCtrl.text = '${res.purlinQty}';
      _gi40x40Ctrl.text = _fmt(res.giPipe40x40);
      _gi80x40Ctrl.text = _fmt(res.giPipe80x40);
      _totalPipeQtyCtrl.text = _fmt(res.totalPipeQty);
      _pipeWeightCtrl.text = _fmt(res.estimatedPipeWeight);
      _structureCostCtrl.text = _fmt(res.structureCost);
    });
    _recalculateCosts(syncMaterialFromBom: true);
  }

  void _recalculateCosts({bool syncMaterialFromBom = false}) {
    if (syncMaterialFromBom) {
      final estMat = _num(_structureCostCtrl) + _electricalTotal;
      if (estMat > 0) {
        _materialCostCtrl.text = estMat.toStringAsFixed(0);
      }
    }
    if (!_manualTotalCostOverride) {
      final sum = _num(_materialCostCtrl) +
          _num(_labourCostCtrl) +
          _num(_transportCostCtrl) +
          _num(_installationCostCtrl) +
          _num(_otherCostCtrl);
      _totalSiteCostCtrl.text = sum > 0 ? sum.toStringAsFixed(0) : '';
    }
    setState(() {});
  }

  Future<void> _editElectricalItem([int? index]) async {
    final existing = index != null ? _electricalMaterials[index] : null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final specCtrl = TextEditingController(text: existing?.specification ?? '');
    final qtyCtrl = TextEditingController(
      text: existing != null ? _fmt(existing.quantity) : '1',
    );
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'Nos');
    final rateCtrl = TextEditingController(
      text: existing != null ? _fmt(existing.rate) : '',
    );

    final result = await showDialog<ElectricalMaterialItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Electrical Material' : existing.name),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Item Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: specCtrl,
                decoration: const InputDecoration(labelText: 'Specification'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Quantity'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(labelText: 'Unit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Rate (Rs)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final n = nameCtrl.text.trim();
              if (n.isEmpty) return;
              Navigator.pop(
                ctx,
                ElectricalMaterialItem(
                  name: n,
                  specification: specCtrl.text.trim(),
                  quantity: double.tryParse(qtyCtrl.text.trim()) ?? 0,
                  unit: unitCtrl.text.trim().isEmpty
                      ? 'Nos'
                      : unitCtrl.text.trim(),
                  rate: double.tryParse(rateCtrl.text.trim()) ?? 0,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    specCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    rateCtrl.dispose();

    if (result == null) return;
    setState(() {
      if (index != null) {
        _electricalMaterials[index] = result;
      } else {
        _electricalMaterials.add(result);
      }
    });
    _recalculateCosts(syncMaterialFromBom: true);
  }

  Future<void> _saveSite() async {
    if (_selectedCustomer?.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Customer first.')),
      );
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final totalDc = _calculatedDcKw;
      final totalCost = _num(_totalSiteCostCtrl) > 0
          ? _num(_totalSiteCostCtrl)
          : (_num(_materialCostCtrl) +
              _num(_labourCostCtrl) +
              _num(_transportCostCtrl) +
              _num(_installationCostCtrl) +
              _num(_otherCostCtrl));

      final site = CustomerSite(
        id: widget.existingSite?.id,
        customerId: _selectedCustomer!.id!,
        customerName: _selectedCustomer!.name,
        siteName: _siteNameCtrl.text.trim(),
        siteAddress: _siteAddressCtrl.text.trim(),
        gpsLat: double.tryParse(_gpsLatCtrl.text.trim()),
        gpsLng: double.tryParse(_gpsLngCtrl.text.trim()),
        gpsAddress: _gpsAddressCtrl.text.trim(),
        roofType: _roofType,
        roofLength: _num(_roofLengthCtrl),
        roofWidth: _num(_roofWidthCtrl),
        photoUrls: _photoUrls,
        proposedCapacityKw: _num(_proposedKwCtrl) > 0
            ? _num(_proposedKwCtrl)
            : totalDc,
        panelBrand: _panelBrandCtrl.text.trim(),
        panelModel: _panelModelCtrl.text.trim(),
        panelWattage: _num(_panelWattageCtrl),
        panelQuantity: int.tryParse(_panelQtyCtrl.text.trim()) ?? 0,
        totalDcKw: totalDc,
        inverterBrand: _inverterBrandCtrl.text.trim(),
        inverterModel: _inverterModelCtrl.text.trim(),
        inverterAcKw: _inverterAcKwCtrl.text.trim(),
        inverterQuantity: int.tryParse(_inverterQtyCtrl.text.trim()) ?? 1,
        giPipe40x40: _num(_gi40x40Ctrl),
        giPipe80x40: _num(_gi80x40Ctrl),
        rafterLength: _num(_rafterLenCtrl),
        purlinLength: _num(_purlinLenCtrl),
        purlinQty: int.tryParse(_purlinQtyCtrl.text.trim()) ?? 0,
        structureHeight: _num(_structureHeightCtrl),
        panelGap: _num(_panelGapCtrl),
        totalPipeQty: _num(_totalPipeQtyCtrl),
        estimatedPipeWeight: _num(_pipeWeightCtrl),
        structureCost: _num(_structureCostCtrl),
        electricalMaterials: _electricalMaterials,
        materialCost: _num(_materialCostCtrl),
        labourCost: _num(_labourCostCtrl),
        transportCost: _num(_transportCostCtrl),
        installationCost: _num(_installationCostCtrl),
        otherCost: _num(_otherCostCtrl),
        totalSiteCost: totalCost,
        agreedAmount: _num(_agreedAmountCtrl),
        siteStatus: _siteStatus,
        notes: _notesCtrl.text.trim(),
        createdAt: widget.existingSite?.createdAt ?? '',
      );

      final savedId = await DatabaseHelper.instance.saveCustomerSite(site);
      await widget.appState.refresh();
      if (!mounted) return;
      Navigator.of(context).pop(site.copyWith(id: savedId));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dcKw = _calculatedDcKw;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Site Survey' : 'New Site Calculation'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionHeader(title: '1. Site Information'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.person_search_rounded,
                        color: AppColors.primaryDarkBlue,
                      ),
                      title: Text(
                        _selectedCustomer?.name ?? 'Select Customer *',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _selectedCustomer == null
                              ? AppColors.dangerRed
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        _selectedCustomer != null
                            ? '${_selectedCustomer!.mobile} • ${_selectedCustomer!.effectiveVillage}'
                            : 'Tap to choose customer',
                      ),
                      trailing: OutlinedButton(
                        onPressed: _pickCustomer,
                        child: Text(
                          _selectedCustomer == null ? 'Select' : 'Change',
                        ),
                      ),
                    ),
                    const Divider(),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _siteNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Site Name *',
                        hintText: 'e.g. Home Terrace / Dairy Shed',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter site name'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _siteAddressCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Site Address'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _roofType,
                            decoration:
                                const InputDecoration(labelText: 'Roof Type'),
                            items: CustomerSite.roofTypes
                                .map(
                                  (r) => DropdownMenuItem(
                                    value: r,
                                    child: Text(r),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _roofType = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _siteStatus,
                            decoration:
                                const InputDecoration(labelText: 'Site Status'),
                            items: CustomerSite.siteStatuses
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _siteStatus = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _roofLengthCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Roof Length (ft)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _roofWidthCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Roof Width (ft)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _proposedKwCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Proposed Solar Capacity (kW)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _gpsLatCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration:
                                const InputDecoration(labelText: 'GPS Latitude'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _gpsLngCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration:
                                const InputDecoration(labelText: 'GPS Longitude'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _capturingGps ? null : _captureGps,
                          icon: _capturingGps
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.my_location_rounded, size: 18),
                          label: const Text('GPS'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _gpsAddressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'GPS Location Note / Landmark',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text(
                          'Site Photos',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: kIsWeb
                              ? null
                              : () => _addSitePhoto(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('Camera'),
                        ),
                        TextButton.icon(
                          onPressed: () => _addSitePhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Gallery'),
                        ),
                      ],
                    ),
                    if (_photoUrls.isNotEmpty)
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _photoUrls.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final path = _photoUrls[i];
                            final exists = !kIsWeb && File(path).existsSync();
                            return Stack(
                              children: [
                                Container(
                                  width: 82,
                                  height: 82,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.cardBorder,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: exists
                                      ? Image.file(
                                          File(path),
                                          fit: BoxFit.cover,
                                        )
                                      : const Center(
                                          child: Icon(Icons.image_outlined),
                                        ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () =>
                                        setState(() => _photoUrls.removeAt(i)),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(2),
                                      child: const Icon(
                                        Icons.close,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            const SectionHeader(title: '2. Solar Panel & Inverter Calculation'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Solar Panels (DC)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDarkBlue,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _pickComponentFor(isPanel: true),
                          icon: const Icon(Icons.solar_power_outlined, size: 18),
                          label: const Text('Pick Panel'),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _panelBrandCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Panel Brand'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _panelModelCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Panel Model'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _panelWattageCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Wattage (Wp)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _panelQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Panel Qty',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bolt_rounded,
                            color: AppColors.secondaryGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Total DC Capacity: ${dcKw.toStringAsFixed(2)} kW',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDarkBlue,
                              ),
                            ),
                          ),
                          Text(
                            'AC: ${_inverterAcKwCtrl.text.trim().isEmpty ? "-" : _inverterAcKwCtrl.text.trim()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Text(
                          'Solar Inverter (AC)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDarkBlue,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _pickComponentFor(isPanel: false),
                          icon: const Icon(
                            Icons.electrical_services_outlined,
                            size: 18,
                          ),
                          label: const Text('Pick Inverter'),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _inverterBrandCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Inverter Brand',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _inverterModelCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Inverter Model',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _inverterAcKwCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Inverter AC Capacity (e.g. 3 kW)',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _inverterQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Inverter Qty',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            SectionHeader(
              title: '3. Structure Calculation (Manual Editable)',
              trailing: TextButton.icon(
                onPressed: _autoCalculateStructure,
                icon: const Icon(Icons.calculate_outlined, size: 18),
                label: const Text('Auto Calc'),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _gi40x40Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'GI Pipe 40x40 (Pipes)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _gi80x40Ctrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'GI Pipe 80x40 (Pipes)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _rafterLenCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Rafter Length (ft)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _purlinLenCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Purlin Length (ft)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _purlinQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Purlin Qty',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _structureHeightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Structure Height (ft)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _panelGapCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Panel Gap (in)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _totalPipeQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Total Pipe Qty',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _pipeWeightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Est. Pipe Weight (kg)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _structureCostCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Structure Cost (Rs)',
                      ),
                      onChanged: (_) =>
                          _recalculateCosts(syncMaterialFromBom: true),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            SectionHeader(
              title: '4. Electrical Materials',
              trailing: TextButton.icon(
                onPressed: () => _editElectricalItem(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Item'),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < _electricalMaterials.length; i++)
                    ListTile(
                      dense: true,
                      onTap: () => _editElectricalItem(i),
                      title: Text(
                        _electricalMaterials[i].name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${AppFormatters.quantity(_electricalMaterials[i].quantity)} ${_electricalMaterials[i].unit} x ${AppFormatters.currencyCompact(_electricalMaterials[i].rate)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppFormatters.currencyCompact(
                              _electricalMaterials[i].amount,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () {
                              setState(() => _electricalMaterials.removeAt(i));
                              _recalculateCosts(syncMaterialFromBom: true);
                            },
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        const Text(
                          'Electrical BOM Subtotal:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          AppFormatters.currencyCompact(_electricalTotal),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDarkBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            const SectionHeader(title: '5. Site Cost & Agreed Price'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _materialCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Material Cost (Rs)',
                            ),
                            onChanged: (_) => _recalculateCosts(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _labourCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Labour Cost (Rs)',
                            ),
                            onChanged: (_) => _recalculateCosts(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _transportCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Transportation (Rs)',
                            ),
                            onChanged: (_) => _recalculateCosts(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _installationCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Installation (Rs)',
                            ),
                            onChanged: (_) => _recalculateCosts(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _otherCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Other Expenses (Rs)',
                            ),
                            onChanged: (_) => _recalculateCosts(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _totalSiteCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Total Site Cost (Rs)',
                            ),
                            onChanged: (_) => _manualTotalCostOverride = true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _agreedAmountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Final Agreed Customer Amount (Rs)',
                        prefixIcon: Icon(Icons.currency_rupee_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Site Notes / Remarks',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _saveSite,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                _isEditing ? 'Update Site Survey' : 'Save Site Calculation',
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
