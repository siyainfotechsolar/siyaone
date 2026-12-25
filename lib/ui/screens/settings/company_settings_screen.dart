import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/constants/solar_presets.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/company_settings.dart';
import '../../widgets/section_header.dart';

class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  late final TextEditingController _companyNameCtrl;
  late final TextEditingController _taglineCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _mobileCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _panCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _accountNumberCtrl;
  late final TextEditingController _ifscCtrl;
  late final TextEditingController _upiCtrl;
  late final TextEditingController _authPersonCtrl;
  late final TextEditingController _termsCtrl;

  String _logoPath = '';
  String _signaturePath = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.appState.settings;
    _companyNameCtrl = TextEditingController(text: s.companyName);
    _taglineCtrl = TextEditingController(text: s.tagline);
    _addressCtrl = TextEditingController(text: s.address);
    _mobileCtrl = TextEditingController(text: s.mobile);
    _whatsappCtrl = TextEditingController(text: s.whatsappNumber);
    _emailCtrl = TextEditingController(text: s.email);
    _gstCtrl = TextEditingController(text: s.gstNumber);
    _panCtrl = TextEditingController(text: s.panNumber);
    _bankNameCtrl = TextEditingController(text: s.bankName);
    _accountNumberCtrl = TextEditingController(text: s.accountNumber);
    _ifscCtrl = TextEditingController(text: s.ifscCode);
    _upiCtrl = TextEditingController(text: s.upiId);
    _authPersonCtrl = TextEditingController(text: s.authorizedPersonName);
    _termsCtrl = TextEditingController(
      text: s.termsAndConditions.isEmpty
          ? SolarPresets.defaultTermsAndConditions
          : s.termsAndConditions,
    );
    _logoPath = s.logoPath;
    _signaturePath = s.signaturePath;
  }

  @override
  void dispose() {
    _companyNameCtrl.dispose();
    _taglineCtrl.dispose();
    _addressCtrl.dispose();
    _mobileCtrl.dispose();
    _whatsappCtrl.dispose();
    _emailCtrl.dispose();
    _gstCtrl.dispose();
    _panCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountNumberCtrl.dispose();
    _ifscCtrl.dispose();
    _upiCtrl.dispose();
    _authPersonCtrl.dispose();
    _termsCtrl.dispose();
    super.dispose();
  }

  Future<String?> _pickAndStoreImage(String prefix) async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      maxHeight: 1000,
      imageQuality: 92,
    );
    if (picked == null) return null;

    final appDir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(appDir.path, 'company_media'));
    await mediaDir.create(recursive: true);

    final rawBytes = await File(picked.path).readAsBytes();
    final decoded = img.decodeImage(rawBytes);

    if (decoded != null) {
      // Normalize any gallery format (PNG/JPG/WebP/HEIC) to standard PNG so
      // PDF rendering preserves transparency and never fails on WebP/HEIC.
      final pngBytes = img.encodePng(decoded);
      final destPath = p.join(
        mediaDir.path,
        '${prefix}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await File(destPath).writeAsBytes(pngBytes, flush: true);
      return destPath;
    }

    final ext =
        p.extension(picked.path).isEmpty ? '.png' : p.extension(picked.path);
    final destPath = p.join(
      mediaDir.path,
      '${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(picked.path).copy(destPath);
    return destPath;
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final settings = CompanySettings(
        id: 1,
        companyName: _companyNameCtrl.text.trim(),
        tagline: _taglineCtrl.text.trim(),
        logoPath: _logoPath,
        address: _addressCtrl.text.trim(),
        mobile: _mobileCtrl.text.trim(),
        whatsappNumber: _whatsappCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        gstNumber: _gstCtrl.text.trim().toUpperCase(),
        panNumber: _panCtrl.text.trim().toUpperCase(),
        bankName: _bankNameCtrl.text.trim(),
        accountNumber: _accountNumberCtrl.text.trim(),
        ifscCode: _ifscCtrl.text.trim().toUpperCase(),
        upiId: _upiCtrl.text.trim(),
        authorizedPersonName: _authPersonCtrl.text.trim(),
        signaturePath: _signaturePath,
        termsAndConditions: _termsCtrl.text.trim(),
      );
      await DatabaseHelper.instance.saveCompanySettings(settings);
      await widget.appState.refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Company settings saved successfully.'),
          backgroundColor: AppColors.secondaryGreen,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save settings: $e'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Company Settings'),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _saveSettings,
            icon: const Icon(Icons.check, color: Colors.white),
            label: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionHeader(
              title: 'Brand Identity & Logo',
              subtitle: 'Appears on every Proposal and Invoice PDF',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _companyNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company Name *',
                        prefixIcon: Icon(Icons.business_rounded),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _taglineCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company Tagline',
                        prefixIcon: Icon(Icons.wb_sunny_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ImagePickerRow(
                      label: 'Company Logo',
                      imagePath: _logoPath,
                      defaultAssetPath: 'assets/icon/company_logo.jpg',
                      emptyIcon: Icons.wb_sunny_rounded,
                      onPick: () async {
                        final path = await _pickAndStoreImage('logo');
                        if (path != null) setState(() => _logoPath = path);
                      },
                      onClear: () => setState(
                        () => _logoPath = CompanySettings.noLogoSentinel,
                      ),
                      onResetDefault: () => setState(() => _logoPath = ''),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Contact & Tax Registration'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Business Address',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _mobileCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _whatsappCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp Number',
                        prefixIcon: Icon(Icons.chat_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _gstCtrl,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'GST Number',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _panCtrl,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'PAN Number',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Bank & UPI Payment Details'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _bankNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Bank Name',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _accountNumberCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Account Number',
                        prefixIcon: Icon(Icons.numbers_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _ifscCtrl,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'IFSC Code',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _upiCtrl,
                            decoration: const InputDecoration(
                              labelText: 'UPI ID',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Authorization & Default Terms'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _authPersonCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Authorized Person Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ImagePickerRow(
                      label: 'Stamp / Signature Image',
                      imagePath: _signaturePath,
                      emptyIcon: Icons.draw_outlined,
                      onPick: () async {
                        final path = await _pickAndStoreImage('signature');
                        if (path != null) {
                          setState(() => _signaturePath = path);
                        }
                      },
                      onClear: () => setState(() => _signaturePath = ''),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _termsCtrl,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Default Terms & Conditions',
                        alignLabelWithHint: true,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _termsCtrl.text =
                                SolarPresets.defaultTermsAndConditions;
                          });
                        },
                        child: const Text('Reset Default Terms'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _saving ? null : _saveSettings,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Saving...' : 'Save Company Settings'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ImagePickerRow extends StatelessWidget {
  const _ImagePickerRow({
    required this.label,
    required this.imagePath,
    required this.emptyIcon,
    required this.onPick,
    required this.onClear,
    this.defaultAssetPath,
    this.onResetDefault,
  });

  final String label;
  final String imagePath;
  final IconData emptyIcon;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final String? defaultAssetPath;
  final VoidCallback? onResetDefault;

  @override
  Widget build(BuildContext context) {
    final isExplicitlyRemoved = imagePath == CompanySettings.noLogoSentinel;
    final hasFile =
        !isExplicitlyRemoved && imagePath.isNotEmpty && File(imagePath).existsSync();
    final hasMissingFile =
        !isExplicitlyRemoved && imagePath.isNotEmpty && !hasFile;
    final hasDefault =
        !isExplicitlyRemoved && !hasFile && defaultAssetPath != null;

    return Row(
      children: [
        Container(
          width: 68,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: hasFile
              ? Image.file(File(imagePath), fit: BoxFit.contain)
              : (hasDefault
                  ? Image.asset(defaultAssetPath!, fit: BoxFit.cover)
                  : Icon(emptyIcon, color: AppColors.textSecondary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Text(
                hasFile
                    ? 'Custom image uploaded'
                    : (hasMissingFile
                        ? 'File missing on this phone — tap Upload again'
                        : (hasDefault
                            ? 'Default company logo'
                            : 'Not set')),
                style: TextStyle(
                  fontSize: 12,
                  color: hasMissingFile
                      ? AppColors.warningAmber
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onPick,
          child: Text((hasFile || hasDefault) ? 'Change' : 'Upload'),
        ),
        if (hasFile || hasDefault)
          IconButton(
            onPressed: onClear,
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.dangerRed),
          )
        else if (isExplicitlyRemoved && onResetDefault != null)
          TextButton(
            onPressed: onResetDefault,
            child: const Text('Default'),
          ),
      ],
    );
  }
}
