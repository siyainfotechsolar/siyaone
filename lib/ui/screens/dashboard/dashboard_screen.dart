import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_branding.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/tax_calculator.dart';
import '../../../data/models/platform_models.dart';
import '../../../data/models/proposal.dart';
import '../../../data/services/offline_sync_engine.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../common/gate_screens.dart';
import '../common/notifications_screen.dart';
import '../components/component_master_screen.dart';
import '../customers/customers_screen.dart';
import '../expenses/site_expenses_screen.dart';
import '../invoices/invoice_form_screen.dart';
import '../invoices/invoices_screen.dart';
import '../payments/site_payments_screen.dart';
import '../proposals/proposal_form_screen.dart';
import '../proposals/proposals_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/backup_restore_screen.dart';
import '../settings/company_settings_screen.dart';
import '../sites/customer_sites_screen.dart';
import '../suppliers/suppliers_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.appState,
    this.session,
    this.syncEngine,
    this.optionalUpdatePolicy,
    this.onDismissOptionalUpdate,
    this.onSignOut,
  });

  final AppState appState;
  final SessionContext? session;
  final OfflineSyncEngine? syncEngine;
  final AppUpdatePolicy? optionalUpdatePolicy;
  final VoidCallback? onDismissOptionalUpdate;
  final VoidCallback? onSignOut;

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

  Future<void> _confirmSignOut(BuildContext context) async {
    final ownerLabel = session?.vendorProfile?.ownerName ??
        session?.user.email ??
        'your account';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out?'),
        content: Text(
          'Signed in as $ownerLabel.',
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
      onSignOut?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendorBusiness = session?.vendorProfile?.businessName.trim() ?? '';
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final settings = appState.settings;
        final stats = appState.stats;
        final displayName = vendorBusiness.isNotEmpty
            ? vendorBusiness
            : settings.companyName;
        final hasCustomLogo = !kIsWeb &&
            !settings.isLogoRemoved &&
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
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        '${AppBranding.appName} • ${AppBranding.tagline}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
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
              if (syncEngine != null && !kIsWeb)
                ValueListenableBuilder<SyncStatusSnapshot>(
                  valueListenable: syncEngine!.status,
                  builder: (context, snap, _) => IconButton(
                    tooltip: 'Cloud Sync (${snap.label})',
                    onPressed: appState.isSyncing
                        ? null
                        : () => appState.syncNow(syncEngine: syncEngine!),
                    icon: appState.isSyncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            snap.state == SyncVisualState.failed
                                ? Icons.sync_problem_rounded
                                : (snap.state == SyncVisualState.pending
                                    ? Icons.cloud_upload_outlined
                                    : Icons.cloud_done_outlined),
                          ),
                  ),
                ),
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
              if (onSignOut != null)
                IconButton(
                  tooltip: 'Sign Out',
                  onPressed: () => _confirmSignOut(context),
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
                  onRefresh: appState.refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (optionalUpdatePolicy != null &&
                          onDismissOptionalUpdate != null)
                        OptionalUpdateBanner(
                          policy: optionalUpdatePolicy!,
                          onDismiss: onDismissOptionalUpdate!,
                        ),
                      const SectionHeader(title: 'Business Overview'),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          mainAxisExtent: 132,
                        ),
                        children: [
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
                            title: 'Total Solar Sites',
                            value: '${stats.totalSites}',
                            subtitle:
                                'Running ${stats.runningSites} • Done ${stats.completedSites}',
                            icon: Icons.solar_power_outlined,
                            accentColor: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerSitesScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Running Sites',
                            value: '${stats.runningSites}',
                            icon: Icons.engineering_outlined,
                            accentColor: AppColors.primaryDarkBlue,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerSitesScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Completed Sites',
                            value: '${stats.completedSites}',
                            icon: Icons.task_alt_rounded,
                            accentColor: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerSitesScreen(appState: appState),
                              ),
                            ),
                          ),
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
                            title: 'Payments Received',
                            value: AppFormatters.currencyCompact(
                              stats.customerPaymentsReceived,
                            ),
                            icon: Icons.payments_outlined,
                            accentColor: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SitePaymentsScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Customer Outstanding',
                            value: AppFormatters.currencyCompact(
                              stats.customerOutstanding > 0
                                  ? stats.customerOutstanding
                                  : stats.pendingPaymentsAmount,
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
                          StatCard(
                            title: 'Total Site Expenses',
                            value: AppFormatters.currencyCompact(
                              stats.totalSiteExpenses,
                            ),
                            icon: Icons.receipt_outlined,
                            accentColor: AppColors.dangerRed,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SiteExpensesScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Supplier Outstanding',
                            value: AppFormatters.currencyCompact(
                              stats.supplierOutstanding,
                            ),
                            icon: Icons.store_outlined,
                            accentColor: AppColors.warningAmber,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SuppliersScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Estimated Profit',
                            value: AppFormatters.currencyCompact(
                              stats.estimatedProfit,
                            ),
                            icon: Icons.trending_up_rounded,
                            accentColor: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReportsScreen(appState: appState),
                              ),
                            ),
                          ),
                          StatCard(
                            title: 'Actual Profit / Loss',
                            value: AppFormatters.currencyCompact(
                              stats.actualProfit,
                            ),
                            icon: Icons.analytics_outlined,
                            accentColor: stats.actualProfit >= 0
                                ? AppColors.secondaryGreen
                                : AppColors.dangerRed,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReportsScreen(appState: appState),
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
                            title: 'Site Calculation',
                            subtitle: 'Survey, Structure & BOM',
                            icon: Icons.calculate_rounded,
                            color: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CustomerSitesScreen(appState: appState),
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
                            title: 'Payments',
                            subtitle: 'Site Receipts & Balance',
                            icon: Icons.payments_rounded,
                            color: AppColors.secondaryGreen,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SitePaymentsScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Site Expenses',
                            subtitle: 'Paid & Pending Bills',
                            icon: Icons.shopping_bag_outlined,
                            color: AppColors.dangerRed,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SiteExpensesScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Suppliers',
                            subtitle: 'Purchases & Ledger',
                            icon: Icons.store_mall_directory_rounded,
                            color: AppColors.primaryDarkBlue,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SuppliersScreen(appState: appState),
                              ),
                            ),
                          ),
                          _ActionTile(
                            title: 'Reports',
                            subtitle: 'P&L, PDF & Excel Export',
                            icon: Icons.assessment_rounded,
                            color: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReportsScreen(appState: appState),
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
                            title: 'Sync & Backup',
                            subtitle: 'Offline & Cloud Queue',
                            icon: Icons.cloud_sync_rounded,
                            color: AppColors.primaryBlueLight,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => BackupRestoreScreen(
                                  appState: appState,
                                  syncEngine: syncEngine,
                                ),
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
