import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_branding.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/platform_models.dart';
import '../../../data/services/apk_update_service.dart';

Future<void> launchUpdateDownloadUrl(BuildContext context, String rawUrl) async {
  final trimmed = rawUrl.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.scheme.toLowerCase() != 'https') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Valid HTTPS download link is not configured yet.'),
        backgroundColor: AppColors.dangerRed,
      ),
    );
    return;
  }
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open download link.'),
        backgroundColor: AppColors.dangerRed,
      ),
    );
  }
}

class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({
    super.key,
    required this.policy,
    required this.onRetry,
    this.onSignOut,
  });

  final AppUpdatePolicy policy;
  final VoidCallback onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceTint,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.engineering_rounded,
                        size: 56,
                        color: AppColors.warningAmber,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Scheduled Maintenance',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDarkBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        policy.maintenanceMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 18),
                      _SupportContactBox(policy: policy),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Check Again'),
                      ),
                      if (onSignOut != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: onSignOut,
                          child: const Text('Sign Out'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({
    super.key,
    required this.policy,
    required this.onRetry,
    this.apkUpdateService = const ApkUpdateService(),
  });

  final AppUpdatePolicy policy;
  final VoidCallback onRetry;
  final ApkUpdateService apkUpdateService;

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _downloading = false;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _downloadedPath;
  String? _statusMessage;
  String? _errorMessage;

  String _formatMb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Future<void> _handleUpdateTap() async {
    if (_downloading) return;

    final url = widget.policy.apkDownloadUrl.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      setState(() {
        _errorMessage = 'Valid HTTPS download link is not configured yet.';
        _statusMessage = null;
      });
      return;
    }

    if (!widget.apkUpdateService.supportsDirectInstall) {
      await launchUpdateDownloadUrl(context, url);
      return;
    }

    if (_downloadedPath != null) {
      await _launchInstaller(_downloadedPath!);
      return;
    }

    setState(() {
      _downloading = true;
      _receivedBytes = 0;
      _totalBytes = -1;
      _errorMessage = null;
      _statusMessage = 'Downloading SIYA SOLARONE APK...';
    });

    try {
      final path = await widget.apkUpdateService.downloadApk(
        url: url,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadedPath = path;
      });
      await _launchInstaller(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _statusMessage = null;
        _errorMessage =
            'Direct APK download failed ($e). You can try again or download via browser.';
      });
    }
  }

  Future<void> _launchInstaller(String filePath) async {
    try {
      final result = await widget.apkUpdateService.installApk(filePath);
      if (!mounted) return;
      if (result == ApkInstallLaunchResult.permissionRequired) {
        setState(() {
          _errorMessage = null;
          _statusMessage =
              'Please allow "Install unknown apps" for SIYA SOLARONE in Android Settings, then tap "Install Downloaded APK".';
        });
      } else if (result == ApkInstallLaunchResult.installerOpened) {
        setState(() {
          _errorMessage = null;
          _statusMessage =
              'APK downloaded. Complete the Android installer prompt to update.';
        });
      } else {
        await launchUpdateDownloadUrl(context, widget.policy.apkDownloadUrl);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Could not open APK installer ($e). Try downloading via browser.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.policy;
    final double? progressValue =
        (_downloading && _totalBytes > 0)
            ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
            : null;
    final String progressLabel = _totalBytes > 0
        ? '${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} (${((_receivedBytes / _totalBytes) * 100).clamp(0, 100).round()}%)'
        : '${_formatMb(_receivedBytes)} downloaded...';

    return Scaffold(
      backgroundColor: AppColors.surfaceTint,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.system_update_rounded,
                        size: 56,
                        color: AppColors.primaryDarkBlue,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Mandatory App Update Required',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDarkBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Installed: v${AppBranding.currentVersion} (Build ${AppBranding.currentVersionCode})\n'
                        'Minimum Supported: v${policy.minimumSupportedVersion} (Build ${policy.minimumVersionCode})\n'
                        'Latest: v${policy.latestVersion} (Build ${policy.latestVersionCode})',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (policy.releaseNotes.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceTint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            policy.releaseNotes.trim(),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      if (_downloading) ...[
                        const SizedBox(height: 14),
                        LinearProgressIndicator(value: progressValue),
                        const SizedBox(height: 6),
                        Text(
                          progressLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDarkBlue,
                          ),
                        ),
                      ],
                      if (_statusMessage != null && !_downloading) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryGreenLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.secondaryGreen),
                          ),
                          child: Text(
                            _statusMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDarkBlue,
                            ),
                          ),
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.dangerRed.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.dangerRed),
                          ),
                          child: Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dangerRed,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        key: const ValueKey('force_update_download_btn'),
                        onPressed: _downloading ? null : _handleUpdateTap,
                        icon: Icon(
                          _downloadedPath != null
                              ? Icons.install_mobile_rounded
                              : Icons.download_rounded,
                        ),
                        label: Text(
                          _downloading
                              ? 'Downloading APK...'
                              : _downloadedPath != null
                                  ? 'Install Downloaded APK'
                                  : 'Update Now (Download APK)',
                        ),
                      ),
                      if (widget.apkUpdateService.supportsDirectInstall) ...[
                        const SizedBox(height: 6),
                        TextButton.icon(
                          key: const ValueKey('force_update_browser_btn'),
                          onPressed: _downloading
                              ? null
                              : () => launchUpdateDownloadUrl(
                                    context,
                                    policy.apkDownloadUrl,
                                  ),
                          icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                          label: const Text('Download in Browser'),
                        ),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _downloading ? null : widget.onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Recheck Version'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OptionalUpdateBanner extends StatelessWidget {
  const OptionalUpdateBanner({
    super.key,
    required this.policy,
    required this.onDismiss,
  });

  final AppUpdatePolicy policy;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.secondaryGreenLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.secondaryGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.new_releases_outlined,
                color: AppColors.secondaryGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Update Available: v${policy.latestVersion}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDarkBlue,
                  ),
                ),
              ),
            ],
          ),
          if (policy.releaseNotes.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              policy.releaseNotes.trim(),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onDismiss,
                child: const Text('Later'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () =>
                    launchUpdateDownloadUrl(context, policy.apkDownloadUrl),
                child: const Text('Update Now'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AccountStatusGateScreen extends StatelessWidget {
  const AccountStatusGateScreen({
    super.key,
    required this.session,
    required this.onRefresh,
    required this.onSignOut,
  });

  final SessionContext session;
  final VoidCallback onRefresh;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final status = session.user.status;
    final sub = session.subscription;
    final isExpired = status == AccountStatus.expired ||
        (status.canAccessApp && (sub == null || !sub.isValidNow));

    final String title;
    final String description;
    final IconData icon;
    final Color color;

    if (status == AccountStatus.pending) {
      title = 'Account Pending Approval';
      description =
          'Your Sub Vendor registration has been received. Please wait for SIYA INFOTECH Super Admin approval before accessing your workspace.';
      icon = Icons.hourglass_top_rounded;
      color = AppColors.warningAmber;
    } else if (status == AccountStatus.suspended) {
      title = 'Account Suspended';
      description =
          'Your account has been suspended by SIYA INFOTECH. All your historical business records remain safely preserved.';
      icon = Icons.block_rounded;
      color = AppColors.dangerRed;
    } else if (status == AccountStatus.inactive ||
        status == AccountStatus.rejected) {
      title = 'Account ${status.label}';
      description =
          'Your account is currently ${status.label.toLowerCase()}. Please contact SIYA INFOTECH support to restore access.';
      icon = Icons.lock_person_rounded;
      color = AppColors.dangerRed;
    } else if (isExpired) {
      title = 'Subscription Inactive / Expired';
      description = sub != null
          ? 'Your ${sub.planName} expired on ${AppFormatters.dateDisplay(sub.expiryDate)}. Your business records are safely preserved—renew to continue.'
          : 'No active subscription plan is assigned to your account yet. Contact SIYA INFOTECH to activate a plan.';
      icon = Icons.event_busy_rounded;
      color = AppColors.warningAmber;
    } else {
      title = 'Access Restricted';
      description = 'Please contact SIYA INFOTECH support.';
      icon = Icons.info_outline_rounded;
      color = AppColors.primaryDarkBlue;
    }

    return Scaffold(
      backgroundColor: AppColors.surfaceTint,
      appBar: AppBar(
        title: const Text(AppBranding.appName),
        actions: [
          TextButton.icon(
            onPressed: onSignOut,
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
            label: const Text('Sign Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(icon, size: 54, color: color),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (session.user.statusReason.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRed.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Note: ${session.user.statusReason}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.dangerRed,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _SupportContactBox(policy: session.updatePolicy),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Refresh Account Status'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: onSignOut,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Sign Out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SupportContactBox extends StatelessWidget {
  const _SupportContactBox({required this.policy});

  final AppUpdatePolicy policy;

  @override
  Widget build(BuildContext context) {
    final hasAny = policy.supportPhone.isNotEmpty ||
        policy.supportWhatsapp.isNotEmpty ||
        policy.supportEmail.isNotEmpty;
    if (!hasAny) {
      return const Text(
        'Support: SIYA INFOTECH',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          const Text(
            'SIYA INFOTECH Support',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: AppColors.primaryDarkBlue,
            ),
          ),
          const SizedBox(height: 4),
          if (policy.supportPhone.isNotEmpty)
            Text('Phone: ${policy.supportPhone}', style: const TextStyle(fontSize: 12)),
          if (policy.supportWhatsapp.isNotEmpty)
            Text('WhatsApp: ${policy.supportWhatsapp}', style: const TextStyle(fontSize: 12)),
          if (policy.supportEmail.isNotEmpty)
            Text('Email: ${policy.supportEmail}', style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
