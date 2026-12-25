import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/tax_calculator.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/supabase_sync_service.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../components/component_master_screen.dart';
import '../customers/customers_screen.dart';
import '../invoices/invoice_form_screen.dart';
import '../invoices/invoices_screen.dart';
import '../proposals/proposal_form_screen.dart';
import '../proposals/proposals_screen.dart';
import '../settings/backup_restore_screen.dart';
import '../settings/company_settings_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  Future<void> _convertProposalToInvoice(
    BuildContext context,
    Proposal proposal,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InvoiceFormScreen(
          appState: appState,
          fromProposal: proposal,
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    SupabaseSyncService syncService,
  ) async {
    final owner = syncService.currentOwner;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out?'),
        content: Text(
          'Signed in as ${owner != null ? '${owner.name} (${owner.mobile})' : 'owner'}.\n\nSigning out clears local cached data from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await syncService.signOut();
    }
  }

  Future<void> _syncCentral(
    BuildContext context,
    SupabaseSyncService syncService,
  ) async {
    try {
      await appState.syncFromCentralAndRefresh(syncService);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Central database synced.'),
          backgroundColor: AppColors.secondaryGreen,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sync failed: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final syncService = SupabaseSyncService();
    final owner = syncService.currentOwner;
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final settings = appState.settings;
        final stats = appState.stats;
        final hasCustomLogo = !settings.isLogoRemoved &&
            settings.logoPath.isNotEmpty &&
            File(settings.logoPath).existsSync();

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: hasCustomLogo
                      ? Image.file(
                          File(settings.logoPath),
                          fit: BoxFit.contain,
                        )
                      : settings.isLogoRemoved
                          ? const Icon(
                              Icons.wb_sunny_rounded,
                              color: AppColors.secondaryGreen,
                              size: 22,
                            )
                          : Image.asset(
                              'assets/icon/company_logo.jpg',
                              fit: BoxFit.cover,
                            ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.companyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        owner != null
                            ? 'Central DB • ${owner.name} (${owner.mobile})'
                            : 'Solar Proposals & Billing',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFD6E4F7),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (syncService.isAllowedSession)
                IconButton(
                  tooltip: 'Sync Central Database',
                  onPressed: appState.isSyncing
                      ? null
                      : () => _syncCentral(context, syncService),
                  icon: appState.isSyncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.sync_rounded),
                ),
              if (syncService.isAllowedSession)
                IconButton(
                  tooltip: 'Sign Out',
                  onPressed: () => _confirmSignOut(context, syncService),
                  icon: const Icon(Icons.logout_rounded),
                ),
              IconButton(
                tooltip: 'Company Settings',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CompanySettingsScreen(appState: appState),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: appState.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => syncService.isAllowedSession
                      ? appState.syncFromCentralAndRefresh(syncService)
                      : appState.refresh(),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const SectionHeader(title: 'Business Overview'),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 126,
                        ),
                        children: [
                          StatCard(
                            title: 'Total Proposals',
                            value: '${stats.totalProposals}',
                            icon: Icons.description_outlined,
                            accentColor: AppColors.primaryDarkBlue,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProposalsScreen(
                                  appState: appState,
                                  onConvertToInvoice: (p) =>
                                      _convertProposalToInvoice(context, p),
                                ),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Total Invoices',
                            value: '${stats.totalInvoices}',
                            icon: Icons.receipt_long_outlined,
                            accentColor: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvoicesScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Total Customers',
                            value: '${stats.totalCustomers}',
                            icon: Icons.people_outline_rounded,
                            accentColor: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomersScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Pending Payments',
                            value: AppFormatters.currencyCompact(
                              stats.pendingPaymentsAmount,
                            ),
                            subtitle: stats.pendingInvoicesCount > 0
                                ? '${stats.pendingInvoicesCount} pending invoice${stats.pendingInvoicesCount > 1 ? 's' : ''}'
                                : 'All settled',
                            icon: Icons.account_balance_wallet_outlined,
                            accentColor: AppColors.warningAmber,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InvoicesScreen(
                                  appState: appState,
                                  initialStatusFilter: PaymentStatus.unpaid,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Quick Actions',
                        subtitle: 'Create & share solar PDFs in under 2 minutes',
                      ),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 112,
                        ),
                        children: [
                          _ActionTile(
                            title: 'New Proposal',
                            subtitle: 'Solar Quotation',
                            icon: Icons.note_add_rounded,
                            color: AppColors.primaryDarkBlue,
                            isPrimary: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProposalFormScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'New Invoice',
                            subtitle: 'GST / Non-GST',
                            icon: Icons.add_card_rounded,
                            color: AppColors.secondaryGreen,
                            isPrimary: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvoiceFormScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Customers',
                            subtitle: 'Manage & History',
                            icon: Icons.groups_rounded,
                            color: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomersScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Component Master',
                            subtitle: 'Brands, Models & Rates',
                            icon: Icons.solar_power_rounded,
                            color: AppColors.primaryDarkBlue,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ComponentMasterScreen(),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Proposal History',
                            subtitle: 'Clone, PDF & Share',
                            icon: Icons.history_edu_rounded,
                            color: AppColors.primaryDarkBlue,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProposalsScreen(
                                  appState: appState,
                                  onConvertToInvoice: (p) =>
                                      _convertProposalToInvoice(context, p),
                                ),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Invoice History',
                            subtitle: 'Clone, Payments & PDFs',
                            icon: Icons.inventory_rounded,
                            color: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvoicesScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Company Settings',
                            subtitle: 'Logo, Bank & Terms',
                            icon: Icons.business_center_rounded,
                            color: AppColors.textSecondary,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CompanySettingsScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Central Sync',
                            subtitle: 'Live Cloud Database',
                            icon: Icons.cloud_sync_rounded,
                            color: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    BackupRestoreScreen(appState: appState),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
    this.isPrimary = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isPrimary ? color : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isPrimary ? color : AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                size: 26,
                color: isPrimary ? Colors.white : color,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isPrimary ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isPrimary
                          ? Colors.white.withValues(alpha: 0.85)
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
