import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/models/invoice.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/pdf_service.dart';
import '../invoices/invoice_form_screen.dart';
import '../pdf/pdf_preview_screen.dart';
import '../proposals/proposal_form_screen.dart';
import '../sites/site_survey_form_screen.dart';
import 'customer_form_screen.dart';

class CustomerHistoryScreen extends StatefulWidget {
  const CustomerHistoryScreen({
    super.key,
    required this.appState,
    required this.customer,
  });

  final AppState appState;
  final Customer customer;

  @override
  State<CustomerHistoryScreen> createState() => _CustomerHistoryScreenState();
}

class _CustomerHistoryScreenState extends State<CustomerHistoryScreen> {
  late Customer _customer;
  List<CustomerSite> _sites = [];
  List<Proposal> _proposals = [];
  List<Invoice> _invoices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (_customer.id == null) return;
    setState(() => _loading = true);
    final freshCust = await DatabaseHelper.instance.getCustomerById(_customer.id!);
    final sites = await DatabaseHelper.instance.getCustomerSites(
      customerId: _customer.id,
    );
    final props = await DatabaseHelper.instance.getProposals(
      customerId: _customer.id,
    );
    final invs = await DatabaseHelper.instance.getInvoices(
      customerId: _customer.id,
    );
    if (!mounted) return;
    setState(() {
      if (freshCust != null) _customer = freshCust;
      _sites = sites;
      _proposals = props;
      _invoices = invs;
      _loading = false;
    });
  }

  Future<void> _openProposalPdf(Proposal p) async {
    final bytes = await PdfService.instance.generateProposalPdf(
      proposal: p,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Proposal ${p.proposalNumber}',
          fileName: 'Proposal_${p.proposalNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.proposalWhatsAppMessage(
            customerName: p.customerName,
            proposalNumber: p.proposalNumber,
          ),
          whatsAppButtonLabel: 'Share Proposal on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _openInvoicePdf(Invoice inv) async {
    final bytes = await PdfService.instance.generateInvoicePdf(
      invoice: inv,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Invoice ${inv.invoiceNumber}',
          fileName: 'Invoice_${inv.invoiceNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.invoiceWhatsAppMessage(
            customerName: inv.customerName,
            invoiceNumber: inv.invoiceNumber,
          ),
          whatsAppButtonLabel: 'Share Invoice on WhatsApp',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalInvoiced = _invoices.fold<double>(0, (s, i) => s + i.grandTotal);
    final totalPaid = _invoices.fold<double>(0, (s, i) => s + i.receivedAmount);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_customer.name),
          actions: [
            IconButton(
              tooltip: 'Edit Customer',
              onPressed: () async {
                final updated = await Navigator.of(context).push<Customer>(
                  MaterialPageRoute(
                    builder: (_) => CustomerFormScreen(
                      appState: widget.appState,
                      existingCustomer: _customer,
                    ),
                  ),
                );
                if (updated != null) {
                  await _loadHistory();
                }
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_outlined,
                        size: 16,
                        color: AppColors.primaryDarkBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _customer.mobile,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  if (_customer.fullAddress.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _customer.fullAddress,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (_customer.consumerNumber.isNotEmpty ||
                      _customer.gstNumber.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 14,
                      children: [
                        if (_customer.consumerNumber.isNotEmpty)
                          Text(
                            'Consumer: ${_customer.consumerNumber}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (_customer.gstNumber.isNotEmpty)
                          Text(
                            'GSTIN: ${_customer.gstNumber}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SiteSurveyFormScreen(
                                  appState: widget.appState,
                                  initialCustomer: _customer,
                                ),
                              ),
                            );
                            await _loadHistory();
                          },
                          icon: const Icon(Icons.add_location_alt_outlined, size: 17),
                          label: const Text('Add Site'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProposalFormScreen(
                                  appState: widget.appState,
                                  initialCustomer: _customer,
                                ),
                              ),
                            );
                            await _loadHistory();
                          },
                          icon: const Icon(Icons.note_add_outlined, size: 17),
                          label: const Text('Proposal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InvoiceFormScreen(
                                  appState: widget.appState,
                                  initialCustomer: _customer,
                                ),
                              ),
                            );
                            await _loadHistory();
                          },
                          icon: const Icon(Icons.receipt_long_outlined, size: 17),
                          label: const Text('Invoice'),
                        ),
                      ),
                    ],
                  ),
                  if (totalInvoiced > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Invoiced: ${AppFormatters.currencyCompact(totalInvoiced)}  •  Received: ${AppFormatters.currencyCompact(totalPaid)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              color: Colors.white,
              child: TabBar(
                labelColor: AppColors.primaryDarkBlue,
                indicatorColor: AppColors.secondaryGreen,
                tabs: [
                  Tab(text: 'Sites (${_sites.length})'),
                  Tab(text: 'Proposals (${_proposals.length})'),
                  Tab(text: 'Invoices (${_invoices.length})'),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _sites.isEmpty
                            ? const Center(
                                child: Text(
                                  'No solar sites recorded for this customer.',
                                  style: TextStyle(color: AppColors.textSecondary),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _sites.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final s = _sites[i];
                                  return Card(
                                    child: ListTile(
                                      onTap: () async {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => SiteSurveyFormScreen(
                                              appState: widget.appState,
                                              existingSite: s,
                                            ),
                                          ),
                                        );
                                        await _loadHistory();
                                      },
                                      title: Text(
                                        s.siteName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${s.roofType} • DC: ${s.totalDcKw.toStringAsFixed(2)} kW • Cost: ${AppFormatters.currencyCompact(s.totalSiteCost)}',
                                      ),
                                      trailing: Chip(
                                        label: Text(s.siteStatus),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  );
                                },
                              ),
                        _proposals.isEmpty
                            ? const Center(
                                child: Text(
                                  'No proposals for this customer yet.',
                                  style: TextStyle(color: AppColors.textSecondary),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _proposals.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final p = _proposals[i];
                                  return Card(
                                    child: ListTile(
                                      onTap: () async {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => ProposalFormScreen(
                                              appState: widget.appState,
                                              existingProposal: p,
                                            ),
                                          ),
                                        );
                                        await _loadHistory();
                                      },
                                      title: Text(
                                        p.proposalNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${AppFormatters.dateDisplayFromIso(p.proposalDate)} • ${AppFormatters.quantity(p.systemCapacityKw)} kW ${p.systemType}',
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            AppFormatters.currencyCompact(
                                              p.grandTotal,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.secondaryGreen,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.picture_as_pdf_outlined,
                                            ),
                                            onPressed: () => _openProposalPdf(p),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                        _invoices.isEmpty
                            ? const Center(
                                child: Text(
                                  'No invoices for this customer yet.',
                                  style: TextStyle(color: AppColors.textSecondary),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _invoices.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final inv = _invoices[i];
                                  return Card(
                                    child: ListTile(
                                      onTap: () async {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => InvoiceFormScreen(
                                              appState: widget.appState,
                                              existingInvoice: inv,
                                            ),
                                          ),
                                        );
                                        await _loadHistory();
                                      },
                                      title: Text(
                                        inv.invoiceNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${AppFormatters.dateDisplayFromIso(inv.invoiceDate)} • ${inv.paymentStatus.label}',
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                AppFormatters.currencyCompact(
                                                  inv.grandTotal,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.primaryDarkBlue,
                                                ),
                                              ),
                                              if (inv.balanceAmount > 0.01)
                                                Text(
                                                  'Due ${AppFormatters.currencyCompact(inv.balanceAmount)}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.dangerRed,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.picture_as_pdf_outlined,
                                            ),
                                            onPressed: () =>
                                                _openInvoicePdf(inv),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
