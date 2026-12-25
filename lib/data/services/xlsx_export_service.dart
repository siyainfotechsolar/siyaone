import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Pure-Dart OpenXML (.xlsx) workbook builder using [archive] and [xml].
/// Avoids third-party `excel` package version conflicts with `image`/`pdf`.
class XlsxExportService {
  XlsxExportService._();

  static Uint8List buildWorkbook({
    required String sheetName,
    required String title,
    String subtitle = '',
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    final safeSheet = _sanitizeSheetName(sheetName);
    final archive = Archive();

    archive.addFile(_xmlFile('[Content_Types].xml', _contentTypesXml));
    archive.addFile(_xmlFile('_rels/.rels', _rootRelsXml));
    archive.addFile(_xmlFile('xl/_rels/workbook.xml.rels', _workbookRelsXml));
    archive.addFile(_xmlFile('xl/workbook.xml', _workbookXml(safeSheet)));
    archive.addFile(_xmlFile('xl/styles.xml', _stylesXml));
    archive.addFile(
      _xmlFile(
        'xl/worksheets/sheet1.xml',
        _sheetXml(
          title: title,
          subtitle: subtitle,
          headers: headers,
          rows: rows,
        ),
      ),
    );

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  static ArchiveFile _xmlFile(String path, String xmlContent) {
    final bytes = utf8.encode(xmlContent);
    return ArchiveFile(path, bytes.length, bytes);
  }

  static String _sanitizeSheetName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[:\\/?*\[\]]'), ' ').trim();
    if (cleaned.isEmpty) return 'Report';
    return cleaned.length > 31 ? cleaned.substring(0, 31) : cleaned;
  }

  static String _colRef(int colIndex) {
    var n = colIndex + 1;
    final sb = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      sb.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return sb.toString().split('').reversed.join();
  }

  static String _sheetXml({
    required String title,
    required String subtitle,
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    final b = XmlBuilder();
    b.processing('xml', 'version="1.0" encoding="UTF-8" standalone="yes"');
    b.element(
      'worksheet',
      attributes: {
        'xmlns': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
      },
      nest: () {
        b.element('sheetData', nest: () {
          var rowNum = 1;
          void writeRow(List<String> cells, {int style = 0}) {
            b.element('row', attributes: {'r': '$rowNum'}, nest: () {
              for (var c = 0; c < cells.length; c++) {
                final val = cells[c];
                final ref = '${_colRef(c)}$rowNum';
                final numVal = style == 0 && val.isNotEmpty
                    ? double.tryParse(val.replaceAll(',', ''))
                    : null;
                if (numVal != null &&
                    !val.startsWith('0') &&
                    !val.contains('-') &&
                    val.length < 14) {
                  b.element('c', attributes: {'r': ref, 's': '$style'}, nest: () {
                    b.element('v', nest: '$numVal');
                  });
                } else {
                  b.element(
                    'c',
                    attributes: {'r': ref, 't': 'inlineStr', 's': '$style'},
                    nest: () {
                      b.element('is', nest: () {
                        b.element('t', nest: val);
                      });
                    },
                  );
                }
              }
            });
            rowNum++;
          }

          writeRow([title], style: 1);
          if (subtitle.trim().isNotEmpty) {
            writeRow([subtitle.trim()], style: 0);
          }
          writeRow(const ['']);
          writeRow(headers, style: 1);
          for (final r in rows) {
            writeRow(r, style: 0);
          }
        });
      },
    );
    return b.buildDocument().toXmlString();
  }

  static String _workbookXml(String sheetName) {
    final b = XmlBuilder();
    b.processing('xml', 'version="1.0" encoding="UTF-8" standalone="yes"');
    b.element(
      'workbook',
      attributes: {
        'xmlns': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
        'xmlns:r':
            'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
      },
      nest: () {
        b.element('sheets', nest: () {
          b.element('sheet', attributes: {
            'name': sheetName,
            'sheetId': '1',
            'r:id': 'rId1',
          });
        });
      },
    );
    return b.buildDocument().toXmlString();
  }

  static const String _contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
</Types>''';

  static const String _rootRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>''';

  static const String _workbookRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>''';

  static const String _stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <fonts count="2">
    <font><sz val="11"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FF0D2B4E"/><name val="Calibri"/></font>
  </fonts>
  <fills count="2">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
  </fills>
  <borders count="1">
    <border><left/><right/><top/><bottom/><diagonal/></border>
  </borders>
  <cellStyleXfs count="1">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
  </cellStyleXfs>
  <cellXfs count="2">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
    <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0"/>
  </cellXfs>
</styleSheet>''';
}
