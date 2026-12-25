import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/models/finance_models.dart';

class SiteExpensesScreen extends StatefulWidget {
  const SiteExpensesScreen({
    super.key,
    required this.appState,
    this.initialSiteId,
  });

  final AppState appState;
  final int? initialSiteId;

  @override
  State<SiteExpensesScreen> createState() => _SiteExpensesScreenState();
}

class _SiteExpensesScreenState extends State<SiteExpensesScreen> {
  List<CustomerSite> _sites = [];
  List<Supplier> _suppliers = [];
  List<SiteExpense> _expenses = [];
  int? _selectedSiteId;
  String _statusFilter = 'All';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedSiteId = widget.initialSiteId;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final sites = await db.getCustomerSites();
    final suppliers = await db.getSuppliersWithBalances();
    final expenses = await db.getSiteExpenses(
      siteId: _selectedSiteId,
      paymentStatus: _statusFilter,
    );
    if (!mounted) return;
    setState(() {
      _sites = sites;
      _suppliers = suppliers;
      _expenses = expenses;
      _loading = false;
    });
  }

  Future<void> _openExpenseDialog([SiteExpense? existing]) async {
    int? siteId = existing?.siteId ?? _selectedSiteId ?? (_sites.isNotEmpty ? _sites.first.id : null);
    int? supplierId = existing?.supplierId;
    var category = existing?.category ?? SiteExpense.categories.first;
    var paymentStatus = existing?.paymentStatus ?? 'Paid';
    var mode = existing?.paymentMode ?? 'Cash';
    var date = existing != null
        ? (DateTime.tryParse(existing.expenseDate) ?? DateTime.now())
        : DateTime.now();
    var billUrl = existing?.billUrl ?? '';

    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(0) : '',
    );
    final gstCtrl = TextEditingController(
      text: existing != null && existing.gstAmount > 0
          ? existing.gstAmount.toStringAsFixed(0)
          : '',
    );
    final personCtrl =
        TextEditingController(text: existing?.supplierOrPerson ?? '');
    final remarksCtrl = TextEditingController(text: existing?.remarks ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: Text(existing == null ? 'Add Site Expense' : 'Edit Expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_sites.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: siteId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Solar Site'),
                    items: _sites
                        .map(
                          (s) => DropdownMenuItem<int?>(
                            value: s.id,
                            child: Text(
                              '${s.siteName} (${s.customerName})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setLocalState(() => siteId = v),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Expense Category'),
                  items: SiteExpense.categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocalState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Amount Ex-GST *',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: gstCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'GST (Rs)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: paymentStatus,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: SiteExpense.paymentStatuses
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setLocalState(() => paymentStatus = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: mode,
                        decoration: const InputDecoration(labelText: 'Mode'),
                        items: SiteExpense.modes
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setLocalState(() => mode = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (_suppliers.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: supplierId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Linked Supplier (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('None / Direct Expense'),
                      ),
                      ..._suppliers.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      setLocalState(() {
                        supplierId = v;
                        final matched =
                            _suppliers.where((s) => s.id == v).firstOrNull;
                        if (matched != null && personCtrl.text.trim().isEmpty) {
                          personCtrl.text = matched.name;
                        }
                      });
                    },
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: personCtrl,
                  decoration: const InputDecoration(labelText: 'Supplier / Person'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarksCtrl,
                  decoration: const InputDecoration(labelText: 'Remarks'),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Expense Date'),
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
                if (!kIsWeb)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          billUrl.isEmpty ? 'No bill attached' : 'Bill attached',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final img = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 1600,
                            imageQuality: 80,
                          );
                          if (img != null) {
                            setLocalState(() => billUrl = img.path);
                          }
                        },
                        icon: const Icon(Icons.attach_file, size: 16),
                        label: const Text('Attach Bill'),
                      ),
                    ],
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
                final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (amt <= 0) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
      final gstAmt = double.tryParse(gstCtrl.text.trim()) ?? 0;
      final isoDate = AppFormatters.dateIso(date);

      final isDup = await DatabaseHelper.instance.hasDuplicateSiteExpense(
        excludeId: existing?.id,
        siteId: siteId,
        expenseDate: isoDate,
        category: category,
        amount: amt,
      );
      if (isDup && mounted) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Possible Duplicate Expense'),
            content: Text(
              'An expense for $category of ${AppFormatters.currency(amt)} on ${AppFormatters.dateDisplay(date)} already exists for this site. Save anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save Anyway'),
              ),
            ],
          ),
        );
        if (proceed != true) {
          descCtrl.dispose();
          amountCtrl.dispose();
          gstCtrl.dispose();
          personCtrl.dispose();
          remarksCtrl.dispose();
          return;
        }
      }

      await DatabaseHelper.instance.saveSiteExpense(
        SiteExpense(
          id: existing?.id,
          siteId: siteId,
          supplierId: supplierId,
          expenseDate: isoDate,
          category: category,
          description: descCtrl.text.trim(),
          amount: amt,
          gstAmount: gstAmt,
          paymentStatus: paymentStatus,
          paymentMode: mode,
          supplierOrPerson: personCtrl.text.trim(),
          billUrl: billUrl,
          remarks: remarksCtrl.text.trim(),
          createdAt: existing?.createdAt ?? '',
        ),
      );
      await widget.appState.refresh();
      await _load();
    }

    descCtrl.dispose();
    amountCtrl.dispose();
    gstCtrl.dispose();
    personCtrl.dispose();
    remarksCtrl.dispose();
  }

  Future<void> _deleteExpense(SiteExpense e) async {
    if (e.id == null) return;
    await DatabaseHelper.instance.deleteSiteExpense(e.id!);
    await widget.appState.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final totalExp = _expenses.fold<double>(0, (s, e) => s + e.amount);
    final paidExp =
        _expenses.where((e) => e.isPaid).fold<double>(0, (s, e) => s + e.amount);
    final pendingExp = _expenses
        .where((e) => !e.isPaid)
        .fold<double>(0, (s, e) => s + e.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Site-wise Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openExpenseDialog(),
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text('Add Expense'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    if (_sites.isNotEmpty)
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<int?>(
                          initialValue: _selectedSiteId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Site'),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('All Sites'),
                            ),
                            ..._sites.map(
                              (s) => DropdownMenuItem<int?>(
                                value: s.id,
                                child: Text(
                                  s.siteName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            setState(() => _selectedSiteId = v);
                            _load();
                          },
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: _statusFilter,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: ['All', 'Paid', 'Pending']
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _statusFilter = v);
                            _load();
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ExpStat(
                        label: 'Total',
                        value: AppFormatters.currencyCompact(totalExp),
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ExpStat(
                        label: 'Paid',
                        value: AppFormatters.currencyCompact(paidExp),
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ExpStat(
                        label: 'Pending',
                        value: AppFormatters.currencyCompact(pendingExp),
                        color: AppColors.dangerRed,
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
                : _expenses.isEmpty
                    ? const Center(
                        child: Text(
                          'No site expenses recorded yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _expenses.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final e = _expenses[i];
                          return Card(
                            child: ListTile(
                              onTap: () => _openExpenseDialog(e),
                              title: Text(
                                '${e.category}${e.description.isNotEmpty ? " • ${e.description}" : ""}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: Text(
                                '${e.siteName.isNotEmpty ? "${e.siteName} • " : ""}${AppFormatters.dateDisplayFromIso(e.expenseDate)} • ${e.paymentStatus}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        AppFormatters.currencyCompact(e.amount),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: e.isPaid
                                              ? AppColors.primaryDarkBlue
                                              : AppColors.dangerRed,
                                        ),
                                      ),
                                      if (e.gstAmount > 0)
                                        Text(
                                          '+GST ${AppFormatters.currencyCompact(e.gstAmount)}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                      color: AppColors.dangerRed,
                                    ),
                                    onPressed: () => _deleteExpense(e),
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

class _ExpStat extends StatelessWidget {
  const _ExpStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
