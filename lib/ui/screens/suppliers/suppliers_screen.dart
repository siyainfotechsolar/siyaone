import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/models/finance_models.dart';
import '../../../data/services/pdf_service.dart';
import '../pdf/pdf_preview_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  List<Supplier> _suppliers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await DatabaseHelper.instance.getSuppliersWithBalances(
      query: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _suppliers = rows;
      _loading = false;
    });
  }

  Future<void> _openSupplierDialog([Supplier? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final mobileCtrl = TextEditingController(text: existing?.mobile ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final gstCtrl = TextEditingController(text: existing?.gstin ?? '');
    final openingCtrl = TextEditingController(
      text: existing != null && existing.openingBalance != 0
          ? existing.openingBalance.toStringAsFixed(0)
          : '',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Supplier' : 'Edit Supplier'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Supplier Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mobileCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: gstCtrl,
                decoration: const InputDecoration(labelText: 'GSTIN (Optional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: openingCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Opening Balance (Rs)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await DatabaseHelper.instance.saveSupplier(
        Supplier(
          id: existing?.id,
          name: nameCtrl.text.trim(),
          mobile: mobileCtrl.text.trim(),
          address: addressCtrl.text.trim(),
          gstin: gstCtrl.text.trim().toUpperCase(),
          openingBalance: double.tryParse(openingCtrl.text.trim()) ?? 0,
          createdAt: existing?.createdAt ?? '',
        ),
      );
      await widget.appState.refresh();
      await _load();
    }

    nameCtrl.dispose();
    mobileCtrl.dispose();
    addressCtrl.dispose();
    gstCtrl.dispose();
    openingCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalOutstanding = _suppliers.fold<double>(
      0,
      (s, sup) => s + sup.outstandingBalance,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers & Ledger')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSupplierDialog(),
        icon: const Icon(Icons.store_mall_directory_outlined),
        label: const Text('Add Supplier'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Search supplier name, mobile or address...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => _load(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text(
                      'Total Supplier Outstanding:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      AppFormatters.currencyCompact(totalOutstanding),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: totalOutstanding > 0
                            ? AppColors.dangerRed
                            : AppColors.secondaryGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _suppliers.isEmpty
                    ? const Center(
                        child: Text(
                          'No suppliers added yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _suppliers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final sup = _suppliers[i];
                          return Card(
                            child: ListTile(
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => SupplierLedgerScreen(
                                      appState: widget.appState,
                                      supplier: sup,
                                    ),
                                  ),
                                );
                                await _load();
                              },
                              title: Text(
                                sup.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                'Purchases: ${AppFormatters.currencyCompact(sup.totalPurchases)} • Paid: ${AppFormatters.currencyCompact(sup.totalPaid)}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'Balance',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        AppFormatters.currencyCompact(
                                          sup.outstandingBalance,
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: sup.outstandingBalance > 0
                                              ? AppColors.dangerRed
                                              : AppColors.secondaryGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 19),
                                    onPressed: () => _openSupplierDialog(sup),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class SupplierLedgerScreen extends StatefulWidget {
  const SupplierLedgerScreen({
    super.key,
    required this.appState,
    required this.supplier,
  });

  final AppState appState;
  final Supplier supplier;

  @override
  State<SupplierLedgerScreen> createState() => _SupplierLedgerScreenState();
}

class _SupplierLedgerScreenState extends State<SupplierLedgerScreen> {
  late Supplier _supplier;
  List<SupplierTransaction> _txns = [];
  List<CustomerSite> _sites = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _supplier = widget.supplier;
    _load();
  }

  Future<void> _load() async {
    if (_supplier.id == null) return;
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final sups = await db.getSuppliersWithBalances();
    final matched = sups.where((s) => s.id == _supplier.id).firstOrNull;
    final txns = await db.getSupplierTransactions(supplierId: _supplier.id);
    final sites = await db.getCustomerSites();
    if (!mounted) return;
    setState(() {
      if (matched != null) _supplier = matched;
      _txns = txns;
      _sites = sites;
      _loading = false;
    });
  }

  Future<void> _addTransaction({required bool isPurchase}) async {
    int? siteId;
    var mode = 'Bank';
    var date = DateTime.now();
    final amountCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: Text(isPurchase ? 'Record Purchase' : 'Record Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount (Rs) *'),
                ),
                const SizedBox(height: 10),
                if (_sites.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: siteId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Site (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('General / Unassigned'),
                      ),
                      ..._sites.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(s.siteName),
                        ),
                      ),
                    ],
                    onChanged: (v) => setLocalState(() => siteId = v),
                  ),
                if (!isPurchase) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: mode,
                    decoration: const InputDecoration(labelText: 'Payment Mode'),
                    items: SitePayment.modes
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocalState(() => mode = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: refCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Transaction Reference',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text(AppFormatters.dateDisplay(date)),
                  trailing: const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setLocalState(() => date = picked);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if ((double.tryParse(amountCtrl.text.trim()) ?? 0) <= 0) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && _supplier.id != null) {
      await DatabaseHelper.instance.saveSupplierTransaction(
        SupplierTransaction(
          supplierId: _supplier.id!,
          siteId: siteId,
          txnType: isPurchase
              ? SupplierTransaction.typePurchase
              : SupplierTransaction.typePayment,
          amount: double.tryParse(amountCtrl.text.trim()) ?? 0,
          txnDate: AppFormatters.dateIso(date),
          paymentMode: isPurchase ? '' : mode,
          transactionRef: refCtrl.text.trim(),
          description: descCtrl.text.trim(),
        ),
      );
      await widget.appState.refresh();
      await _load();
    }

    amountCtrl.dispose();
    refCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _exportPdf() async {
    final bytes = await PdfService.instance.generateSupplierLedgerPdf(
      supplier: _supplier,
      transactions: _txns,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Supplier Ledger - ${_supplier.name}',
          fileName: 'Supplier_Ledger_${_supplier.name}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage:
              'Supplier Ledger for ${_supplier.name}: Outstanding ${AppFormatters.currency(_supplier.outstandingBalance)}',
          whatsAppButtonLabel: 'Share Ledger on WhatsApp',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_supplier.name),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            onPressed: _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Opening: ${AppFormatters.currencyCompact(_supplier.openingBalance)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Purchases: ${AppFormatters.currencyCompact(_supplier.totalPurchases)}',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Paid: ${AppFormatters.currencyCompact(_supplier.totalPaid)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.secondaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Outstanding: ${AppFormatters.currencyCompact(_supplier.outstandingBalance)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _supplier.outstandingBalance > 0
                              ? AppColors.dangerRed
                              : AppColors.secondaryGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _addTransaction(isPurchase: true),
                        icon: const Icon(Icons.add_shopping_cart, size: 17),
                        label: const Text('Add Purchase'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _addTransaction(isPurchase: false),
                        icon: const Icon(Icons.payments_outlined, size: 17),
                        label: const Text('Pay Supplier'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _txns.isEmpty
                    ? const Center(
                        child: Text(
                          'No supplier transactions recorded.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _txns.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final t = _txns[i];
                          return Card(
                            child: ListTile(
                              title: Text(
                                t.isPurchase ? 'Material Purchase' : 'Payment Made',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                '${AppFormatters.dateDisplayFromIso(t.txnDate)}${t.siteName.isNotEmpty ? " • ${t.siteName}" : ""}${t.description.isNotEmpty ? " • ${t.description}" : ""}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${t.isPurchase ? "+" : "-"}${AppFormatters.currencyCompact(t.amount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: t.isPurchase
                                          ? AppColors.dangerRed
                                          : AppColors.secondaryGreen,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 19),
                                    onPressed: () async {
                                      if (t.id == null) return;
                                      await DatabaseHelper.instance
                                          .deleteSupplierTransaction(t.id!);
                                      await widget.appState.refresh();
                                      await _load();
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
