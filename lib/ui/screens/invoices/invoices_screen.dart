import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/tax_calculator.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/invoice.dart';
import '../../../data/services/pdf_service.dart';
import '../../widgets/whatsapp_share_dialog.dart';
import '../pdf/pdf_preview_screen.dart';
import 'invoice_form_screen.dart';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({
    super.key,
    required this.appState,
    this.initialStatusFilter,
  });

  final AppState appState;
  final PaymentStatus? initialStatusFilter;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  final _searchCtrl = TextEditingController();
  PaymentStatus? _statusFilter;
  List<Invoice> _invoices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getInvoices(
      query: _searchCtrl.text,
      statusFilter: _statusFilter,
    );
    if (!mounted) return;
    setState(() {
      _invoices = list;
      _loading = false;
    });
  }

  Future<void> _openForm([Invoice? invoice, bool isClone = false]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InvoiceFormScreen(
          appState: widget.appState,
          existingInvoice: invoice,
          isCloneSeed: isClone,
        ),
      ),
    );
    await _load();
  }

  Future<void> _cloneInvoice(Invoice original) async {
    final cloned = await DatabaseHelper.instance.prepareClonedInvoice(original);
    if (!mounted) return;
    await _openForm(cloned, true);
  }

  Future<void> _previewPdf(Invoice invoice) async {
    final bytes = await PdfService.instance.generateInvoicePdf(
      invoice: invoice,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Invoice ${invoice.invoiceNumber}',
          fileName: 'Invoice_${invoice.invoiceNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.invoiceWhatsAppMessage(
            customerName: invoice.customerName,
            invoiceNumber: invoice.invoiceNumber,
          ),
          whatsAppButtonLabel: 'Share Invoice on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _shareWhatsApp(Invoice invoice) async {
    try {
      final bytes = await PdfService.instance.generateInvoicePdf(
        invoice: invoice,
        company: widget.appState.settings,
      );
      final file = await PdfService.instance.savePdfLocally(
        bytes: bytes,
        fileName: 'Invoice_${invoice.invoiceNumber}.pdf',
      );
      if (!mounted) return;
      await WhatsAppShareDialog.show(
        context: context,
        pdfFilePath: file.path,
        defaultMessage: SolarPresets.invoiceWhatsAppMessage(
          customerName: invoice.customerName,
          invoiceNumber: invoice.invoiceNumber,
        ),
        documentTitle: 'Invoice ${invoice.invoiceNumber}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not prepare PDF for WhatsApp: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  Future<void> _recordPayment(Invoice invoice) async {
    if (invoice.id == null) return;
    final amountCtrl = TextEditingController(
      text: invoice.balanceAmount > 0 ? invoice.balanceAmount.toString() : '',
    );
    final noteCtrl = TextEditingController();
    String mode = 'UPI';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Add Payment • ${invoice.invoiceNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Balance Due: ${AppFormatters.currency(invoice.balanceAmount)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.dangerRed,
                ),
              ),
              const SizedBox(height: 12),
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
              child: const Text('Record Payment'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
      if (amount > 0) {
        await DatabaseHelper.instance.addInvoicePayment(
          invoiceId: invoice.id!,
          amount: amount,
          paymentDate: AppFormatters.dateIso(DateTime.now()),
          paymentMode: mode,
          referenceNote: noteCtrl.text.trim(),
        );
        await widget.appState.refresh();
        await _load();
      }
    }
    amountCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _deleteInvoice(Invoice invoice) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text(
          'Delete invoice ${invoice.invoiceNumber} for ${invoice.customerName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || invoice.id == null) return;
    await DatabaseHelper.instance.deleteInvoice(invoice.id!);
    await widget.appState.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invoice History')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('New Invoice'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search invoice #, customer or mobile...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                      )
                    : null,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _statusFilter == null,
                  onSelected: (_) {
                    setState(() => _statusFilter = null);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                ...PaymentStatus.values.map(
                  (status) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(status.label),
                      selected: _statusFilter == status,
                      onSelected: (_) {
                        setState(() => _statusFilter = status);
                        _load();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _invoices.isEmpty
                    ? const Center(
                        child: Text(
                          'No invoices found.\nTap "New Invoice" to create one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 84),
                          itemCount: _invoices.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final inv = _invoices[index];
                            return Card(
                              child: InkWell(
                                onTap: () => _openForm(inv),
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryDarkBlue
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              inv.invoiceNumber,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    AppColors.primaryDarkBlue,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.surfaceTint,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: AppColors.cardBorder,
                                              ),
                                            ),
                                            child: Text(
                                              inv.isGstInvoice
                                                  ? 'GST ${AppFormatters.quantity(inv.gstPercentage)}%'
                                                  : 'Non-GST',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          _PaymentPill(
                                            status: inv.paymentStatus,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  inv.customerName,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                Text(
                                                  '${inv.customerMobile} • ${AppFormatters.dateDisplayFromIso(inv.invoiceDate)}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                AppFormatters.currencyCompact(
                                                  inv.grandTotal,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.primaryDarkBlue,
                                                ),
                                              ),
                                              if (inv.balanceAmount > 0.01)
                                                Text(
                                                  'Due: ${AppFormatters.currencyCompact(inv.balanceAmount)}',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.dangerRed,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const Divider(height: 18),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _previewPdf(inv),
                                            icon: const Icon(
                                              Icons.picture_as_pdf_outlined,
                                              size: 16,
                                            ),
                                            label: const Text('PDF'),
                                          ),
                                          FilledButton.icon(
                                            onPressed: () =>
                                                _shareWhatsApp(inv),
                                            icon: const Icon(
                                              Icons.chat_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('WhatsApp'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _cloneInvoice(inv),
                                            icon: const Icon(
                                              Icons.copy_all_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('Clone'),
                                          ),
                                          if (inv.balanceAmount > 0.01)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _recordPayment(inv),
                                              icon: const Icon(
                                                Icons.payments_outlined,
                                                size: 16,
                                              ),
                                              label: const Text('Add Payment'),
                                            ),
                                          IconButton(
                                            onPressed: () =>
                                                _deleteInvoice(inv),
                                            tooltip: 'Delete',
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: AppColors.dangerRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _PaymentPill extends StatelessWidget {
  const _PaymentPill({required this.status});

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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
