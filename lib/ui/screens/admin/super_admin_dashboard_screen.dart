import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_branding.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/platform_models.dart';
import '../../../data/services/platform_service.dart';
import '../../widgets/section_header.dart';

class SuperAdminDashboardScreen extends StatefulWidget {
  const SuperAdminDashboardScreen({
    super.key,
    required this.session,
    required this.platformService,
    required this.onSignOut,
  });

  final SessionContext session;
  final PlatformService platformService;
  final VoidCallback onSignOut;

  @override
  State<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState extends State<SuperAdminDashboardScreen> {
  int _tabIndex = 0;
  bool _loading = true;
  String? _error;

  List<AdminVendorSummary> _vendors = [];
  List<SubscriptionPlan> _plans = [];
  List<AppVersionRecord> _versions = [];
  List<AuditLogEntry> _auditLogs = [];
  AppUpdatePolicy _policy = const AppUpdatePolicy();

  String _vendorSearch = '';
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _policy = widget.session.updatePolicy;
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.platformService.adminListVendors(),
        widget.platformService.adminListPlans(),
        widget.platformService.adminListVersions(),
        widget.platformService.fetchPublicUpdatePolicy(),
        widget.platformService.adminListAuditLogs(),
      ]);
      if (!mounted) return;
      setState(() {
        _vendors = results[0] as List<AdminVendorSummary>;
        _plans = results[1] as List<SubscriptionPlan>;
        _versions = results[2] as List<AppVersionRecord>;
        _policy = results[3] as AppUpdatePolicy;
        _auditLogs = results[4] as List<AuditLogEntry>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? AppColors.dangerRed : AppColors.secondaryGreen,
      ),
    );
  }

  Future<void> _changeVendorStatus(
    AdminVendorSummary item,
    AccountStatus newStatus, {
    bool assignTrialIfMissing = false,
  }) async {
    final reasonCtrl = TextEditingController();
    final needsReason = newStatus == AccountStatus.suspended ||
        newStatus == AccountStatus.rejected ||
        newStatus == AccountStatus.inactive;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${newStatus.label}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${item.profile?.businessName ?? item.user.email}\nOwner: ${item.profile?.ownerName ?? item.user.fullName}',
            ),
            if (needsReason) ...[
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reason / Note (Optional)',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(newStatus.label),
          ),
        ],
      ),
    );
    final reason = reasonCtrl.text;
    reasonCtrl.dispose();
    if (confirmed != true) return;

    try {
      await widget.platformService.adminUpdateVendorStatus(
        vendorId: item.user.id,
        status: newStatus,
        reason: reason,
        assignTrialIfMissing: assignTrialIfMissing,
      );
      await _loadAll();
      _snack('Vendor updated to ${newStatus.label}.');
    } catch (e) {
      _snack('Failed: $e', isError: true);
    }
  }

  Future<void> _openSubscriptionDialog(AdminVendorSummary item) async {
    SubscriptionPlan? selectedPlan = _plans.firstOrNull;
    final planNameCtrl =
        TextEditingController(text: selectedPlan?.name ?? 'Custom Plan');
    final priceCtrl =
        TextEditingController(text: '${selectedPlan?.price ?? 0}');
    final daysCtrl =
        TextEditingController(text: '${selectedPlan?.durationDays ?? 30}');
    final refCtrl = TextEditingController();
    String mode = 'UPI';
    bool extendExisting = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Subscription • ${item.profile?.businessName ?? ''}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_plans.isNotEmpty)
                  DropdownButtonFormField<SubscriptionPlan>(
                    initialValue: selectedPlan,
                    decoration: const InputDecoration(labelText: 'Select Plan'),
                    items: _plans
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text('${p.name} (₹${p.price.toInt()} / ${p.durationDays}d)'),
                          ),
                        )
                        .toList(),
                    onChanged: (p) {
                      if (p == null) return;
                      setD(() {
                        selectedPlan = p;
                        planNameCtrl.text = p.name;
                        priceCtrl.text = p.price.toString();
                        daysCtrl.text = p.durationDays.toString();
                      });
                    },
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: planNameCtrl,
                  decoration: const InputDecoration(labelText: 'Plan Name'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Price (₹)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: daysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Days'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Payment Mode'),
                  items: const ['UPI', 'Bank Transfer', 'Cash', 'Trial']
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => mode = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: refCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Reference / Note'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: extendExisting,
                  onChanged: (v) => setD(() => extendExisting = v),
                  title: const Text('Extend from current expiry (if active)'),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Activate / Renew'),
            ),
          ],
        ),
      ),
    );

    final pName = planNameCtrl.text;
    final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
    final days = int.tryParse(daysCtrl.text.trim()) ?? 30;
    final ref = refCtrl.text;
    planNameCtrl.dispose();
    priceCtrl.dispose();
    daysCtrl.dispose();
    refCtrl.dispose();

    if (saved != true) return;
    try {
      await widget.platformService.adminAssignOrRenewSubscription(
        vendorId: item.user.id,
        planName: pName,
        planId: selectedPlan?.id,
        price: price,
        durationDays: days > 0 ? days : 30,
        subscriptionStatus:
            selectedPlan?.billingCycle == 'trial' ? 'trial' : 'active',
        paymentMode: mode,
        referenceNote: ref,
        extendFromExistingExpiry: extendExisting,
      );
      await _loadAll();
      _snack('Subscription activated for ${item.profile?.businessName ?? ''}.');
    } catch (e) {
      _snack('Failed: $e', isError: true);
    }
  }

  Future<void> _showPaymentHistory(AdminVendorSummary item) async {
    try {
      final payments =
          await widget.platformService.adminListVendorPayments(item.user.id);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Payments • ${item.profile?.businessName ?? ''}'),
          content: SizedBox(
            width: 380,
            child: payments.isEmpty
                ? const Text('No subscription payments recorded yet.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: payments.length,
                    separatorBuilder: (_, _) => const Divider(height: 12),
                    itemBuilder: (_, i) {
                      final p = payments[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${p.planName} • ${AppFormatters.currency(p.amount)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${AppFormatters.dateDisplay(p.paymentDate)} • ${p.paymentMode}'
                          '${p.referenceNote.isNotEmpty ? ' • ${p.referenceNote}' : ''}',
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _snack('Could not load payment history: $e', isError: true);
    }
  }

  Future<void> _sendNotificationDialog({String? targetVendorId}) async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    String type = targetVendorId != null ? 'expiry_alert' : 'announcement';

    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          targetVendorId == null
              ? 'Broadcast Notification'
              : 'Send Vendor Notification',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Message *'),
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
            child: const Text('Send'),
          ),
        ],
      ),
    );
    final title = titleCtrl.text.trim();
    final message = msgCtrl.text.trim();
    titleCtrl.dispose();
    msgCtrl.dispose();

    if (send != true || title.isEmpty || message.isEmpty) return;
    try {
      await widget.platformService.adminSendNotification(
        targetVendorId: targetVendorId,
        title: title,
        message: message,
        type: type,
      );
      await _loadAll();
      _snack('Notification sent.');
    } catch (e) {
      _snack('Failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppBranding.appName} — Super Admin',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              AppBranding.developedBy,
              style: TextStyle(fontSize: 11, color: Color(0xFFD6E4F7)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isWide)
            NavigationRail(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.store_mall_directory_outlined),
                  label: Text('Sub Vendors'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.card_membership_outlined),
                  label: Text('Plans'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.system_update_outlined),
                  label: Text('App Updates'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.notifications_active_outlined),
                  label: Text('Alerts & Logs'),
                ),
              ],
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_error!),
                        ),
                      )
                    : IndexedStack(
                        index: _tabIndex,
                        children: [
                          _buildVendorsTab(),
                          _buildPlansTab(),
                          _buildUpdatePolicyTab(),
                          _buildAlertsAndLogsTab(),
                        ],
                      ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.store_mall_directory_outlined),
                  label: 'Vendors',
                ),
                NavigationDestination(
                  icon: Icon(Icons.card_membership_outlined),
                  label: 'Plans',
                ),
                NavigationDestination(
                  icon: Icon(Icons.system_update_outlined),
                  label: 'Updates',
                ),
                NavigationDestination(
                  icon: Icon(Icons.notifications_active_outlined),
                  label: 'Logs',
                ),
              ],
            ),
    );
  }

  Future<void> _openRegisterSubVendorDialog() async {
    final formKey = GlobalKey<FormState>();
    final bizCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final gstCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final refCtrl = TextEditingController();

    var initialStatus = AccountStatus.active;
    SubscriptionPlan? selectedPlan = _plans.firstOrNull;
    var paymentMode = 'UPI';
    var obscurePass = true;
    var submitting = false;
    String? dialogError;

    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Register New Sub Vendor'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: bizCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Business Name *'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: ownerCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Owner Name *'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: mobileCtrl,
                      keyboardType: TextInputType.phone,
                      decoration:
                          const InputDecoration(labelText: 'Mobile Number *'),
                      validator: (v) =>
                          (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10
                              ? 'Enter valid 10-digit mobile'
                              : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email *'),
                      validator: (v) =>
                          v == null || !v.contains('@') ? 'Valid email required' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: addressCtrl,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Business Address'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: gstCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration:
                          const InputDecoration(labelText: 'GSTIN (Optional)'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: passCtrl,
                      obscureText: obscurePass,
                      decoration: InputDecoration(
                        labelText: 'Password (min 6 chars) *',
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePass
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setD(() => obscurePass = !obscurePass),
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').length < 6 ? 'Minimum 6 characters' : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<AccountStatus>(
                      initialValue: initialStatus,
                      decoration:
                          const InputDecoration(labelText: 'Initial Status'),
                      items: const [
                        DropdownMenuItem(
                          value: AccountStatus.active,
                          child: Text('Active (Ready to Login)'),
                        ),
                        DropdownMenuItem(
                          value: AccountStatus.pending,
                          child: Text('Pending Approval'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setD(() => initialStatus = v);
                      },
                    ),
                    if (_plans.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<SubscriptionPlan?>(
                        initialValue: selectedPlan,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Assign Subscription Plan',
                        ),
                        items: [
                          const DropdownMenuItem<SubscriptionPlan?>(
                            value: null,
                            child: Text('No Plan Yet'),
                          ),
                          ..._plans.map(
                            (pl) => DropdownMenuItem<SubscriptionPlan?>(
                              value: pl,
                              child: Text(
                                '${pl.name} (${AppFormatters.currencyCompact(pl.price)} / ${pl.durationDays}d)',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setD(() => selectedPlan = v),
                      ),
                    ],
                    if (selectedPlan != null && selectedPlan!.price > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: paymentMode,
                              decoration: const InputDecoration(
                                labelText: 'Payment Mode',
                              ),
                              items: const ['UPI', 'Bank', 'Cash', 'Cheque']
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setD(() => paymentMode = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: refCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Ref Note',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogError!,
                        style: const TextStyle(
                          color: AppColors.dangerRed,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setD(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        await widget.platformService.adminCreateSubVendor(
                          businessName: bizCtrl.text,
                          ownerName: ownerCtrl.text,
                          mobile: mobileCtrl.text,
                          email: emailCtrl.text,
                          address: addressCtrl.text,
                          gstin: gstCtrl.text,
                          password: passCtrl.text,
                          initialStatus: initialStatus,
                          plan: selectedPlan,
                          paymentMode: paymentMode,
                          referenceNote: refCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setD(() {
                          submitting = false;
                          dialogError = '$e';
                        });
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Create Sub Vendor'),
            ),
          ],
        ),
      ),
    );

    bizCtrl.dispose();
    ownerCtrl.dispose();
    mobileCtrl.dispose();
    emailCtrl.dispose();
    addressCtrl.dispose();
    gstCtrl.dispose();
    passCtrl.dispose();
    refCtrl.dispose();

    if (created == true) {
      _snack('Sub Vendor registered & ready!');
      await _loadAll();
    }
  }

  Widget _buildVendorsTab() {
    final filtered = _vendors.where((v) {
      if (_statusFilter != 'all' && v.user.status.value != _statusFilter) {
        return false;
      }
      if (_vendorSearch.trim().isNotEmpty) {
        final q = _vendorSearch.trim().toLowerCase();
        final hay = [
          v.profile?.businessName ?? '',
          v.profile?.ownerName ?? '',
          v.user.email,
          v.user.mobile,
        ].join(' ').toLowerCase();
        return hay.contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: 'Sub Vendor Management (${filtered.length})',
          subtitle: 'Platform-level accounts only (private data isolated)',
          trailing: FilledButton.icon(
            onPressed: _openRegisterSubVendorDialog,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text('Add Sub Vendor'),
          ),
        ),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search Business / Owner / Mobile / Email',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => _vendorSearch = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              'all',
              'pending',
              'active',
              'inactive',
              'suspended',
              'expired',
              'rejected',
            ]
                .map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(s.toUpperCase()),
                      selected: _statusFilter == s,
                      onSelected: (_) => setState(() => _statusFilter = s),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('No Sub Vendors match the selected filter.'),
            ),
          )
        else
          ...filtered.map((item) {
            final u = item.user;
            final p = item.profile;
            final sub = item.latestSubscription;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            p?.businessName ?? u.email,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDarkBlue,
                            ),
                          ),
                        ),
                        Chip(
                          label: Text(
                            u.status.label,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Owner: ${p?.ownerName ?? u.fullName} • Mob: ${p?.mobile ?? u.mobile} • ${u.email}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Registered: ${u.createdAt != null ? AppFormatters.dateDisplay(u.createdAt!) : '-'}'
                      ' • Last Login: ${u.lastLoginAt != null ? AppFormatters.dateDisplay(u.lastLoginAt!) : 'Never'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (sub != null)
                      Text(
                        'Plan: ${sub.planName} • Expires: ${AppFormatters.dateDisplay(sub.expiryDate)} (${sub.status})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sub.isValidNow
                              ? AppColors.secondaryGreen
                              : AppColors.dangerRed,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (u.status == AccountStatus.pending)
                          FilledButton(
                            onPressed: () => _changeVendorStatus(
                              item,
                              AccountStatus.active,
                              assignTrialIfMissing: true,
                            ),
                            child: const Text('Approve & Start Trial'),
                          ),
                        if (u.status == AccountStatus.pending)
                          OutlinedButton(
                            onPressed: () => _changeVendorStatus(
                              item,
                              AccountStatus.rejected,
                            ),
                            child: const Text('Reject'),
                          ),
                        if (u.status == AccountStatus.inactive ||
                            u.status == AccountStatus.suspended)
                          FilledButton(
                            onPressed: () => _changeVendorStatus(
                              item,
                              AccountStatus.active,
                            ),
                            child: const Text('Reactivate'),
                          ),
                        if (u.status == AccountStatus.active ||
                            u.status == AccountStatus.approved)
                          OutlinedButton(
                            onPressed: () => _changeVendorStatus(
                              item,
                              AccountStatus.inactive,
                            ),
                            child: const Text('Deactivate'),
                          ),
                        if (u.status != AccountStatus.suspended)
                          OutlinedButton(
                            onPressed: () => _changeVendorStatus(
                              item,
                              AccountStatus.suspended,
                            ),
                            child: const Text('Suspend'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _openSubscriptionDialog(item),
                          icon: const Icon(Icons.card_membership, size: 16),
                          label: const Text('Subscription'),
                        ),
                        TextButton(
                          onPressed: () => _showPaymentHistory(item),
                          child: const Text('Payments'),
                        ),
                        TextButton(
                          onPressed: () => _sendNotificationDialog(
                            targetVendorId: u.id,
                          ),
                          child: const Text('Notify'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildPlansTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: 'Subscription Plans (${_plans.length})',
          trailing: FilledButton.icon(
            onPressed: () => _openPlanEditor(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New Plan'),
          ),
        ),
        ..._plans.map(
          (p) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(
                '${p.name} (${p.billingCycle})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${AppFormatters.currency(p.price)} • ${p.durationDays} days'
                '${p.description.isNotEmpty ? ' • ${p.description}' : ''}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _openPlanEditor(existing: p),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openPlanEditor({SubscriptionPlan? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final daysCtrl =
        TextEditingController(text: '${existing?.durationDays ?? 30}');
    final priceCtrl = TextEditingController(text: '${existing?.price ?? 0}');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String cycle = existing?.billingCycle ?? 'custom';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? 'Create Plan' : 'Edit Plan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Plan Name'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: cycle,
                  decoration: const InputDecoration(labelText: 'Billing Cycle'),
                  items: const [
                    'trial',
                    'monthly',
                    'quarterly',
                    'half_yearly',
                    'annual',
                    'custom',
                  ]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setD(() => cycle = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Duration (Days)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Price (₹)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final name = nameCtrl.text;
    final days = int.tryParse(daysCtrl.text.trim()) ?? 30;
    final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
    final desc = descCtrl.text;
    nameCtrl.dispose();
    daysCtrl.dispose();
    priceCtrl.dispose();
    descCtrl.dispose();
    if (ok != true || name.trim().isEmpty) return;

    await widget.platformService.adminSavePlan(
      id: existing?.id,
      name: name,
      billingCycle: cycle,
      durationDays: days,
      price: price,
      description: desc,
    );
    await _loadAll();
  }

  Widget _buildUpdatePolicyTab() {
    return _UpdatePolicyEditor(
      policy: _policy,
      versions: _versions,
      onSave: ({
        required latestVersion,
        required latestCode,
        required minVersion,
        required minCode,
        required forceUpdate,
        required optionalUpdate,
        required apkUrl,
        required releaseNotes,
        required maintenanceMode,
        required maintenanceMsg,
        required supportPhone,
        required supportEmail,
        required supportWhatsapp,
      }) async {
        try {
          await widget.platformService.adminPublishVersionAndPolicy(
            latestVersion: latestVersion,
            latestVersionCode: latestCode,
            minimumSupportedVersion: minVersion,
            minimumVersionCode: minCode,
            forceUpdate: forceUpdate,
            optionalUpdate: optionalUpdate,
            apkDownloadUrl: apkUrl,
            releaseNotes: releaseNotes,
            maintenanceMode: maintenanceMode,
            maintenanceMessage: maintenanceMsg,
            supportPhone: supportPhone,
            supportEmail: supportEmail,
            supportWhatsapp: supportWhatsapp,
          );
          await _loadAll();
          _snack('App update & maintenance policy saved.');
        } catch (e) {
          _snack('Failed: $e', isError: true);
        }
      },
    );
  }

  Widget _buildAlertsAndLogsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: 'Notifications & Admin Activity Logs',
          trailing: FilledButton.icon(
            onPressed: () => _sendNotificationDialog(),
            icon: const Icon(Icons.campaign_outlined, size: 18),
            label: const Text('Broadcast'),
          ),
        ),
        if (_auditLogs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No admin activity logged yet.'),
            ),
          )
        else
          ..._auditLogs.map(
            (log) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.history_rounded),
                title: Text(
                  '${log.action} • ${log.targetType}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${log.actorEmail} • ${log.targetId} • ${AppFormatters.dateDisplay(log.createdAt)}',
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UpdatePolicyEditor extends StatefulWidget {
  const _UpdatePolicyEditor({
    required this.policy,
    required this.versions,
    required this.onSave,
  });

  final AppUpdatePolicy policy;
  final List<AppVersionRecord> versions;
  final Future<void> Function({
    required String latestVersion,
    required int latestCode,
    required String minVersion,
    required int minCode,
    required bool forceUpdate,
    required bool optionalUpdate,
    required String apkUrl,
    required String releaseNotes,
    required bool maintenanceMode,
    required String maintenanceMsg,
    required String supportPhone,
    required String supportEmail,
    required String supportWhatsapp,
  }) onSave;

  @override
  State<_UpdatePolicyEditor> createState() => _UpdatePolicyEditorState();
}

class _UpdatePolicyEditorState extends State<_UpdatePolicyEditor> {
  late final TextEditingController _latestVerCtrl;
  late final TextEditingController _latestCodeCtrl;
  late final TextEditingController _minVerCtrl;
  late final TextEditingController _minCodeCtrl;
  late final TextEditingController _apkUrlCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _maintMsgCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _waCtrl;

  late bool _forceUpdate;
  late bool _optionalUpdate;
  late bool _maintenanceMode;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.policy;
    _latestVerCtrl = TextEditingController(text: p.latestVersion);
    _latestCodeCtrl = TextEditingController(text: '${p.latestVersionCode}');
    _minVerCtrl = TextEditingController(text: p.minimumSupportedVersion);
    _minCodeCtrl = TextEditingController(text: '${p.minimumVersionCode}');
    _apkUrlCtrl = TextEditingController(text: p.apkDownloadUrl);
    _notesCtrl = TextEditingController(text: p.releaseNotes);
    _maintMsgCtrl = TextEditingController(text: p.maintenanceMessage);
    _phoneCtrl = TextEditingController(text: p.supportPhone);
    _emailCtrl = TextEditingController(text: p.supportEmail);
    _waCtrl = TextEditingController(text: p.supportWhatsapp);
    _forceUpdate = p.forceUpdate;
    _optionalUpdate = p.optionalUpdate;
    _maintenanceMode = p.maintenanceMode;
  }

  @override
  void dispose() {
    _latestVerCtrl.dispose();
    _latestCodeCtrl.dispose();
    _minVerCtrl.dispose();
    _minCodeCtrl.dispose();
    _apkUrlCtrl.dispose();
    _notesCtrl.dispose();
    _maintMsgCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _waCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionHeader(
          title: 'App Update & Maintenance Policy',
          subtitle: 'Control optional/force updates & support contact remotely',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _latestVerCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Latest Version',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _latestCodeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Latest Code',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _minVerCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Minimum Version',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _minCodeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Minimum Code',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _apkUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'HTTPS APK Download URL',
                    hintText: 'https://...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Release Notes'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _optionalUpdate,
                  onChanged: (v) => setState(() => _optionalUpdate = v),
                  title: const Text('Enable Optional Update Prompt'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _forceUpdate,
                  onChanged: (v) => setState(() => _forceUpdate = v),
                  title: const Text('Enable Mandatory Force Update'),
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _maintenanceMode,
                  onChanged: (v) => setState(() => _maintenanceMode = v),
                  title: const Text('Maintenance Mode (Blocks Sub Vendors)'),
                ),
                TextField(
                  controller: _maintMsgCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Maintenance Message',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Support Phone'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _waCtrl,
                  decoration: const InputDecoration(labelText: 'Support WhatsApp'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(labelText: 'Support Email'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          try {
                            await widget.onSave(
                              latestVersion: _latestVerCtrl.text,
                              latestCode:
                                  int.tryParse(_latestCodeCtrl.text.trim()) ??
                                      1,
                              minVersion: _minVerCtrl.text,
                              minCode:
                                  int.tryParse(_minCodeCtrl.text.trim()) ?? 1,
                              forceUpdate: _forceUpdate,
                              optionalUpdate: _optionalUpdate,
                              apkUrl: _apkUrlCtrl.text,
                              releaseNotes: _notesCtrl.text,
                              maintenanceMode: _maintenanceMode,
                              maintenanceMsg: _maintMsgCtrl.text,
                              supportPhone: _phoneCtrl.text,
                              supportEmail: _emailCtrl.text,
                              supportWhatsapp: _waCtrl.text,
                            );
                          } finally {
                            if (mounted) setState(() => _saving = false);
                          }
                        },
                  icon: const Icon(Icons.publish_rounded),
                  label: Text(_saving ? 'Publishing...' : 'Publish & Save Policy'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionHeader(title: 'Version History (${widget.versions.length})'),
        ...widget.versions.map(
          (v) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('v${v.versionName} (Code ${v.versionCode})'),
              subtitle: Text(v.releaseNotes),
              trailing: TextButton(
                onPressed: () {
                  setState(() {
                    _latestVerCtrl.text = v.versionName;
                    _latestCodeCtrl.text = '${v.versionCode}';
                    _apkUrlCtrl.text = v.apkDownloadUrl;
                    _notesCtrl.text = v.releaseNotes;
                  });
                },
                child: const Text('Rollback'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
