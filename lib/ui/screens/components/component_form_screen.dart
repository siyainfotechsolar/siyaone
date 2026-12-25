import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/component_master.dart';
import '../../widgets/searchable_master_dropdown.dart';
import '../../widgets/section_header.dart';

class ComponentFormScreen extends StatefulWidget {
  const ComponentFormScreen({
    super.key,
    this.existingComponent,
    this.initialCategoryId,
  });

  final SolarComponent? existingComponent;
  final int? initialCategoryId;

  @override
  State<ComponentFormScreen> createState() => _ComponentFormScreenState();
}

class _ComponentFormScreenState extends State<ComponentFormScreen> {
  final _formKey = GlobalKey<FormState>();

  int? _categoryId;
  String _categoryName = '';
  int? _brandId;
  String _brandName = '';
  int? _modelId;
  String _modelName = '';
  int? _specificationId;
  String _specificationName = '';
  int? _unitId;
  String _unitName = 'Nos';

  late final TextEditingController _nameCtrl;
  late final TextEditingController _wattageCapCtrl;
  late final TextEditingController _purchaseRateCtrl;
  late final TextEditingController _sellingRateCtrl;
  late final TextEditingController _gstRateCtrl;
  late final TextEditingController _descCtrl;

  List<ComponentPriceHistory> _priceHistory = [];
  bool _initializing = true;
  bool _saving = false;

  bool get _isEditing => widget.existingComponent != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existingComponent;
    _nameCtrl = TextEditingController(text: c?.componentName ?? '');
    _wattageCapCtrl = TextEditingController(text: c?.wattageCapacity ?? '');
    _purchaseRateCtrl = TextEditingController(
      text: (c?.purchaseRate ?? 0) > 0 ? c!.purchaseRate.toString() : '',
    );
    _sellingRateCtrl = TextEditingController(
      text: (c?.sellingRate ?? 0) > 0 ? c!.sellingRate.toString() : '',
    );
    _gstRateCtrl = TextEditingController(
      text: (c?.gstRate ?? 5).toString(),
    );
    _descCtrl = TextEditingController(text: c?.description ?? '');
    _init();
  }

  Future<void> _init() async {
    final db = DatabaseHelper.instance;
    final c = widget.existingComponent;
    if (c != null) {
      _categoryId = c.categoryId;
      _categoryName = c.categoryName;
      _brandId = c.brandId;
      _brandName = c.brandName;
      _modelId = c.modelId;
      _modelName = c.modelName;
      _specificationId = c.specificationId;
      _specificationName = c.specificationName;
      _unitId = c.unitId;
      _unitName = c.unitName;
      if (c.id != null) {
        _priceHistory = await db.getComponentPriceHistory(c.id!);
      }
    } else {
      final cats = await db.getCategories();
      if (cats.isNotEmpty) {
        final match = widget.initialCategoryId != null
            ? cats.firstWhere(
                (e) => e.id == widget.initialCategoryId,
                orElse: () => cats.first,
              )
            : cats.first;
        _categoryId = match.id;
        _categoryName = match.name;
      }
      final units = await db.getUnits();
      if (units.isNotEmpty) {
        final nos = units.firstWhere(
          (u) => u.name.toLowerCase() == 'nos',
          orElse: () => units.first,
        );
        _unitId = nos.id;
        _unitName = nos.name;
      }
    }
    if (mounted) setState(() => _initializing = false);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _wattageCapCtrl.dispose();
    _purchaseRateCtrl.dispose();
    _sellingRateCtrl.dispose();
    _gstRateCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a category.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final component = SolarComponent(
        id: widget.existingComponent?.id,
        categoryId: _categoryId!,
        categoryName: _categoryName,
        componentName: _nameCtrl.text.trim(),
        brandId: _brandId,
        brandName: _brandName,
        modelId: _modelId,
        modelName: _modelName,
        specificationId: _specificationId,
        specificationName: _specificationName,
        unitId: _unitId,
        unitName: _unitName,
        wattageCapacity: _wattageCapCtrl.text.trim(),
        purchaseRate: double.tryParse(_purchaseRateCtrl.text.trim()) ?? 0,
        sellingRate: double.tryParse(_sellingRateCtrl.text.trim()) ?? 0,
        gstRate: double.tryParse(_gstRateCtrl.text.trim()) ?? 0,
        description: _descCtrl.text.trim(),
        isActive: widget.existingComponent?.isActive ?? true,
        createdAt: widget.existingComponent?.createdAt ?? '',
      );

      final savedId = await DatabaseHelper.instance.saveComponent(component);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing ? 'Component updated.' : 'Component saved to Master.',
          ),
          backgroundColor: AppColors.secondaryGreen,
        ),
      );
      Navigator.of(context).pop(component.copyWith(id: savedId));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseHelper.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Component' : 'Add Component'),
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SectionHeader(title: 'Component Classification'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          SearchableMasterDropdown(
                            label: 'Category *',
                            valueText: _categoryName,
                            allowClear: false,
                            prefixIcon: Icons.category_outlined,
                            loadOptions: () => db.getCategories(),
                            onAddNew: (name) => db.upsertCategory(name),
                            onEditOption: (opt, name) =>
                                db.upsertCategory(name, editId: opt.id),
                            onSelected: (opt) => setState(() {
                              _categoryId = opt.id;
                              _categoryName = opt.name;
                            }),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Component Name *',
                              hintText: 'e.g. Mono PERC Solar Panel',
                              prefixIcon: Icon(Icons.inventory_2_outlined),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter component name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Company / Brand',
                            valueText: _brandName,
                            prefixIcon: Icons.business_outlined,
                            loadOptions: () => db.getBrands(),
                            onAddNew: (name) => db.upsertBrand(name),
                            onEditOption: (opt, name) =>
                                db.upsertBrand(name, editId: opt.id),
                            onDeactivateOption: (opt) =>
                                db.setBrandActive(opt.id, false),
                            onSelected: (opt) => setState(() {
                              _brandId = opt.id;
                              _brandName = opt.name;
                            }),
                            onClear: () => setState(() {
                              _brandId = null;
                              _brandName = '';
                            }),
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Model',
                            valueText: _modelName,
                            prefixIcon: Icons.qr_code_outlined,
                            loadOptions: () => db.getModels(brandId: _brandId),
                            onAddNew: (name) =>
                                db.upsertModel(name, brandId: _brandId),
                            onEditOption: (opt, name) => db.upsertModel(
                              name,
                              brandId: _brandId,
                              editId: opt.id,
                            ),
                            onDeactivateOption: (opt) =>
                                db.setModelActive(opt.id, false),
                            onSelected: (opt) => setState(() {
                              _modelId = opt.id;
                              _modelName = opt.name;
                            }),
                            onClear: () => setState(() {
                              _modelId = null;
                              _modelName = '';
                            }),
                          ),
                          const SizedBox(height: 12),
                          SearchableMasterDropdown(
                            label: 'Specification',
                            valueText: _specificationName,
                            prefixIcon: Icons.tune_outlined,
                            loadOptions: () => db.getSpecifications(),
                            onAddNew: (name) => db.upsertSpecification(name),
                            onEditOption: (opt, name) =>
                                db.upsertSpecification(name, editId: opt.id),
                            onDeactivateOption: (opt) =>
                                db.setSpecificationActive(opt.id, false),
                            onSelected: (opt) => setState(() {
                              _specificationId = opt.id;
                              _specificationName = opt.name;
                            }),
                            onClear: () => setState(() {
                              _specificationId = null;
                              _specificationName = '';
                            }),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _wattageCapCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Wattage / Capacity',
                                    hintText: 'e.g. 550 Wp or 5 kW',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: SearchableMasterDropdown(
                                  label: 'Unit *',
                                  valueText: _unitName,
                                  allowClear: false,
                                  loadOptions: () => db.getUnits(),
                                  onAddNew: (name) => db.upsertUnit(name),
                                  onEditOption: (opt, name) =>
                                      db.upsertUnit(name, editId: opt.id),
                                  onDeactivateOption: (opt) =>
                                      db.setUnitActive(opt.id, false),
                                  onSelected: (opt) => setState(() {
                                    _unitId = opt.id;
                                    _unitName = opt.name;
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(
                    title: 'Rates & Tax',
                    subtitle: 'Changing rates will not affect saved proposals/invoices',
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
                                  controller: _purchaseRateCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Purchase Rate (₹)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _sellingRateCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Selling Rate (₹)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _gstRateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Default GST Rate (%)',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _descCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Description / Notes',
                              alignLabelWithHint: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_priceHistory.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const SectionHeader(title: 'Rate History'),
                    Card(
                      child: Column(
                        children: _priceHistory.map((h) {
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              h.isCurrent
                                  ? Icons.check_circle
                                  : Icons.history,
                              size: 18,
                              color: h.isCurrent
                                  ? AppColors.secondaryGreen
                                  : AppColors.textSecondary,
                            ),
                            title: Text(
                              'Sell: ${AppFormatters.currency(h.sellingRate)} • Buy: ${AppFormatters.currency(h.purchaseRate)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              'GST ${AppFormatters.quantity(h.gstRate)}% • ${AppFormatters.dateDisplayFromIso(h.effectiveFrom)}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(_isEditing ? 'Update Component' : 'Save Component'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
