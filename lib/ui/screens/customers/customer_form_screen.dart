import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';

class CustomerFormScreen extends StatefulWidget {
  const CustomerFormScreen({
    super.key,
    required this.appState,
    this.existingCustomer,
  });

  final AppState appState;
  final Customer? existingCustomer;

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _mobileCtrl;
  late final TextEditingController _altMobileCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _villageCtrl;
  late final TextEditingController _talukaCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _consumerCtrl;
  late final TextEditingController _sanctionLoadCtrl;
  late final TextEditingController _monthlyUnitsCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _remarksCtrl;
  late String _customerType;

  bool _saving = false;

  bool get _isEditing => widget.existingCustomer != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existingCustomer;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _mobileCtrl = TextEditingController(text: c?.mobile ?? '');
    _altMobileCtrl = TextEditingController(text: c?.alternateMobile ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _villageCtrl = TextEditingController(text: c?.effectiveVillage ?? '');
    _talukaCtrl = TextEditingController(text: c?.taluka ?? '');
    _districtCtrl = TextEditingController(text: c?.district ?? '');
    _consumerCtrl = TextEditingController(text: c?.consumerNumber ?? '');
    _sanctionLoadCtrl = TextEditingController(text: c?.sanctionLoad ?? '');
    _monthlyUnitsCtrl = TextEditingController(
      text: (c?.monthlyUnits ?? 0) > 0
          ? c!.monthlyUnits.toStringAsFixed(0)
          : '',
    );
    _gstCtrl = TextEditingController(text: c?.gstNumber ?? '');
    _remarksCtrl = TextEditingController(text: c?.remarks ?? '');
    _customerType = Customer.customerTypes.contains(c?.customerType)
        ? c!.customerType
        : Customer.customerTypes.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _altMobileCtrl.dispose();
    _addressCtrl.dispose();
    _villageCtrl.dispose();
    _talukaCtrl.dispose();
    _districtCtrl.dispose();
    _consumerCtrl.dispose();
    _sanctionLoadCtrl.dispose();
    _monthlyUnitsCtrl.dispose();
    _gstCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    try {
      final db = DatabaseHelper.instance;
      final existing = widget.existingCustomer;
      final village = _villageCtrl.text.trim();
      final customer = Customer(
        id: existing?.id,
        name: _nameCtrl.text.trim(),
        mobile: _mobileCtrl.text.trim(),
        alternateMobile: _altMobileCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        village: village,
        villageCity: village,
        taluka: _talukaCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        consumerNumber: _consumerCtrl.text.trim(),
        sanctionLoad: _sanctionLoadCtrl.text.trim(),
        monthlyUnits: double.tryParse(_monthlyUnitsCtrl.text.trim()) ?? 0,
        customerType: _customerType,
        gstNumber: _gstCtrl.text.trim().toUpperCase(),
        remarks: _remarksCtrl.text.trim(),
        createdAt: existing?.createdAt ?? '',
      );

      late final Customer saved;
      if (_isEditing) {
        await db.updateCustomer(customer);
        saved = customer;
      } else {
        final newId = await db.insertCustomer(customer);
        saved = customer.copyWith(id: newId);
      }

      await widget.appState.refresh();
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Customer' : 'Add Customer'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Customer Name *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty
                              ? 'Enter customer name'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _mobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Mobile Number *',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (v) {
                              final digits =
                                  (v ?? '').replaceAll(RegExp(r'\D'), '');
                              if (digits.length < 10) {
                                return 'Valid 10-digit number';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _altMobileCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Alternate Mobile',
                              prefixIcon: Icon(Icons.phone_forwarded_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _customerType,
                      decoration: const InputDecoration(
                        labelText: 'Customer Type',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: Customer.customerTypes
                          .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _customerType = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        prefixIcon: Icon(Icons.home_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _villageCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Village / City',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _talukaCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Taluka',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _districtCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Electricity & Billing Details',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _consumerCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Electricity Consumer Number',
                        prefixIcon: Icon(Icons.electric_meter_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _sanctionLoadCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Sanction Load (kW / HP)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _monthlyUnitsCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Monthly Units (kWh)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _gstCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'GSTIN (Optional)',
                        prefixIcon: Icon(Icons.receipt_long_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _remarksCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Remarks',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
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
              label: Text(_isEditing ? 'Update Customer' : 'Save Customer'),
            ),
          ],
        ),
      ),
    );
  }
}
