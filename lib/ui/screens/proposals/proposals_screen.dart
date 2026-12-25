import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/pdf_service.dart';
import '../../widgets/whatsapp_share_dialog.dart';
import '../pdf/pdf_preview_screen.dart';
import 'proposal_form_screen.dart';

class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({
    super.key,
    required this.appState,
    this.onConvertToInvoice,
  });

  final AppState appState;
  final Future<void> Function(Proposal proposal)? onConvertToInvoice;

  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> {
  final _searchCtrl = TextEditingController();
  List<Proposal> _proposals = [];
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

  Future<void> _load([String query = '']) async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getProposals(query: query);
    if (!mounted) return;
    setState(() {
      _proposals = list;
      _loading = false;
    });
  }

  Future<void> _openForm([
    Proposal? proposal,
    bool isClone = false,
    bool panelInverterOnly = false,
  ]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProposalFormScreen(
          appState: widget.appState,
          existingProposal: proposal,
          isCloneSeed: isClone,
          panelInverterOnlyMode: panelInverterOnly,
        ),
      ),
    );
    await _load(_searchCtrl.text);
  }

  Future<void> _cloneProposal(
    Proposal original, {
    bool panelInverterOnly = false,
  }) async {
    final cloned = await DatabaseHelper.instance.prepareClonedProposal(original);
    if (!mounted) return;
    await _openForm(cloned, true, panelInverterOnly);
  }

  Future<void> _previewPdf(Proposal proposal) async {
    final bytes = await PdfService.instance.generateProposalPdf(
      proposal: proposal,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: 'Proposal ${proposal.proposalNumber}',
          fileName: 'Proposal_${proposal.proposalNumber}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: SolarPresets.proposalWhatsAppMessage(
            customerName: proposal.customerName,
            proposalNumber: proposal.proposalNumber,
          ),
          whatsAppButtonLabel: 'Share Proposal on WhatsApp',
        ),
      ),
    );
  }

  Future<void> _shareWhatsApp(Proposal proposal) async {
    try {
      final bytes = await PdfService.instance.generateProposalPdf(
        proposal: proposal,
        company: widget.appState.settings,
      );
      final file = await PdfService.instance.savePdfLocally(
        bytes: bytes,
        fileName: 'Proposal_${proposal.proposalNumber}.pdf',
      );
      if (!mounted) return;
      await WhatsAppShareDialog.show(
        context: context,
        pdfFilePath: file.path,
        defaultMessage: SolarPresets.proposalWhatsAppMessage(
          customerName: proposal.customerName,
          proposalNumber: proposal.proposalNumber,
        ),
        documentTitle: 'Proposal ${proposal.proposalNumber}',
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

  Future<void> _deleteProposal(Proposal proposal) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Proposal?'),
        content: Text(
          'Delete proposal ${proposal.proposalNumber} for ${proposal.customerName}?',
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
    if (confirm != true || proposal.id == null) return;
    await DatabaseHelper.instance.deleteProposal(proposal.id!);
    await widget.appState.refresh();
    await _load(_searchCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Proposal History')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('New Proposal'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _load,
              decoration: InputDecoration(
                hintText: 'Search proposal #, customer or mobile...',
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
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _proposals.isEmpty
                    ? const Center(
                        child: Text(
                          'No proposals yet.\nTap "New Proposal" to create one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _load(_searchCtrl.text),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 84),
                          itemCount: _proposals.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, index) {
                            final p = _proposals[index];
                            return Card(
                              child: InkWell(
                                onTap: () => _openForm(p),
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
                                              p.proposalNumber,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    AppColors.primaryDarkBlue,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            AppFormatters.dateDisplayFromIso(
                                              p.proposalDate,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            AppFormatters.currencyCompact(
                                              p.grandTotal,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.secondaryGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        p.customerName,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${p.customerMobile} • ${AppFormatters.quantity(p.systemCapacityKw)} kW ${p.systemType}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const Divider(height: 18),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _previewPdf(p),
                                            icon: const Icon(
                                              Icons.picture_as_pdf_outlined,
                                              size: 16,
                                            ),
                                            label: const Text('PDF'),
                                          ),
                                          FilledButton.icon(
                                            onPressed: () => _shareWhatsApp(p),
                                            icon: const Icon(
                                              Icons.chat_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('WhatsApp'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _cloneProposal(p),
                                            icon: const Icon(
                                              Icons.copy_all_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('Clone'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _cloneProposal(
                                              p,
                                              panelInverterOnly: true,
                                            ),
                                            icon: const Icon(
                                              Icons.swap_horiz_rounded,
                                              size: 16,
                                            ),
                                            label: const Text('Panel/Inv Copy'),
                                          ),
                                          if (widget.onConvertToInvoice != null)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  widget.onConvertToInvoice!(p),
                                              icon: const Icon(
                                                Icons.receipt_long_outlined,
                                                size: 16,
                                              ),
                                              label: const Text('To Invoice'),
                                            ),
                                          IconButton(
                                            onPressed: () => _deleteProposal(p),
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
