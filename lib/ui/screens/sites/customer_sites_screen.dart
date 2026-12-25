import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/models/proposal.dart';
import '../proposals/proposal_form_screen.dart';
import 'site_survey_form_screen.dart';

class CustomerSitesScreen extends StatefulWidget {
  const CustomerSitesScreen({
    super.key,
    required this.appState,
    this.filterCustomer,
  });

  final AppState appState;
  final Customer? filterCustomer;

  @override
  State<CustomerSitesScreen> createState() => _CustomerSitesScreenState();
}

class _CustomerSitesScreenState extends State<CustomerSitesScreen> {
  final _searchCtrl = TextEditingController();
  List<CustomerSite> _sites = [];
  String _statusFilter = 'All';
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
    final rows = await DatabaseHelper.instance.getCustomerSites(
      customerId: widget.filterCustomer?.id,
      query: _searchCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _sites = rows;
      _loading = false;
    });
  }

  Future<void> _openForm([CustomerSite? site]) async {
    final res = await Navigator.of(context).push<CustomerSite>(
      MaterialPageRoute(
        builder: (_) => SiteSurveyFormScreen(
          appState: widget.appState,
          existingSite: site,
          initialCustomer: widget.filterCustomer,
        ),
      ),
    );
    if (res != null) await _load();
  }

  Future<void> _createProposalFromSite(CustomerSite site) async {
    final customer = await DatabaseHelper.instance.getCustomerById(site.customerId);
    if (!mounted) return;
    final nextNum = await DatabaseHelper.instance.generateNextProposalNumber();
    final now = DateTime.now();
    final items = <ProposalItem>[
      if (site.panelQuantity > 0)
        ProposalItem(
          description: 'Solar PV Modules (${site.panelWattage.toStringAsFixed(0)} Wp)',
          brandName: site.panelBrand,
          modelName: site.panelModel,
          specification: '${site.panelWattage.toStringAsFixed(0)} Wp',
          quantity: site.panelQuantity.toDouble(),
          unit: 'Nos',
          rate: 0,
          amount: 0,
          itemCategory: 'Solar Panels',
        ),
      if (site.inverterBrand.isNotEmpty || site.inverterAcKw.isNotEmpty)
        ProposalItem(
          description: 'Solar Inverter (${site.inverterAcKw})',
          brandName: site.inverterBrand,
          modelName: site.inverterModel,
          specification: site.inverterAcKw,
          quantity: site.inverterQuantity.toDouble(),
          unit: 'Nos',
          rate: 0,
          amount: 0,
          itemCategory: 'Inverters',
        ),
      if (site.structureCost > 0)
        ProposalItem(
          description: 'GI Mounting Structure (${site.roofType})',
          specification:
              '${site.totalPipeQty} Pipes (${site.estimatedPipeWeight} kg)',
          quantity: 1,
          unit: 'Set',
          rate: site.structureCost,
          amount: site.structureCost,
          itemCategory: 'Structure',
        ),
      ...site.electricalMaterials
          .where((e) => e.quantity > 0)
          .map(
            (e) => ProposalItem(
              description: e.name,
              specification: e.specification,
              quantity: e.quantity,
              unit: e.unit,
              rate: e.rate,
              amount: e.amount,
              itemCategory: ProposalItem.inferCategory(e.name),
            ),
          ),
      if (site.installationCost + site.labourCost > 0)
        ProposalItem(
          description: 'Installation & Commissioning',
          quantity: 1,
          unit: 'Lot',
          rate: site.installationCost + site.labourCost,
          amount: site.installationCost + site.labourCost,
          itemCategory: 'Installation',
        ),
    ];

    final seedProposal = Proposal(
      proposalNumber: nextNum,
      proposalDate: AppFormatters.dateIso(now),
      validityDate: AppFormatters.dateIso(now.add(const Duration(days: 15))),
      customerId: site.customerId,
      customerName: customer?.name ?? site.customerName,
      customerMobile: customer?.mobile ?? '',
      customerAddress:
          site.siteAddress.isNotEmpty ? site.siteAddress : (customer?.fullAddress ?? ''),
      consumerNumber: customer?.consumerNumber ?? '',
      siteId: site.id,
      systemCapacityKw: site.totalDcKw > 0 ? site.totalDcKw : site.proposedCapacityKw,
      panelBrand: site.panelBrand,
      panelModel: site.panelModel,
      panelWattage: site.panelWattage,
      panelQuantity: site.panelQuantity,
      inverterBrand: site.inverterBrand,
      inverterModel: site.inverterModel,
      inverterCapacity: site.inverterAcKw,
      structureType: site.roofType,
      termsAndConditions: widget.appState.settings.termsAndConditions,
      items: items,
    );

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProposalFormScreen(
          appState: widget.appState,
          existingProposal: seedProposal,
          initialCustomer: customer,
          isCloneSeed: true,
        ),
      ),
    );
    await _load();
  }

  Future<void> _deleteSite(CustomerSite site) async {
    if (site.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Site?'),
        content: Text('Delete site "${site.siteName}"?'),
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
    if (ok != true) return;
    await DatabaseHelper.instance.deleteCustomerSite(site.id!);
    await widget.appState.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _statusFilter == 'All'
        ? _sites
        : _sites.where((s) => s.siteStatus == _statusFilter).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.filterCustomer != null
              ? '${widget.filterCustomer!.name} Sites'
              : 'Site Survey & Calculation',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Site'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Search site, customer, panel or inverter...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => _load(),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', ...CustomerSite.siteStatuses]
                        .map(
                          (st) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(st),
                              selected: _statusFilter == st,
                              onSelected: (_) =>
                                  setState(() => _statusFilter = st),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                    ? const Center(
                        child: Text(
                          'No sites found. Tap Add Site to create a solar site calculation.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final s = visible[i];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.siteName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                            color: AppColors.primaryDarkBlue,
                                          ),
                                        ),
                                      ),
                                      Chip(
                                        label: Text(s.siteStatus),
                                        backgroundColor: s.siteStatus == 'Completed'
                                            ? AppColors.secondaryGreenLight
                                            : AppColors.surfaceTint,
                                        labelStyle: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: s.siteStatus == 'Completed'
                                              ? AppColors.secondaryGreen
                                              : AppColors.primaryDarkBlue,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ],
                                  ),
                                  if (s.customerName.isNotEmpty)
                                    Text(
                                      s.customerName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  if (s.siteAddress.isNotEmpty)
                                    Text(
                                      s.siteAddress,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        'Roof: ${s.roofType}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      Text(
                                        'DC: ${s.totalDcKw.toStringAsFixed(2)} kW',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.secondaryGreen,
                                        ),
                                      ),
                                      if (s.inverterAcKw.isNotEmpty)
                                        Text(
                                          'AC: ${s.inverterAcKw}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      Text(
                                        'Site Cost: ${AppFormatters.currencyCompact(s.totalSiteCost)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _openForm(s),
                                        icon: const Icon(Icons.edit_outlined, size: 16),
                                        label: const Text('Edit'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () => _createProposalFromSite(s),
                                        icon: const Icon(Icons.description_outlined, size: 16),
                                        label: const Text('Proposal'),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        onPressed: () => _deleteSite(s),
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
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
