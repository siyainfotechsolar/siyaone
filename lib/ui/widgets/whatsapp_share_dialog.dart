import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../app/theme.dart';
import '../../data/services/share_service.dart';

class WhatsAppShareDialog extends StatefulWidget {
  const WhatsAppShareDialog({
    super.key,
    required this.pdfFilePath,
    required this.defaultMessage,
    required this.documentTitle,
  });

  final String pdfFilePath;
  final String defaultMessage;
  final String documentTitle;

  static Future<void> show({
    required BuildContext context,
    required String pdfFilePath,
    required String defaultMessage,
    required String documentTitle,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => WhatsAppShareDialog(
        pdfFilePath: pdfFilePath,
        defaultMessage: defaultMessage,
        documentTitle: documentTitle,
      ),
    );
  }

  @override
  State<WhatsAppShareDialog> createState() => _WhatsAppShareDialogState();
}

class _WhatsAppShareDialogState extends State<WhatsAppShareDialog> {
  late final TextEditingController _msgCtrl;
  InstalledShareTargets _targets = const InstalledShareTargets();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _msgCtrl = TextEditingController(text: widget.defaultMessage);
    _detectTargets();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectTargets() async {
    final targets = await ShareService.instance.getInstalledTargets();
    if (mounted) setState(() => _targets = targets);
  }

  Future<void> _copyMessage({bool showToast = true}) async {
    final msg = _msgCtrl.text.trim();
    if (msg.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: msg));
    if (showToast && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message copied! Long-press caption box in WhatsApp & Paste.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _share(ShareTarget target) async {
    setState(() => _sharing = true);
    try {
      final msg = _msgCtrl.text.trim();
      if (msg.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: msg));
      }
      await ShareService.instance.sharePdf(
        filePath: widget.pdfFilePath,
        message: msg,
        target: target,
        chooserTitle: 'Share ${widget.documentTitle}',
      );
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        if (msg.isNotEmpty) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Message copied! If WhatsApp shows only PDF, just Paste in Add caption.',
              ),
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open share sheet: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryGreenLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: AppColors.secondaryGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share ${widget.documentTitle}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDarkBlue,
                        ),
                      ),
                      Text(
                        'PDF Attached: ${p.basename(widget.pdfFilePath)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _msgCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'WhatsApp Message (Auto-copied on Share)',
                alignLabelWithHint: true,
                suffixIcon: IconButton(
                  tooltip: 'Copy Message',
                  icon: const Icon(Icons.copy_rounded, size: 20),
                  onPressed: () => _copyMessage(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tip: WhatsApp drops captions on PDF shares — we auto-copy this text so you can just Paste in WhatsApp, or use Send Text Only below.',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _sharing ? null : () => _share(ShareTarget.whatsapp),
              icon: const Icon(Icons.chat_rounded),
              label: Text(
                _targets.whatsapp
                    ? 'Share PDF on WhatsApp'
                    : 'Share PDF on WhatsApp (or Choose App)',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDarkBlue,
              ),
              onPressed: _sharing
                  ? null
                  : () => _share(ShareTarget.whatsappBusiness),
              icon: const Icon(Icons.storefront_rounded),
              label: Text(
                _targets.whatsappBusiness
                    ? 'Share PDF on WhatsApp Business'
                    : 'Share PDF on WhatsApp Business (or Choose App)',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing
                        ? null
                        : () => _share(ShareTarget.systemChooser),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Other Apps'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing
                        ? null
                        : () async {
                            final msg = _msgCtrl.text.trim();
                            if (msg.isEmpty) return;
                            await ShareService.instance.shareText(
                              message: msg,
                              target: _targets.whatsappBusiness &&
                                      !_targets.whatsapp
                                  ? ShareTarget.whatsappBusiness
                                  : ShareTarget.whatsapp,
                              chooserTitle: 'Send WhatsApp Message',
                            );
                          },
                    icon: const Icon(Icons.message_outlined, size: 18),
                    label: const Text('Send Text Only'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
