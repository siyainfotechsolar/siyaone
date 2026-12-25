import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../app/theme.dart';
import '../../../data/services/pdf_service.dart';
import '../../widgets/whatsapp_share_dialog.dart';

class PdfPreviewScreen extends StatefulWidget {
  const PdfPreviewScreen({
    super.key,
    required this.title,
    required this.fileName,
    required this.pdfBytes,
    required this.defaultWhatsAppMessage,
    required this.whatsAppButtonLabel,
  });

  final String title;
  final String fileName;
  final Uint8List pdfBytes;
  final String defaultWhatsAppMessage;
  final String whatsAppButtonLabel;

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  File? _savedLocalFile;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ensureLocalFile();
  }

  Future<File> _ensureLocalFile() async {
    if (_savedLocalFile != null && await _savedLocalFile!.exists()) {
      return _savedLocalFile!;
    }
    final file = await PdfService.instance.savePdfLocally(
      bytes: widget.pdfBytes,
      fileName: widget.fileName,
    );
    _savedLocalFile = file;
    return file;
  }

  Future<void> _downloadPdf() async {
    setState(() => _busy = true);
    try {
      final localFile = await _ensureLocalFile();
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Save PDF Document',
        fileName: widget.fileName,
        mimeType: 'application/pdf',
        bytes: widget.pdfBytes,
      );
      if (!mounted) return;
      if (savedUri != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF saved: ${widget.fileName}'),
            backgroundColor: AppColors.secondaryGreen,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved locally in app storage: ${localFile.path}'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save PDF: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printPdf() async {
    await Printing.layoutPdf(
      name: widget.fileName,
      onLayout: (_) async => widget.pdfBytes,
    );
  }

  Future<void> _shareOnWhatsApp() async {
    setState(() => _busy = true);
    try {
      final file = await _ensureLocalFile();
      if (!mounted) return;
      await WhatsAppShareDialog.show(
        context: context,
        pdfFilePath: file.path,
        defaultMessage: widget.defaultWhatsAppMessage,
        documentTitle: widget.title,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not prepare PDF for sharing: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            onPressed: _busy ? null : _downloadPdf,
            tooltip: 'Download / Save PDF',
            icon: const Icon(Icons.download_rounded),
          ),
          IconButton(
            onPressed: _busy ? null : _printPdf,
            tooltip: 'Print PDF',
            icon: const Icon(Icons.print_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PdfPreview(
              build: (_) async => widget.pdfBytes,
              useActions: false,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: widget.fileName,
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.cardBorder)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _downloadPdf,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Save PDF'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _shareOnWhatsApp,
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(
                        widget.whatsAppButtonLabel,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
