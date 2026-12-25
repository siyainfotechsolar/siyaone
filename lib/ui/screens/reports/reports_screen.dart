import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/db/database_helper.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_site.dart';
import '../../../data/services/pdf_service.dart';
import '../../../data/services/xlsx_export_service.dart';
import '../pdf/pdf_preview_screen.dart';

enum SolarReportType {
  customerLedger('1. Customer Ledger'),
  sitePaymentReport('2. Site-wise Payment Report'),
  siteExpenseReport('3. Site-wise Expense Report'),
  supplierOutstanding('4. Supplier Outstanding Report'),
  siteProfitLoss('5. Site-wise Profit & Loss'),
  monthlyCollection('6. Monthly Collection Report'),
  proposalHistory('7. Proposal History'),
  invoiceHistory('8. Invoice History');

  const SolarReportType(this.title);
  final String title;
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  SolarReportType _reportType = SolarReportType.siteProfitLoss;
  List<Customer> _customers = [];
  List<CustomerSite> _sites = [];
  int? _customerId;
  int? _siteId;
  DateTime? _fromDate;
  DateTime? _toDate;

  List<String> _headers = [];
  List<List<String>> _rows = [];
  String _summaryLine = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initFiltersAndLoad();
  }

  Future<void> _initFiltersAndLoad() async {
    final db = DatabaseHelper.instance;
    final customers = await db.getCustomers();
    final sites = await db.getCustomerSites();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _sites = sites;
    });
    await _runReport();
  }

  String? get _fromIso =>
      _fromDate != null ? AppFormatters.dateIso(_fromDate!) : null;
  String? get _toIso =>
      _toDate != null ? AppFormatters.dateIso(_toDate!) : null;

  bool _inRange(String isoDate) {
    if (_fromIso != null && isoDate.compareTo(_fromIso!) < 0) return false;
    if (_toIso != null && isoDate.compareTo(_toIso!) > 0) return false;
    return true;
  }

  Future<void> _runReport() async {
    setState(() => _loading = true);
    final db = DatabaseHelper.instance;

    var headers = <String>[];
    var rows = <List<String>>[];
    var summary = '';

    switch (_reportType) {
      case SolarReportType.customerLedger:
        headers = [
          'Customer',
          'Mobile',
          'Sites',
          'Agreed / Invoiced',
          'Received',
          'Outstanding',
        ];
        final list = _customerId != null
            ? _customers.where((c) => c.id == _customerId).toList()
            : _customers;
        var grandRec = 0.0;
        var grandOut = 0.0;
        for (final c in list) {
          if (c.id == null) continue;
          final pls = await db.getSiteProfitLossSummaries(
            customerId: c.id,
            siteId: _siteId,
            fromDate: _fromIso,
            toDate: _toIso,
          );
          final agreed = pls.fold<double>(0, (s, p) => s + p.agreedAmount);
          final rec = pls.fold<double>(0, (s, p) => s + p.customerReceived);
          final out = pls.fold<double>(0, (s, p) => s + p.customerOutstanding);
          grandRec += rec;
          grandOut += out;
          rows.add([
            c.name,
            c.mobile,
            '${pls.length}',
            agreed.toStringAsFixed(0),
            rec.toStringAsFixed(0),
            out.toStringAsFixed(0),
          ]);
        }
        summary =
            'Total Received: ${AppFormatters.currencyCompact(grandRec)}  |  Outstanding: ${AppFormatters.currencyCompact(grandOut)}';
        break;

      case SolarReportType.sitePaymentReport:
        headers = ['Date', 'Customer', 'Site', 'Category', 'Mode', 'Amount'];
        final payments = await db.getSitePayments(
          customerId: _customerId,
          siteId: _siteId,
          fromDate: _fromIso,
          toDate: _toIso,
        );
        final total = payments.fold<double>(0, (s, p) => s + p.amount);
        rows = payments
            .map(
              (p) => [
                AppFormatters.dateDisplayFromIso(p.paymentDate),
                p.customerName,
                p.siteName,
                p.category,
                p.paymentMode,
                p.amount.toStringAsFixed(0),
              ],
            )
            .toList();
        summary = 'Payments Collected: ${AppFormatters.currencyCompact(total)} (${payments.length} entries)';
        break;

      case SolarReportType.siteExpenseReport:
        headers = ['Date', 'Site', 'Category', 'Party', 'Status', 'Amount', 'GST'];
        final expenses = await db.getSiteExpenses(
          siteId: _siteId,
          fromDate: _fromIso,
          toDate: _toIso,
        );
        final filtered = _customerId != null
            ? expenses.where((e) {
                final site =
                    _sites.where((s) => s.id == e.siteId).firstOrNull;
                return site?.customerId == _customerId;
              }).toList()
            : expenses;
        final total = filtered.fold<double>(0, (s, e) => s + e.amount);
        final paid = filtered
            .where((e) => e.isPaid)
            .fold<double>(0, (s, e) => s + e.amount);
        rows = filtered
            .map(
              (e) => [
                AppFormatters.dateDisplayFromIso(e.expenseDate),
                e.siteName,
                e.category,
                e.supplierOrPerson,
                e.paymentStatus,
                e.amount.toStringAsFixed(0),
                e.gstAmount.toStringAsFixed(0),
              ],
            )
            .toList();
        summary =
            'Total Expenses: ${AppFormatters.currencyCompact(total)}  |  Paid: ${AppFormatters.currencyCompact(paid)}  |  Pending: ${AppFormatters.currencyCompact(total - paid)}';
        break;

      case SolarReportType.supplierOutstanding:
        headers = [
          'Supplier',
          'Mobile',
          'Opening',
          'Purchases',
          'Paid',
          'Outstanding',
        ];
        final sups = await db.getSuppliersWithBalances();
        final totalOut =
            sups.fold<double>(0, (s, sup) => s + sup.outstandingBalance);
        rows = sups
            .map(
              (s) => [
                s.name,
                s.mobile,
                s.openingBalance.toStringAsFixed(0),
                s.totalPurchases.toStringAsFixed(0),
                s.totalPaid.toStringAsFixed(0),
                s.outstandingBalance.toStringAsFixed(0),
              ],
            )
            .toList();
        summary = 'Total Supplier Outstanding: ${AppFormatters.currencyCompact(totalOut)}';
        break;

      case SolarReportType.siteProfitLoss:
        headers = [
          'Site',
          'Customer',
          'Net Revenue',
          'Total Expenses',
          'Est. Profit',
          'Actual Profit',
          'Net Cash',
        ];
        final pls = await db.getSiteProfitLossSummaries(
          customerId: _customerId,
          siteId: _siteId,
          fromDate: _fromIso,
          toDate: _toIso,
        );
        final totEst = pls.fold<double>(0, (s, p) => s + p.estimatedProfit);
        final totAct = pls.fold<double>(0, (s, p) => s + p.actualProfit);
        final totCash = pls.fold<double>(0, (s, p) => s + p.netCashPosition);
        rows = pls
            .map(
              (p) => [
                p.siteName,
                p.customerName,
                p.netRevenue.toStringAsFixed(0),
                p.totalSiteExpenses.toStringAsFixed(0),
                p.estimatedProfit.toStringAsFixed(0),
                p.actualProfit.toStringAsFixed(0),
                p.netCashPosition.toStringAsFixed(0),
              ],
            )
            .toList();
        summary =
            'Est. Profit: ${AppFormatters.currencyCompact(totEst)}  |  Actual Profit: ${AppFormatters.currencyCompact(totAct)}  |  Net Cash: ${AppFormatters.currencyCompact(totCash)}';
        break;

      case SolarReportType.monthlyCollection:
        headers = ['Month', 'Payment Entries', 'Total Collected'];
        final payments = await db.getSitePayments(
          customerId: _customerId,
          siteId: _siteId,
          fromDate: _fromIso,
          toDate: _toIso,
        );
        final byMonth = <String, ({int count, double total})>{};
        for (final p in payments.where((x) => x.isConfirmed)) {
          final monthKey =
              p.paymentDate.length >= 7 ? p.paymentDate.substring(0, 7) : 'Unknown';
          final cur = byMonth[monthKey] ?? (count: 0, total: 0.0);
          byMonth[monthKey] = (count: cur.count + 1, total: cur.total + p.amount);
        }
        final sortedKeys = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
        var grand = 0.0;
        rows = sortedKeys.map((k) {
          final item = byMonth[k]!;
          grand += item.total;
          return [k, '${item.count}', item.total.toStringAsFixed(0)];
        }).toList();
        summary = 'Total Collection: ${AppFormatters.currencyCompact(grand)}';
        break;

      case SolarReportType.proposalHistory:
        headers = ['Proposal #', 'Date', 'Customer', 'Capacity', 'Total'];
        final props = await db.getProposals(customerId: _customerId);
        final filtered = props.where((p) {
          if (_siteId != null && p.siteId != _siteId) return false;
          return _inRange(p.proposalDate);
        }).toList();
        final grand = filtered.fold<double>(0, (s, p) => s + p.grandTotal);
        rows = filtered
            .map(
              (p) => [
                p.proposalNumber,
                AppFormatters.dateDisplayFromIso(p.proposalDate),
                p.customerName,
                '${AppFormatters.quantity(p.systemCapacityKw)} kW',
                p.grandTotal.toStringAsFixed(0),
              ],
            )
            .toList();
        summary = 'Proposals: ${filtered.length}  |  Total Value: ${AppFormatters.currencyCompact(grand)}';
        break;

      case SolarReportType.invoiceHistory:
        headers = ['Invoice #', 'Date', 'Customer', 'Status', 'Total', 'Balance'];
        final invs = await db.getInvoices(customerId: _customerId);
        final filtered = invs.where((inv) {
          if (_siteId != null && inv.siteId != _siteId) return false;
          return _inRange(inv.invoiceDate);
        }).toList();
        final grand = filtered.fold<double>(0, (s, i) => s + i.grandTotal);
        final bal = filtered.fold<double>(0, (s, i) => s + i.balanceAmount);
        rows = filtered
            .map(
              (inv) => [
                inv.invoiceNumber,
                AppFormatters.dateDisplayFromIso(inv.invoiceDate),
                inv.customerName,
                inv.paymentStatus.label,
                inv.grandTotal.toStringAsFixed(0),
                inv.balanceAmount.toStringAsFixed(0),
              ],
            )
            .toList();
        summary =
            'Invoices: ${filtered.length}  |  Total: ${AppFormatters.currencyCompact(grand)}  |  Balance: ${AppFormatters.currencyCompact(bal)}';
        break;
    }

    if (!mounted) return;
    setState(() {
      _headers = headers;
      _rows = rows;
      _summaryLine = summary;
      _loading = false;
    });
  }

  Future<void> _exportPdf() async {
    final bytes = await PdfService.instance.generateReportTablePdf(
      title: _reportType.title,
      subtitle: _summaryLine,
      headers: _headers,
      rows: _rows,
      company: widget.appState.settings,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(
          title: _reportType.title,
          fileName: '${_reportType.name}.pdf',
          pdfBytes: bytes,
          defaultWhatsAppMessage: '${_reportType.title}\n$_summaryLine',
          whatsAppButtonLabel: 'Share Report PDF',
        ),
      ),
    );
  }

  Future<void> _exportExcel() async {
    final bytes = XlsxExportService.buildWorkbook(
      sheetName: _reportType.name,
      title: '${widget.appState.settings.companyName} - ${_reportType.title}',
      subtitle: _summaryLine,
      headers: _headers,
      rows: _rows,
    );
    final fileName = '${_reportType.name}_${AppFormatters.dateIso(DateTime.now())}.xlsx';

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          text: '${_reportType.title}\n$_summaryLine',
          files: [
            XFile.fromData(
              bytes,
              mimeType:
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              name: fileName,
            ),
          ],
        ),
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        text: '${_reportType.title}\n$_summaryLine',
        files: [XFile(file.path)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & P&L'),
        actions: [
          IconButton(
            tooltip: 'Export PDF',
            onPressed: _loading ? null : _exportPdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Export Excel (.xlsx)',
            onPressed: _loading ? null : _exportExcel,
            icon: const Icon(Icons.table_view_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                DropdownButtonFormField<SolarReportType>(
                  initialValue: _reportType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Report',
                    prefixIcon: Icon(Icons.assessment_outlined),
                  ),
                  items: SolarReportType.values
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.title)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _reportType = v);
                      _runReport();
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _customerId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Customer'),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All Customers'),
                          ),
                          ..._customers.map(
                            (c) => DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _customerId = v);
                          _runReport();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: _siteId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Site'),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All Sites'),
                          ),
                          ..._sites.map(
                            (s) => DropdownMenuItem<int?>(
                              value: s.id,
                              child: Text(
                                s.siteName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _siteId = v);
                          _runReport();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _fromDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setState(() => _fromDate = picked);
                            _runReport();
                          }
                        },
                        icon: const Icon(Icons.date_range, size: 16),
                        label: Text(
                          _fromDate == null
                              ? 'From Date'
                              : AppFormatters.dateDisplay(_fromDate!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _toDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setState(() => _toDate = picked);
                            _runReport();
                          }
                        },
                        icon: const Icon(Icons.date_range, size: 16),
                        label: Text(
                          _toDate == null
                              ? 'To Date'
                              : AppFormatters.dateDisplay(_toDate!),
                        ),
                      ),
                    ),
                    if (_fromDate != null || _toDate != null)
                      IconButton(
                        tooltip: 'Clear Dates',
                        onPressed: () {
                          setState(() {
                            _fromDate = null;
                            _toDate = null;
                          });
                          _runReport();
                        },
                        icon: const Icon(Icons.clear),
                      ),
                  ],
                ),
                if (_summaryLine.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _summaryLine,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDarkBlue,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching records for selected filters.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(
                              AppColors.surfaceTint,
                            ),
                            columns: _headers
                                .map(
                                  (h) => DataColumn(
                                    label: Text(
                                      h,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryDarkBlue,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            rows: _rows
                                .map(
                                  (r) => DataRow(
                                    cells: r
                                        .map((cell) => DataCell(Text(cell)))
                                        .toList(),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
