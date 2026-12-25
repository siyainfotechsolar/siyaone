import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/constants/solar_presets.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/tax_calculator.dart';
import '../models/company_settings.dart';
import '../models/finance_models.dart';
import '../models/invoice.dart';
import '../models/proposal.dart';

class PdfService {
  PdfService._();
  static final PdfService instance = PdfService._();

  pw.Font? _regularFont;
  pw.Font? _boldFont;
  pw.Font? _italicFont;

  static final PdfColor _navy = PdfColor.fromHex('#0D2B52');
  static final PdfColor _green = PdfColor.fromHex('#1B8E3E');
  static final PdfColor _gold = PdfColor.fromHex('#F5A623');
  static final PdfColor _lightBg = PdfColor.fromHex('#F4F7FB');
  static final PdfColor _greenBg = PdfColor.fromHex('#EAF6EE');
  static final PdfColor _goldBg = PdfColor.fromHex('#FFF8EB');
  static final PdfColor _border = PdfColor.fromHex('#D5DFEC');
  static final PdfColor _muted = PdfColor.fromHex('#526071');

  static const String _solarHeroSvg = '''
<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
  <circle cx="40" cy="24" r="11" fill="#F5A623"/>
  <line x1="40" y1="5" x2="40" y2="10" stroke="#F5A623" stroke-width="2.5" stroke-linecap="round"/>
  <line x1="25" y1="10" x2="29" y2="14" stroke="#F5A623" stroke-width="2.5" stroke-linecap="round"/>
  <line x1="55" y1="10" x2="51" y2="14" stroke="#F5A623" stroke-width="2.5" stroke-linecap="round"/>
  <line x1="19" y1="24" x2="24" y2="24" stroke="#F5A623" stroke-width="2.5" stroke-linecap="round"/>
  <line x1="61" y1="24" x2="56" y2="24" stroke="#F5A623" stroke-width="2.5" stroke-linecap="round"/>
  <polygon points="18,44 62,44 70,66 10,66" fill="#1A4B8C" stroke="#FFFFFF" stroke-width="2"/>
  <line x1="28" y1="44" x2="24" y2="66" stroke="#FFFFFF" stroke-width="1.3"/>
  <line x1="40" y1="44" x2="40" y2="66" stroke="#FFFFFF" stroke-width="1.3"/>
  <line x1="52" y1="44" x2="56" y2="66" stroke="#FFFFFF" stroke-width="1.3"/>
  <line x1="14" y1="55" x2="66" y2="55" stroke="#FFFFFF" stroke-width="1.3"/>
  <rect x="14" y="70" width="52" height="5" rx="2" fill="#1B8E3E"/>
</svg>
''';

  /// Allows unit tests to inject raw TTF bytes without Flutter asset bundle.
  void setFontsForTest({
    required ByteData regular,
    required ByteData bold,
    ByteData? italic,
  }) {
    _regularFont = pw.Font.ttf(regular);
    _boldFont = pw.Font.ttf(bold);
    _italicFont = italic != null ? pw.Font.ttf(italic) : _regularFont;
  }

  Future<pw.ThemeData> _loadTheme() async {
    _regularFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    );
    _boldFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
    );
    _italicFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Italic.ttf'),
    );
    return pw.ThemeData.withFont(
      base: _regularFont!,
      bold: _boldFont!,
      italic: _italicFont!,
    );
  }

  pw.MemoryImage? _loadImageSafe(String path) {
    if (path.trim().isEmpty) return null;
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final bytes = file.readAsBytesSync();
      if (bytes.isEmpty) return null;
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  pw.MemoryImage? _defaultLogoImage;

  Future<pw.MemoryImage?> _loadLogoOrDefault(CompanySettings company) async {
    if (company.isLogoRemoved) return null;
    final custom = _loadImageSafe(company.logoPath);
    if (custom != null) return custom;
    if (_defaultLogoImage != null) return _defaultLogoImage;
    try {
      final data = await rootBundle.load('assets/icon/company_logo.jpg');
      _defaultLogoImage = pw.MemoryImage(data.buffer.asUint8List());
      return _defaultLogoImage;
    } catch (_) {
      final localFallback = File('assets/icon/company_logo.jpg');
      if (localFallback.existsSync()) {
        _defaultLogoImage = pw.MemoryImage(localFallback.readAsBytesSync());
        return _defaultLogoImage;
      }
      return null;
    }
  }

  Future<Uint8List> generateProposalPdf({
    required Proposal proposal,
    required CompanySettings company,
  }) async {
    final theme = await _loadTheme();
    final logoImage = await _loadLogoOrDefault(company);
    final signatureImage = _loadImageSafe(company.signaturePath);

    final doc = pw.Document(
      title: 'Proposal ${proposal.proposalNumber}',
      author: company.companyName,
    );

    final double discountAmount;
    final double taxableAmount;
    if (proposal.gstAllocationEnabled) {
      taxableAmount = AppFormatters.round2(
        proposal.goodsTaxable + proposal.servicesTaxable,
      );
      discountAmount = proposal.discountIsPercent
          ? AppFormatters.round2(
              proposal.subtotal * proposal.discount.clamp(0.0, 100.0) / 100.0,
            )
          : AppFormatters.round2(proposal.discount);
    } else {
      taxableAmount = AppFormatters.round2(
        proposal.grandTotal -
            proposal.roundOff -
            proposal.cgst -
            proposal.sgst -
            proposal.igst,
      );
      discountAmount = AppFormatters.round2(
        proposal.subtotal - taxableAmount,
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(26),
          theme: theme,
        ),
        header: (context) => _buildHeader(
          company: company,
          logoImage: logoImage,
          docTitle: 'SOLAR POWER SYSTEM – PRICE PROPOSAL',
          docNumberLabel: 'Proposal No',
          docNumber: proposal.proposalNumber,
          docDateLabel: 'Proposal Date',
          docDate: AppFormatters.dateDisplayFromIso(proposal.proposalDate),
          extraLabel: 'Valid Until',
          extraValue: AppFormatters.dateDisplayFromIso(proposal.validityDate),
        ),
        footer: (context) => _buildPageFooter(company, context),
        build: (context) => [
          pw.SizedBox(height: 8),
          _buildCustomerBox(
            title: 'PREPARED FOR',
            name: proposal.customerName,
            mobile: proposal.customerMobile,
            address: proposal.customerAddress,
            consumerNumber: proposal.consumerNumber,
          ),
          pw.SizedBox(height: 8),
          _buildCapacityHeroCard(proposal),
          pw.SizedBox(height: 8),
          _buildSolarSpecsSection(proposal),
          if (proposal.subsidyEnabled) ...[
            pw.SizedBox(height: 10),
            _buildSubsidySection(
              proposal: proposal,
              discountAmount: discountAmount,
            ),
            pw.SizedBox(height: 8),
            _buildFinalAfterSubsidyGreenCard(proposal),
          ],
          pw.NewPage(),
          pw.SizedBox(height: 8),
          _buildTechnicalSpecHeading(proposal),
          pw.SizedBox(height: 4),
          _buildProposalSpecTable(proposal.items),
          pw.SizedBox(height: 12),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _buildAmountWordsBox(
                      proposal.grandTotal,
                      subsidyEnabled: proposal.subsidyEnabled,
                      effectiveCostAfterSubsidy:
                          proposal.effectiveCostAfterSubsidy,
                    ),
                    pw.SizedBox(height: 8),
                    _buildProposalPaymentBox(proposal),
                    if (company.bankName.isNotEmpty ||
                        company.upiId.isNotEmpty) ...[
                      pw.SizedBox(height: 8),
                      _buildBankBox(company),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                flex: 4,
                child: _buildSummaryBox(
                  rows: [
                    _SummaryRow(
                      proposal.pricingMode == 'manual_final'
                          ? 'Total Solar System Price'
                          : 'Subtotal',
                      proposal.subtotal,
                    ),
                    if (discountAmount > 0.009)
                      _SummaryRow('Company Discount', -discountAmount),
                    if (proposal.gstEnabled) ...[
                      _SummaryRow('Taxable Value', taxableAmount),
                      if (proposal.gstAllocationEnabled) ...[
                        _SummaryRow(
                          'Goods Taxable (${AppFormatters.quantity(proposal.goodsAllocationPct)}%)',
                          proposal.goodsTaxable,
                        ),
                        _SummaryRow(
                          'Goods GST (${AppFormatters.quantity(proposal.goodsGstRate)}%)',
                          proposal.goodsGstAmount,
                        ),
                        _SummaryRow(
                          'Services Taxable (${AppFormatters.quantity(proposal.servicesAllocationPct)}%)',
                          proposal.servicesTaxable,
                        ),
                        _SummaryRow(
                          'Services GST (${AppFormatters.quantity(proposal.servicesGstRate)}%)',
                          proposal.servicesGstAmount,
                        ),
                      ],
                      if (proposal.supplyType == GstSupplyType.intraState) ...[
                        _SummaryRow(
                          proposal.gstAllocationEnabled
                              ? 'Total CGST'
                              : 'CGST (${AppFormatters.quantity(proposal.gstRate / 2)}%)',
                          proposal.cgst,
                        ),
                        _SummaryRow(
                          proposal.gstAllocationEnabled
                              ? 'Total SGST'
                              : 'SGST (${AppFormatters.quantity(proposal.gstRate / 2)}%)',
                          proposal.sgst,
                        ),
                      ] else
                        _SummaryRow(
                          proposal.gstAllocationEnabled
                              ? 'Total IGST'
                              : 'IGST (${AppFormatters.quantity(proposal.gstRate)}%)',
                          proposal.igst,
                        ),
                    ],
                    if (proposal.roundOff.abs() > 0.001)
                      _SummaryRow('Round Off', proposal.roundOff),
                  ],
                  grandTotal: proposal.grandTotal,
                  grandTotalLabel: 'FINAL SYSTEM PRICE',
                  secondaryRows: [
                    if (proposal.subsidyEnabled) ...[
                      _SummaryRow(
                        'Eligible PM Surya Ghar Subsidy',
                        -proposal.subsidyAmount,
                      ),
                      _SummaryRow(
                        'Effective Cost After Subsidy',
                        proposal.effectiveCostAfterSubsidy,
                      ),
                    ],
                    if (proposal.advanceAmount > 0) ...[
                      _SummaryRow('Advance Payment', proposal.advanceAmount),
                      _SummaryRow(
                        'Remaining Payment to Company',
                        proposal.balanceAmount,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          _buildTermsAndSignature(
            terms: proposal.termsAndConditions.isNotEmpty
                ? proposal.termsAndConditions
                : company.termsAndConditions,
            company: company,
            signatureImage: signatureImage,
            showThankYou: true,
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<Uint8List> generateInvoicePdf({
    required Invoice invoice,
    required CompanySettings company,
  }) async {
    final theme = await _loadTheme();
    final logoImage = await _loadLogoOrDefault(company);
    final signatureImage = _loadImageSafe(company.signaturePath);

    final doc = pw.Document(
      title: 'Invoice ${invoice.invoiceNumber}',
      author: company.companyName,
    );

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(26),
          theme: theme,
        ),
        header: (context) => _buildHeader(
          company: company,
          logoImage: logoImage,
          docTitle: invoice.isGstInvoice ? 'TAX INVOICE' : 'INVOICE',
          docNumberLabel: 'Invoice No',
          docNumber: invoice.invoiceNumber,
          docDateLabel: 'Invoice Date',
          docDate: AppFormatters.dateDisplayFromIso(invoice.invoiceDate),
          extraLabel: 'Status',
          extraValue: invoice.paymentStatus.label.toUpperCase(),
        ),
        footer: (context) => _buildPageFooter(company, context),
        build: (context) => [
          pw.SizedBox(height: 10),
          _buildCustomerBox(
            title: 'BILL TO',
            name: invoice.customerName,
            mobile: invoice.customerMobile,
            address: invoice.customerAddress,
            consumerNumber: invoice.consumerNumber,
            gstNumber: invoice.customerGstNumber,
          ),
          pw.SizedBox(height: 12),
          _buildInvoiceItemsTable(invoice.items),
          pw.SizedBox(height: 12),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _buildAmountWordsBox(invoice.grandTotal),
                    if (company.bankName.isNotEmpty ||
                        company.accountNumber.isNotEmpty ||
                        company.upiId.isNotEmpty) ...[
                      pw.SizedBox(height: 8),
                      _buildBankBox(company),
                    ],
                    if (invoice.notes.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 8),
                      pw.Container(
                        width: double.infinity,
                        padding: const pw.EdgeInsets.all(8),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: _border),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'NOTES',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: _navy,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              invoice.notes.trim(),
                              style: const pw.TextStyle(fontSize: 8.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                flex: 4,
                child: _buildSummaryBox(
                  rows: [
                    _SummaryRow('Subtotal', invoice.subtotal),
                    if (invoice.discount > 0.009)
                      _SummaryRow('Discount', -invoice.discount),
                    if (invoice.isGstInvoice || invoice.discount > 0.009)
                      _SummaryRow('Taxable Amount', invoice.taxableAmount),
                    if (invoice.isGstInvoice && invoice.gstPercentage > 0) ...[
                      if (invoice.supplyType == GstSupplyType.intraState) ...[
                        _SummaryRow(
                          'CGST (${AppFormatters.quantity(invoice.gstPercentage / 2)}%)',
                          invoice.cgst,
                        ),
                        _SummaryRow(
                          'SGST (${AppFormatters.quantity(invoice.gstPercentage / 2)}%)',
                          invoice.sgst,
                        ),
                      ] else
                        _SummaryRow(
                          'IGST (${AppFormatters.quantity(invoice.gstPercentage)}%)',
                          invoice.igst,
                        ),
                    ],
                    if (invoice.roundOff.abs() > 0.001)
                      _SummaryRow('Round Off', invoice.roundOff),
                  ],
                  grandTotal: invoice.grandTotal,
                  secondaryRows: [
                    _SummaryRow('Received Amount', invoice.receivedAmount),
                    _SummaryRow('Balance Due', invoice.balanceAmount),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          _buildTermsAndSignature(
            terms: company.termsAndConditions,
            company: company,
            signatureImage: signatureImage,
          ),
        ],
      ),
    );

    return doc.save();
  }

  Future<File> savePdfLocally({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final dir = await getApplicationDocumentsDirectory();
    final pdfDir = Directory(p.join(dir.path, 'pdfs'));
    await pdfDir.create(recursive: true);
    final file = File(p.join(pdfDir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  // ---------------------------------------------------------------------------
  // PDF Sub-widgets
  // ---------------------------------------------------------------------------

  pw.Widget _buildHeader({
    required CompanySettings company,
    required pw.MemoryImage? logoImage,
    required String docTitle,
    required String docNumberLabel,
    required String docNumber,
    required String docDateLabel,
    required String docDate,
    required String extraLabel,
    required String extraValue,
  }) {
    return pw.Column(
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: _navy, width: 2),
            ),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                flex: 6,
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (logoImage != null) ...[
                      pw.Container(
                        width: 56,
                        height: 56,
                        margin: const pw.EdgeInsets.only(right: 10),
                        child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                      ),
                    ],
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            company.companyName.toUpperCase(),
                            style: pw.TextStyle(
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          if (company.tagline.trim().isNotEmpty)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(top: 1.5),
                              child: pw.Text(
                                company.tagline.trim(),
                                style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _green,
                                ),
                              ),
                            ),
                          if (company.address.isNotEmpty)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(top: 2),
                              child: pw.Text(
                                company.address,
                                style: pw.TextStyle(
                                  fontSize: 8.2,
                                  color: _muted,
                                ),
                              ),
                            ),
                          pw.SizedBox(height: 2),
                          pw.Wrap(
                            spacing: 10,
                            runSpacing: 2,
                            children: [
                              if (company.mobile.trim().isNotEmpty)
                                pw.Text(
                                  'Mob: ${company.mobile.trim()}',
                                  style: pw.TextStyle(
                                    fontSize: 8.2,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              if (company.whatsappNumber.isNotEmpty)
                                pw.Text(
                                  'WhatsApp: ${company.whatsappNumber}',
                                  style: const pw.TextStyle(fontSize: 8.2),
                                ),
                              if (company.email.isNotEmpty)
                                pw.Text(
                                  'Email: ${company.email}',
                                  style: const pw.TextStyle(fontSize: 8.2),
                                ),
                            ],
                          ),
                          pw.Wrap(
                            spacing: 10,
                            runSpacing: 2,
                            children: [
                              if (company.gstNumber.isNotEmpty)
                                pw.Text(
                                  'GSTIN: ${company.gstNumber}',
                                  style: pw.TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              if (company.panNumber.isNotEmpty)
                                pw.Text(
                                  'PAN: ${company.panNumber}',
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Container(
                width: 175,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: _lightBg,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: _border),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: pw.BoxDecoration(
                        color: _green,
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        docTitle,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    _metaLine(docNumberLabel, docNumber),
                    _metaLine(docDateLabel, docDate),
                    _metaLine(extraLabel, extraValue),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _metaLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '$label:',
            style: pw.TextStyle(fontSize: 8, color: _muted),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildCustomerBox({
    required String title,
    required String name,
    required String mobile,
    required String address,
    String consumerNumber = '',
    String gstNumber = '',
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _lightBg,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _green,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                name,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: _navy,
                ),
              ),
              pw.Text(
                'Mobile: $mobile',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          if (address.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(address, style: const pw.TextStyle(fontSize: 9)),
            ),
          if (consumerNumber.isNotEmpty || gstNumber.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: pw.Wrap(
                spacing: 16,
                children: [
                  if (consumerNumber.isNotEmpty)
                    pw.Text(
                      'Consumer No: $consumerNumber',
                      style: pw.TextStyle(fontSize: 8.5, color: _muted),
                    ),
                  if (gstNumber.isNotEmpty)
                    pw.Text(
                      'Customer GSTIN: $gstNumber',
                      style: pw.TextStyle(fontSize: 8.5, color: _muted),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _buildCapacityHeroCard(Proposal p) {
    final calculatedDc = (p.panelWattage > 0 && p.panelQuantity > 0)
        ? TaxCalculator.calculateDcCapacityKw(
            panelWattage: p.panelWattage,
            panelQuantity: p.panelQuantity,
          )
        : p.systemCapacityKw;
    final dcDisplay = calculatedDc > 0 ? calculatedDc.toStringAsFixed(2) : '0.00';
    final acDisplay =
        p.inverterCapacity.trim().isNotEmpty ? p.inverterCapacity.trim() : '-';
    final panelBrand =
        p.panelBrand.trim().isEmpty ? 'Not Specified' : p.panelBrand.trim();
    final inverterBrand = p.inverterBrand.trim().isEmpty
        ? 'Not Specified'
        : p.inverterBrand.trim();
    final panelLine = (p.panelWattage > 0 && p.panelQuantity > 0)
        ? 'Panel Configuration: ${AppFormatters.quantity(p.panelWattage)} Wp × ${p.panelQuantity} Nos.'
        : 'Custom Solar Configuration';

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: _navy,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _gold, width: 1.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Container(
                width: 56,
                height: 56,
                padding: const pw.EdgeInsets.all(5),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#153969'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: _gold, width: 0.8),
                ),
                child: pw.SvgImage(svg: _solarHeroSvg),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'YOUR SOLAR POWER SYSTEM',
                      style: pw.TextStyle(
                        fontSize: 8.2,
                        fontWeight: pw.FontWeight.bold,
                        color: _gold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          '$dcDisplay kWp',
                          style: pw.TextStyle(
                            fontSize: 24,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(width: 10),
                        pw.Container(
                          margin: const pw.EdgeInsets.only(bottom: 4),
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _green,
                            borderRadius: pw.BorderRadius.circular(3),
                          ),
                          child: pw.Text(
                            '${p.systemType.toUpperCase()} SOLAR SYSTEM',
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      panelLine,
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: PdfColor.fromHex('#D6E4F7'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#153969'),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _heroMetric('Total DC Capacity', '$dcDisplay kWp'),
                    _heroMetric('Inverter AC Capacity', acDisplay),
                    _heroMetric(
                      'Panel Wattage',
                      p.panelWattage > 0
                          ? '${AppFormatters.quantity(p.panelWattage)} Wp'
                          : '-',
                    ),
                    _heroMetric('Number of Panels', '${p.panelQuantity}'),
                  ],
                ),
                pw.SizedBox(height: 5),
                pw.Divider(color: PdfColor.fromHex('#254E85'), height: 1),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _heroMetric('Solar Panel Brand', panelBrand),
                    _heroMetric('Inverter Brand', inverterBrand),
                    _heroMetric('System Type', p.systemType),
                    _heroMetric(
                      'Structure',
                      p.structureType.trim().isEmpty
                          ? '-'
                          : p.structureType.trim(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSubsidySection({
    required Proposal proposal,
    required double discountAmount,
  }) {
    final totalBeforeDiscount = AppFormatters.round2(
      proposal.grandTotal + discountAmount,
    );
    final effectiveCost = proposal.effectiveCostAfterSubsidy;

    return pw.Container(
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _green, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            color: _greenBg,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'PM SURYA GHAR – MUFT BIJLI YOJANA',
                  style: pw.TextStyle(
                    fontSize: 8.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _green,
                  ),
                ),
                pw.Text(
                  'ELIGIBLE GOVERNMENT SUBSIDY',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ],
            ),
          ),
          _subsidyRow('Total Solar System Price', totalBeforeDiscount),
          if (discountAmount > 0.009)
            _subsidyRow('Company Discount', -discountAmount),
          _subsidyRow('Final System Price', proposal.grandTotal, bold: true),
          _subsidyRow(
            'Eligible PM Surya Ghar Subsidy',
            -proposal.subsidyAmount,
            valueColor: _green,
          ),
          pw.Container(
            color: _lightBg,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'FINAL EFFECTIVE CUSTOMER COST',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.Text(
                  AppFormatters.currency(effectiveCost),
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _green,
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: pw.Text(
              SolarPresets.subsidyDisclaimer,
              style: pw.TextStyle(
                fontSize: 6.9,
                color: _muted,
                lineSpacing: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _subsidyRow(
    String label,
    double amount, {
    bool bold = false,
    PdfColor? valueColor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _border, width: 0.4),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            amount < 0
                ? '- ${AppFormatters.currency(amount.abs())}'
                : AppFormatters.currency(amount),
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: valueColor ?? _navy,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFinalAfterSubsidyGreenCard(Proposal proposal) {
    final calculatedDc = (proposal.panelWattage > 0 && proposal.panelQuantity > 0)
        ? TaxCalculator.calculateDcCapacityKw(
            panelWattage: proposal.panelWattage,
            panelQuantity: proposal.panelQuantity,
          )
        : proposal.systemCapacityKw;
    final effectiveCost = proposal.effectiveCostAfterSubsidy;

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(11),
      decoration: pw.BoxDecoration(
        color: _green,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _gold, width: 1.4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'YOUR FINAL SOLAR SYSTEM COST',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _goldBg,
                      letterSpacing: 0.6,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'AFTER ELIGIBLE PM SURYA GHAR SUBSIDY',
                    style: pw.TextStyle(
                      fontSize: 7.5,
                      color: PdfColor.fromHex('#DDF5E4'),
                    ),
                  ),
                ],
              ),
              pw.Text(
                AppFormatters.currency(effectiveCost),
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#157332'),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _heroMetric(
                  'System Capacity',
                  '${calculatedDc.toStringAsFixed(2)} kWp',
                ),
                _heroMetric(
                  'Total System Price',
                  AppFormatters.currency(proposal.grandTotal),
                ),
                _heroMetric(
                  'Govt. Subsidy',
                  AppFormatters.currency(proposal.subsidyAmount),
                ),
                _heroMetric(
                  'Effective Cost',
                  AppFormatters.currency(effectiveCost),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Note: Subsidy is generally disbursed to the eligible consumer\'s bank or loan account after DISCOM/authority approval. Customer may need to pay the full system price initially.',
            style: pw.TextStyle(
              fontSize: 6.9,
              color: PdfColor.fromHex('#EAF6EE'),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildProposalPaymentBox(Proposal proposal) {
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            color: _lightBg,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: pw.Text(
              'PAYMENT DETAILS (PAYABLE TO COMPANY)',
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
          _paymentLine(
            'Actual System Price Payable to Company',
            proposal.grandTotal,
          ),
          _paymentLine('Advance Payment', proposal.advanceAmount),
          _paymentLine(
            'Remaining Payment to Company',
            proposal.balanceAmount,
            bold: true,
          ),
        ],
      ),
    );
  }

  pw.Widget _paymentLine(String label, double amount, {bool bold = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3.8),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.4)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 7.8,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            AppFormatters.currency(amount),
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _heroMetric(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 7.5,
            color: PdfColor.fromHex('#B9CEE8'),
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildSolarSpecsSection(Proposal p) {
    final calculatedDc = (p.panelWattage > 0 && p.panelQuantity > 0)
        ? TaxCalculator.calculateDcCapacityKw(
            panelWattage: p.panelWattage,
            panelQuantity: p.panelQuantity,
          )
        : p.systemCapacityKw;
    final estGen = p.estimatedGeneration.trim().isNotEmpty
        ? p.estimatedGeneration.trim()
        : (calculatedDc > 0
            ? '~${AppFormatters.quantity(calculatedDc * 4)} Units/Day'
            : '-');

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _specCard(
            title: 'SOLAR PANEL SPECIFICATIONS',
            rows: [
              ['Panel Company', p.panelBrand.isEmpty ? '-' : p.panelBrand],
              ['Panel Model', p.panelModel.isEmpty ? '-' : p.panelModel],
              [
                'Wattage & Qty',
                '${AppFormatters.quantity(p.panelWattage)} Wp x ${p.panelQuantity} Nos',
              ],
              ['Total DC Capacity', '${calculatedDc.toStringAsFixed(2)} kWp'],
            ],
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: _specCard(
            title: 'INVERTER & SYSTEM OVERVIEW',
            rows: [
              [
                'Inverter Company',
                p.inverterBrand.isEmpty ? '-' : p.inverterBrand,
              ],
              ['Inverter Model', p.inverterModel.isEmpty ? '-' : p.inverterModel],
              [
                'Inverter AC Cap.',
                p.inverterCapacity.isEmpty ? '-' : p.inverterCapacity,
              ],
              [
                'Structure / Gen.',
                '${p.structureType.isEmpty ? '-' : p.structureType} • $estGen',
              ],
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _specCard({
    required String title,
    required List<List<String>> rows,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.7),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            color: _lightBg,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
          ...rows.map(
            (r) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: _border, width: 0.5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    r[0],
                    style: pw.TextStyle(fontSize: 7.8, color: _muted),
                  ),
                  pw.SizedBox(width: 6),
                  pw.Flexible(
                    child: pw.Text(
                      r[1],
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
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

  pw.Widget _buildTechnicalSpecHeading(Proposal p) {
    final calculatedDc = (p.panelWattage > 0 && p.panelQuantity > 0)
        ? TaxCalculator.calculateDcCapacityKw(
            panelWattage: p.panelWattage,
            panelQuantity: p.panelQuantity,
          )
        : p.systemCapacityKw;
    final capText = calculatedDc > 0
        ? '${AppFormatters.quantity(calculatedDc)} kWp'
        : (p.inverterCapacity.trim().isNotEmpty
            ? p.inverterCapacity.trim()
            : '');
    final subtitle = [
      if (capText.isNotEmpty) capText,
      '${p.systemType} Solar System',
    ].join(' ');
    return pw.Text(
      'SYSTEM DETAILS & TECHNICAL SPECIFICATIONS ($subtitle)',
      style: pw.TextStyle(
        fontSize: 9.5,
        fontWeight: pw.FontWeight.bold,
        color: _navy,
      ),
    );
  }

  pw.Widget _buildProposalSpecTable(List<ProposalItem> items) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.7),
      columnWidths: const {
        0: pw.FixedColumnWidth(26),
        1: pw.FlexColumnWidth(2.6),
        2: pw.FlexColumnWidth(1.8),
        3: pw.FlexColumnWidth(3.4),
        4: pw.FixedColumnWidth(68),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: _navy),
          children: [
            _th('Sr.', align: pw.TextAlign.center),
            _th('Component / Description'),
            _th('Company / Make (Brand)'),
            _th('Technical Specification / Standard'),
            _th('Quantity', align: pw.TextAlign.right),
          ],
        ),
        ...items.asMap().entries.map((entry) {
          final idx = entry.key + 1;
          final item = entry.value;
          // Strict rule: display ONLY the single selected brand, or "Not Specified".
          final selectedBrand = item.brandName.trim().isEmpty
              ? 'Not Specified'
              : item.brandName.trim();
          final specText =
              item.technicalDetails.isEmpty ? '-' : item.technicalDetails;
          final qtyText =
              (item.unit.trim().toLowerCase() == 'as required' ||
                      item.quantity <= 0)
                  ? 'As Required'
                  : '${AppFormatters.quantity(item.quantity)} ${item.unit}'.trim();
          return pw.TableRow(
            decoration: idx.isEven ? pw.BoxDecoration(color: _lightBg) : null,
            children: [
              _td('$idx', align: pw.TextAlign.center),
              _td(item.description, bold: true),
              _td(selectedBrand, bold: item.brandName.trim().isNotEmpty),
              _td(specText),
              _td(qtyText, align: pw.TextAlign.right, bold: true),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _buildInvoiceItemsTable(List<InvoiceItem> items) {
    final hasDiscount = items.any((e) => e.discount > 0.009);
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.7),
      columnWidths: hasDiscount
          ? const {
              0: pw.FixedColumnWidth(22),
              1: pw.FlexColumnWidth(3.6),
              2: pw.FixedColumnWidth(50),
              3: pw.FixedColumnWidth(56),
              4: pw.FixedColumnWidth(62),
              5: pw.FixedColumnWidth(48),
              6: pw.FixedColumnWidth(72),
            }
          : const {
              0: pw.FixedColumnWidth(22),
              1: pw.FlexColumnWidth(4.0),
              2: pw.FixedColumnWidth(52),
              3: pw.FixedColumnWidth(60),
              4: pw.FixedColumnWidth(68),
              5: pw.FixedColumnWidth(76),
            },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: _navy),
          children: [
            _th('#', align: pw.TextAlign.center),
            _th('Item & Specification'),
            _th('HSN/SAC', align: pw.TextAlign.center),
            _th('Qty', align: pw.TextAlign.center),
            _th('Rate', align: pw.TextAlign.right),
            if (hasDiscount) _th('Disc.', align: pw.TextAlign.right),
            _th('Amount', align: pw.TextAlign.right),
          ],
        ),
        ...items.asMap().entries.map((entry) {
          final idx = entry.key + 1;
          final item = entry.value;
          final specDetails = item.displayDetails;
          final hsnText =
              item.hsnCode.trim().isEmpty ? '-' : item.hsnCode.trim();
          final qtyText = item.unit.trim().toLowerCase() == 'as required'
              ? 'As Required'
              : '${AppFormatters.quantity(item.quantity)} ${item.unit.trim()}';
          return pw.TableRow(
            decoration: idx.isEven ? pw.BoxDecoration(color: _lightBg) : null,
            children: [
              _td('$idx', align: pw.TextAlign.center),
              pw.Padding(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      item.description,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (specDetails.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 1.5),
                        child: pw.Text(
                          specDetails,
                          style: pw.TextStyle(
                            fontSize: 7.5,
                            color: _muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _td(hsnText, align: pw.TextAlign.center),
              _td(qtyText, align: pw.TextAlign.center),
              _td(
                AppFormatters.currency(item.rate),
                align: pw.TextAlign.right,
              ),
              if (hasDiscount)
                _td(
                  item.discount > 0
                      ? AppFormatters.currency(item.discount)
                      : '-',
                  align: pw.TextAlign.right,
                ),
              _td(
                AppFormatters.currency(item.amount),
                align: pw.TextAlign.right,
                bold: true,
              ),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _th(String text, {pw.TextAlign align = pw.TextAlign.left}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            color: PdfColors.white,
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );

  pw.Widget _td(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );

  pw.Widget _buildAmountWordsBox(
    double amount, {
    bool subsidyEnabled = false,
    double effectiveCostAfterSubsidy = 0,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _greenBg,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _green, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            subsidyEnabled ? 'SYSTEM PRICE IN WORDS' : 'AMOUNT IN WORDS',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: _green,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            AppFormatters.amountInWords(amount),
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          if (subsidyEnabled) ...[
            pw.SizedBox(height: 5),
            pw.Text(
              'EFFECTIVE COST AFTER ELIGIBLE SUBSIDY IN WORDS',
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: _green,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              AppFormatters.amountInWords(effectiveCostAfterSubsidy),
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildBankBox(CompanySettings company) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'BANK & UPI DETAILS',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _navy,
            ),
          ),
          pw.SizedBox(height: 3),
          if (company.bankName.isNotEmpty)
            pw.Text(
              'Bank: ${company.bankName}',
              style: const pw.TextStyle(fontSize: 8.2),
            ),
          if (company.accountNumber.isNotEmpty)
            pw.Text(
              'A/C No: ${company.accountNumber}',
              style: const pw.TextStyle(fontSize: 8.2),
            ),
          if (company.ifscCode.isNotEmpty)
            pw.Text(
              'IFSC: ${company.ifscCode}',
              style: const pw.TextStyle(fontSize: 8.2),
            ),
          if (company.upiId.isNotEmpty)
            pw.Text(
              'UPI ID: ${company.upiId}',
              style: pw.TextStyle(
                fontSize: 8.2,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _buildSummaryBox({
    required List<_SummaryRow> rows,
    required double grandTotal,
    String grandTotalLabel = 'GRAND TOTAL',
    List<_SummaryRow> secondaryRows = const [],
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        children: [
          ...rows.map(
            (r) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4.5,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: _border, width: 0.5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(r.label, style: const pw.TextStyle(fontSize: 8.5)),
                  pw.Text(
                    AppFormatters.currency(r.amount),
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ),
            ),
          ),
          pw.Container(
            decoration: pw.BoxDecoration(
              color: _navy,
              border: pw.Border(
                top: pw.BorderSide(color: _gold, width: 1.5),
                bottom: pw.BorderSide(color: _gold, width: 1.5),
              ),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  grandTotalLabel,
                  style: pw.TextStyle(
                    color: _goldBg,
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  AppFormatters.currency(grandTotal),
                  style: pw.TextStyle(
                    color: _gold,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ...secondaryRows.map(
            (r) => pw.Container(
              color: _lightBg,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4.5,
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    r.label,
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    AppFormatters.currency(r.amount),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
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

  pw.Widget _buildTermsAndSignature({
    required String terms,
    required CompanySettings company,
    required pw.MemoryImage? signatureImage,
    bool showThankYou = false,
  }) {
    return pw.Column(
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              flex: 6,
              child: pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _border),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'TERMS & CONDITIONS',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      terms.trim().isEmpty
                          ? 'Standard terms apply.'
                          : terms.trim(),
                      style: pw.TextStyle(
                        fontSize: 7.8,
                        color: _muted,
                        lineSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 14),
            pw.Expanded(
              flex: 3,
              child: pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _border),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      'FOR ${company.companyName.toUpperCase()}',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 8.2,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    if (signatureImage != null)
                      pw.Container(
                        height: 56,
                        child: pw.Image(signatureImage, fit: pw.BoxFit.contain),
                      )
                    else
                      pw.SizedBox(height: 44),
                    pw.Divider(color: _border, height: 6),
                    pw.Text(
                      company.authorizedPersonName.isNotEmpty
                          ? 'Authorized Person: ${company.authorizedPersonName}'
                          : 'Authorized Signatory',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 7.8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (showThankYou) ...[
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.Text(
              'Thank You for Choosing ${company.companyName}!',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _green,
              ),
            ),
          ),
        ],
      ],
    );
  }

  pw.Widget _buildPageFooter(CompanySettings company, pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '${company.companyName}${company.whatsappNumber.isNotEmpty ? ' • WhatsApp: ${company.whatsappNumber}' : ''}',
            style: pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
        ],
      ),
    );
  }

  /// Generates a clean A4 Payment Receipt PDF for a Site Payment entry.
  Future<Uint8List> generatePaymentReceiptPdf({
    required SitePayment payment,
    required CompanySettings company,
    double totalAgreed = 0,
    double totalReceived = 0,
  }) async {
    final theme = await _loadTheme();
    final logoImage = await _loadLogoOrDefault(company);
    final doc = pw.Document(
      theme: theme,
      title: 'Payment Receipt #${payment.id ?? ''}',
      author: company.companyName,
    );

    final remaining =
        totalAgreed > 0 ? (totalAgreed - totalReceived) : 0.0;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        footer: (ctx) => _buildPageFooter(company, ctx),
        build: (_) => [
          _buildHeader(
            company: company,
            logoImage: logoImage,
            docTitle: 'PAYMENT RECEIPT',
            docNumberLabel: 'Receipt No.',
            docNumber: 'RCPT-${payment.id ?? 'NEW'}',
            docDateLabel: 'Payment Date',
            docDate: AppFormatters.dateDisplayFromIso(payment.paymentDate),
            extraLabel: 'Category',
            extraValue: payment.category,
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _lightBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _border),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RECEIVED WITH THANKS FROM',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _green,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  payment.customerName.isEmpty
                      ? 'Valued Customer'
                      : payment.customerName,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                if (payment.siteName.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Solar Site: ${payment.siteName}',
                    style: pw.TextStyle(fontSize: 10, color: _muted),
                  ),
                ],
                pw.SizedBox(height: 10),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Amount Received (${payment.paymentMode})',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    pw.Text(
                      AppFormatters.currency(payment.amount),
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: _green,
                      ),
                    ),
                  ],
                ),
                if (payment.transactionRef.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Ref / Cheque No.: ${payment.transactionRef}',
                    style: pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                ],
                if (payment.receivedBy.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Received By: ${payment.receivedBy}',
                    style: pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                ],
                if (payment.remarks.isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Remarks: ${payment.remarks}',
                    style: pw.TextStyle(fontSize: 9.5, color: _muted),
                  ),
                ],
              ],
            ),
          ),
          if (totalAgreed > 0) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _border),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  _metaLine('Agreed Amount', AppFormatters.currency(totalAgreed)),
                  _metaLine('Total Received', AppFormatters.currency(totalReceived)),
                  _metaLine('Balance Due', AppFormatters.currency(remaining)),
                ],
              ),
            ),
          ],
          pw.SizedBox(height: 28),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'For ${company.companyName}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.SizedBox(height: 26),
                pw.Text(
                  company.authorizedPersonName.isNotEmpty
                      ? company.authorizedPersonName
                      : 'Authorized Signatory',
                  style: pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Generates an A4 Supplier Ledger PDF (Section 14).
  Future<Uint8List> generateSupplierLedgerPdf({
    required Supplier supplier,
    required List<SupplierTransaction> transactions,
    required CompanySettings company,
  }) async {
    final headers = ['Date', 'Type', 'Site', 'Mode / Ref', 'Description', 'Amount'];
    final rows = transactions
        .map(
          (t) => [
            AppFormatters.dateDisplayFromIso(t.txnDate),
            t.isPurchase ? 'Purchase' : 'Payment',
            t.siteName.isEmpty ? '-' : t.siteName,
            [t.paymentMode, t.transactionRef]
                .where((e) => e.trim().isNotEmpty)
                .join(' / '),
            t.description,
            '${t.isPurchase ? '+' : '-'}${AppFormatters.currency(t.amount)}',
          ],
        )
        .toList();
    return generateReportTablePdf(
      title: 'Supplier Ledger: ${supplier.name}',
      subtitle:
          'Opening: ${AppFormatters.currency(supplier.openingBalance)}  |  Purchases: ${AppFormatters.currency(supplier.totalPurchases)}  |  Paid: ${AppFormatters.currency(supplier.totalPaid)}  |  Outstanding: ${AppFormatters.currency(supplier.outstandingBalance)}',
      headers: headers,
      rows: rows,
      company: company,
    );
  }

  /// Generates a clean A4 table report PDF for Section 16 Reports.
  Future<Uint8List> generateReportTablePdf({
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
    required CompanySettings company,
    bool landscape = true,
  }) async {
    final theme = await _loadTheme();
    final logoImage = await _loadLogoOrDefault(company);
    final doc = pw.Document(
      theme: theme,
      title: title,
      author: company.companyName,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat:
            landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        footer: (ctx) => _buildPageFooter(company, ctx),
        build: (_) => [
          _buildHeader(
            company: company,
            logoImage: logoImage,
            docTitle: title.toUpperCase(),
            docNumberLabel: 'Generated',
            docNumber: AppFormatters.dateDisplay(DateTime.now()),
            docDateLabel: 'Records',
            docDate: '${rows.length}',
            extraLabel: 'Company',
            extraValue: company.companyName,
          ),
          if (subtitle.trim().isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _lightBg,
                borderRadius: pw.BorderRadius.circular(4),
                border: pw.Border.all(color: _border),
              ),
              child: pw.Text(
                subtitle,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: _navy,
                ),
              ),
            ),
          ],
          pw.SizedBox(height: 10),
          if (rows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.all(20),
              child: pw.Center(
                child: pw.Text(
                  'No records found for selected filters.',
                  style: pw.TextStyle(fontSize: 10, color: _muted),
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: _border, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: _navy),
                  children: headers.map((h) => _th(h)).toList(),
                ),
                ...rows.asMap().entries.map(
                      (entry) => pw.TableRow(
                        decoration: entry.key.isEven
                            ? pw.BoxDecoration(color: _lightBg)
                            : null,
                        children: entry.value.map((cell) => _td(cell)).toList(),
                      ),
                    ),
              ],
            ),
        ],
      ),
    );
    return doc.save();
  }
}

class _SummaryRow {
  final String label;
  final double amount;
  const _SummaryRow(this.label, this.amount);
}
