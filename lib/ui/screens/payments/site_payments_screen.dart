import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/models/finance_models.dart';
import '../../../data/services/pdf_service.dart';
import '../pdf/pdf_preview_screen.dart';

class SitePaymentsScreen extends StatefulWidget {
  const SitePaymentsScreen({
    super.key,
    required this.appState,
    this.initialSiteId,
  });

  final AppState appState;
  final int? initialSiteId;

  @override
  State<SitePaymentsScreen> createState() => _SitePaymentsScreenState();
}

class _SitePaymentsScreenState extends State<SitePaymentsScreen> {
  final _searchCtrl = TextEditingController();
  List<CustomerSite> _sites = [];
  List<Customer> _customers = [];
  List<SitePayment> _payments = [];
  int? _selectedSiteId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedSiteId = widget.initialSiteId;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;
    final sites = await db.getCustomerSites();
    final customers = await db.getCustomers();
    final payments = await db.getSitePayments(
      siteId: _selectedSiteId,
      query: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _sites = sites;
      _customers = customers;
      _payments = payments;
      _loading = false;
    });
  }

  Future<void> _openPaymentDialog([SitePayment? existing]) async {
    CustomerSite? selectedSite = existing?.siteId != null
        ? _sites.where((s) => s.id == existing!.siteId).firstOrNull
        : (_selectedSiteId != null
            ? _sites.where((s) => s.id == _selectedSiteId).firstOrNull
            : (_sites.isNotEmpty ? _sites.first : null));
    Customer? selectedCust = existing?.customerId != null
        ? _customers.where((c) => c.id == existing!.customerId).firstOrNull
        : (selectedSite != null
            ? _customers
                .where((c) => c.id == selectedSite?.customerId)
                .firstOrNull
            : (_customers.isNotEmpty ? _customers.first : null));

    var category = existing?.category ?? SitePayment.categories.first;
    var mode = existing?.paymentMode ?? SitePayment.modes.first;
    var date = existing != null
        ? (DateTime.tryParse(existing.paymentDate) ?? DateTime.now())
        : DateTime.now();
    var receiptUrl = existing?.receiptUrl ?? '';
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(0) : '',
    );
    final refCtrl = TextEditingController(text: existing?.transactionRef ?? '');
    final receivedByCtrl =
        TextEditingController(text: existing?.receivedBy ?? '');
    final remarksCtrl = TextEditingController(text: existing?.remarks ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: Text(existing == null ? 'Record Site Payment' : 'Edit Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_sites.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: selectedSite?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Customer Site *'),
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
                    onChanged: (sid) {
                      setLocalState(() {
                        selectedSite =
                            _sites.where((s) => s.id == sid).firstOrNull;
                        if (selectedSite != null) {
                          selectedCust = _customers
                              .where((c) => c.id == selectedSite!.customerId)
                              .firstOrNull;
                        }
                      });
                    },
                  )
                else if (_customers.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: selectedCust?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    items: _customers
                        .map(
                          (c) => DropdownMenuItem<int?>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (cid) => setLocalState(
                      () => selectedCust =
                          _customers.where((c) => c.id == cid).firstOrNull,
                    ),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Payment Category'),
                  items: SitePayment.categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocalState(() => category = v);
                  },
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
                        decoration: const InputDecoration(labelText: 'Amount (Rs) *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: mode,
                        decoration: const InputDecoration(labelText: 'Mode'),
                        items: SitePayment.modes
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setLocalState(() => mode = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Payment Date'),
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
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Transaction Ref / UPI / Cheque No.',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: receivedByCtrl,
                  decoration: const InputDecoration(labelText: 'Received By'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarksCtrl,
                  decoration: const InputDecoration(labelText: 'Remarks'),
                ),
                const SizedBox(height: 8),
                if (!kIsWeb)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          receiptUrl.isEmpty
                              ? 'No receipt attached'
                              : 'Receipt attached',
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
                            setLocalState(() => receiptUrl = img.path);
                          }
                        },
                        icon: const Icon(Icons.attach_file, size: 16),
                        label: const Text('Receipt'),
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
      await DatabaseHelper.instance.saveSitePayment(
        SitePayment(
          id: existing?.id,
          customerId: selectedSite?.customerId ?? selectedCust?.id,
          siteId: selectedSite?.id,
          invoiceId: existing?.invoiceId,
          category: category,
          amount: amt,
          paymentDate: AppFormatters.dateIso(date),
          paymentMode: mode,
          transactionRef: refCtrl.text.trim(),
          receivedBy: receivedByCtrl.text.trim(),
          remarks: remarksCtrl.text.trim(),
          receiptUrl: receiptUrl,
          isConfirmed: true,
          createdAt: existing?.createdAt ?? '',
        ),
      );
      await widget.appState.refresh();
      await _load();
    }

    amountCtrl.dispose();
    refCtrl.dispose();
    receivedByCtrl.dispose();
    remarksCtrl.dispose();
  }

  Future<void> _openReceiptPdf(SitePayment p) async {
    final site = _sites.where((s) => s.id == p.siteId).firstOrNull;
    final siteReceived = p.siteId != null
        ? _payments
            .where((x) => x.siteId == p.siteId && x.isConfirmed)
            .fold<double>(0, (s, x) => s + x.amount)
        : p.amount;
    final bytes = await PdfService.instance.generatePaymentReceiptPdf(
      payment: p,
      company: widget.appState.settings,
      totalAgreed: site?.agreedAmount ?? 0,
      totalReceived: siteReceived,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Payment Receipt',
          fileName: 'Receipt_${p.id ?? 'NEW'}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage:
              '${widget.appState.settings.companyName}\nPayment Receipt for ${p.customerName}: ${AppFormatters.currency(p.amount)} received via ${p.paymentMode}.',
          whatsAppButtonLabel: 'Share Receipt on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _deletePayment(SitePayment p) async {
    if (p.id == null) return;
    await DatabaseHelper.instance.deleteSitePayment(p.id!);
    await widget.appState.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSite = _selectedSiteId != null
        ? _sites.where((s) => s.id == _selectedSiteId).firstOrNull
        : null;
    final totalReceived = _payments
        .where((p) => p.isConfirmed)
        .fold<double>(0, (s, p) => s + p.amount);
    final totalAgreed = selectedSite != null
        ? selectedSite.agreedAmount
        : _sites.fold<double>(0, (s, st) => s + st.agreedAmount);
    final remaining = totalAgreed - totalReceived;

    return Scaffold(
      appBar: AppBar(title: const Text('Site-wise Payments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPaymentDialog(),
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('Add Payment'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                if (_sites.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    initialValue: _selectedSiteId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Filter by Site',
                      prefixIcon: Icon(Icons.solar_power_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('All Customer Sites'),
                      ),
                      ..._sites.map(
                        (s) => DropdownMenuItem<int?>(
                          value: s.id,
                          child: Text(
                            '${s.siteName} (${s.customerName})',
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MetricPill(
                        label: 'Agreed',
                        value: AppFormatters.currencyCompact(totalAgreed),
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricPill(
                        label: 'Received',
                        value: AppFormatters.currencyCompact(totalReceived),
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricPill(
                        label: 'Balance',
                        value: AppFormatters.currencyCompact(remaining),
                        color: remaining > 0
                            ? AppColors.warningAmber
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
                : _payments.isEmpty
                    ? const Center(
                        child: Text(
                          'No site payments recorded yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _payments.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final p = _payments[i];
                          return Card(
                            child: ListTile(
                              onTap: () => _openPaymentDialog(p),
                              title: Text(
                                '${p.customerName.isEmpty ? "Customer" : p.customerName} • ${p.category}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '${p.siteName.isNotEmpty ? "${p.siteName} • " : ""}${AppFormatters.dateDisplayFromIso(p.paymentDate)} • ${p.paymentMode}${p.transactionRef.isNotEmpty ? " (${p.transactionRef})" : ""}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppFormatters.currencyCompact(p.amount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondaryGreen,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Receipt PDF',
                                    icon: const Icon(
                                      Icons.picture_as_pdf_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () => _openReceiptPdf(p),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                      color: AppColors.dangerRed,
                                    ),
                                    onPressed: () => _deletePayment(p),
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

class _MetricPill extends StatelessWidget {
  const _MetricPill({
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
