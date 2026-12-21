import 'dart:convert';
import 'dart:typed_data';

/// The MIME type of an Excel (.xlsx) file.
const xlsxMimeType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// How a cell looks. Each value is a cell format in the workbook's styles
/// (see [XlsxWriter]); the order must match `_stylesXml`.
enum XlsxStyle {
  /// Plain text.
  normal,

  /// Large bold text: the report's title.
  title,

  /// Bold text.
  bold,

  /// Bold, centred, wrapped, on a light blue band with borders: a table
  /// header.
  header,

  /// Bordered: a table cell.
  cell,

  /// Bordered and centred: a short table cell, e.g. a mark.
  cellCentred,

  /// Bordered, centred and red: an absence.
  absent,

  /// Bordered percentage with one decimal, e.g. "92.6%".
  percent,

  /// Grey italic text: a note.
  note,

  /// Bold on a grey band: a section's heading.
  section,

  /// Bold percentage with one decimal.
  percentBold,

  /// Bordered, centred and amber: a late arrival.
  late,

  /// Bordered red bold percentage: attendance below the 80% mark.
  percentLow,

  /// Red bold text: a warning.
  warning,
}

/// One cell: text, a number, or nothing.
class XlsxCell {
  const XlsxCell.text(String this.text, [this.style = XlsxStyle.normal])
    : number = null;

  const XlsxCell.number(num this.number, [this.style = XlsxStyle.normal])
    : text = null;

  const XlsxCell.empty([this.style = XlsxStyle.normal])
    : text = null,
      number = null;

  final String? text;
  final num? number;
  final XlsxStyle style;
}

/// One worksheet: rows of cells from the top-left, and column widths in
/// characters (the first is column A).
class XlsxSheet {
  XlsxSheet({
    required String name,
    required this.rows,
    this.columnWidths = const [],
  }) : name = _sheetName(name);

  /// The tab's name: at most 31 characters, without `[ ] : * ? / \`.
  final String name;
  final List<List<XlsxCell>> rows;
  final List<double> columnWidths;

  static String _sheetName(String name) {
    final clean = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    final named = clean.isEmpty ? 'Sheet' : clean;
    return named.length > 31 ? named.substring(0, 31) : named;
  }
}

/// Writes a small .xlsx workbook (Office Open XML), with no packages: the
/// XML parts of the format, in an uncompressed ZIP file. Enough for
/// reports of text, numbers, a few cell styles and column widths; Excel,
/// Google Sheets and LibreOffice open it.
abstract final class XlsxWriter {
  /// The .xlsx file's bytes for [sheets] (at least one).
  static Uint8List build(List<XlsxSheet> sheets, {DateTime? modified}) {
    if (sheets.isEmpty) {
      throw ArgumentError.value(sheets, 'sheets', 'Give at least one sheet.');
    }
    final files = <String, String>{
      '[Content_Types].xml': _contentTypes(sheets.length),
      '_rels/.rels': _rootRels,
      'xl/workbook.xml': _workbook(sheets),
      'xl/_rels/workbook.xml.rels': _workbookRels(sheets.length),
      'xl/styles.xml': _stylesXml,
      for (final (i, sheet) in sheets.indexed)
        'xl/worksheets/sheet${i + 1}.xml': _sheetXml(sheet),
    };
    return ZipWriter.store({
      for (final MapEntry(:key, :value) in files.entries)
        key: utf8.encode(value),
    }, modified: modified ?? DateTime.now());
  }

  /// The column letters of [index] (0 → A, 25 → Z, 26 → AA).
  static String columnName(int index) {
    var name = '';
    for (var n = index + 1; n > 0; n = (n - 1) ~/ 26) {
      name = '${String.fromCharCode(65 + (n - 1) % 26)}$name';
    }
    return name;
  }

  /// [text] safe inside XML: markup characters escaped and characters XML
  /// does not allow removed.
  static String escape(String text) {
    final out = StringBuffer();
    for (final rune in text.runes) {
      switch (rune) {
        case 0x26:
          out.write('&amp;');
        case 0x3C:
          out.write('&lt;');
        case 0x3E:
          out.write('&gt;');
        case 0x22:
          out.write('&quot;');
        case 0x09 || 0x0A || 0x0D:
          out.writeCharCode(rune);
        case < 0x20 || 0xFFFE || 0xFFFF:
          break;
        default:
          out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  static const _header =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
  static const _mainNs =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const _relNs =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const _pkgRelNs =
      'http://schemas.openxmlformats.org/package/2006/relationships';

  static String _contentTypes(int sheetCount) {
    final out = StringBuffer(_header)
      ..write(
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>',
      );
    for (var i = 1; i <= sheetCount; i++) {
      out.write(
        '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
    }
    out.write('</Types>');
    return out.toString();
  }

  static const _rootRels =
      '$_header<Relationships xmlns="$_pkgRelNs">'
      '<Relationship Id="rId1" Type="$_relNs/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static String _workbook(List<XlsxSheet> sheets) {
    final out = StringBuffer(_header)
      ..write('<workbook xmlns="$_mainNs" xmlns:r="$_relNs"><sheets>');
    for (final (i, sheet) in sheets.indexed) {
      out.write(
        '<sheet name="${escape(sheet.name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
      );
    }
    out.write('</sheets></workbook>');
    return out.toString();
  }

  static String _workbookRels(int sheetCount) {
    final out = StringBuffer(_header)
      ..write('<Relationships xmlns="$_pkgRelNs">');
    for (var i = 1; i <= sheetCount; i++) {
      out.write(
        '<Relationship Id="rId$i" Type="$_relNs/worksheet" Target="worksheets/sheet$i.xml"/>',
      );
    }
    out.write(
      '<Relationship Id="rId${sheetCount + 1}" Type="$_relNs/styles" Target="styles.xml"/>'
      '</Relationships>',
    );
    return out.toString();
  }

  // Fonts: 0 normal, 1 bold, 2 title, 3 red, 4 grey italic, 5 bold 12 pt,
  // 6 amber. Fills: 0 and 1 are required by Excel; 2 light blue, 3 grey.
  // Borders: 0 none, 1 thin. Number format 164: one-decimal percentage.
  // The cell formats (cellXfs) follow the order of [XlsxStyle].
  static const _stylesXml =
      '$_header<styleSheet xmlns="$_mainNs">'
      '<numFmts count="1"><numFmt numFmtId="164" formatCode="0.0%"/></numFmts>'
      '<fonts count="7">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="16"/><color rgb="FF0B3D91"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFC00000"/><name val="Calibri"/></font>'
      '<font><i/><sz val="10"/><color rgb="FF595959"/><name val="Calibri"/></font>'
      '<font><b/><sz val="12"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFB36B00"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="4">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFDCE6F1"/><bgColor indexed="64"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFEDEDED"/><bgColor indexed="64"/></patternFill></fill>'
      '</fills>'
      '<borders count="2">'
      '<border><left/><right/><top/><bottom/><diagonal/></border>'
      '<border><left style="thin"><color rgb="FFBFBFBF"/></left><right style="thin"><color rgb="FFBFBFBF"/></right>'
      '<top style="thin"><color rgb="FFBFBFBF"/></top><bottom style="thin"><color rgb="FFBFBFBF"/></bottom><diagonal/></border>'
      '</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="14">'
      // normal
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      // title
      '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      // bold
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      // header
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center" vertical="center" wrapText="1"/></xf>'
      // cell
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1"/>'
      // cellCentred
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center"/></xf>'
      // absent
      '<xf numFmtId="0" fontId="3" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center"/></xf>'
      // percent
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center"/></xf>'
      // note
      '<xf numFmtId="0" fontId="4" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      // section
      '<xf numFmtId="0" fontId="5" fillId="3" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
      // percentBold
      '<xf numFmtId="164" fontId="1" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1">'
      '<alignment horizontal="left"/></xf>'
      // late
      '<xf numFmtId="0" fontId="6" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center"/></xf>'
      // percentLow
      '<xf numFmtId="164" fontId="3" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1" applyAlignment="1">'
      '<alignment horizontal="center"/></xf>'
      // warning
      '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';

  static String _sheetXml(XlsxSheet sheet) {
    final out = StringBuffer(_header)
      ..write('<worksheet xmlns="$_mainNs" xmlns:r="$_relNs">')
      // Printing fits the sheet to the page's width.
      ..write('<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>')
      ..write('<sheetViews><sheetView workbookViewId="0"/></sheetViews>')
      ..write('<sheetFormatPr defaultRowHeight="15"/>');
    if (sheet.columnWidths.isNotEmpty) {
      out.write('<cols>');
      for (final (i, width) in sheet.columnWidths.indexed) {
        out.write(
          '<col min="${i + 1}" max="${i + 1}" width="$width" customWidth="1"/>',
        );
      }
      out.write('</cols>');
    }
    out.write('<sheetData>');
    for (final (r, row) in sheet.rows.indexed) {
      if (row.isEmpty) continue;
      out.write('<row r="${r + 1}">');
      for (final (c, cell) in row.indexed) {
        final ref = '${columnName(c)}${r + 1}';
        final style = cell.style.index;
        final styleAttr = style == 0 ? '' : ' s="$style"';
        if (cell.text case final text?) {
          out.write(
            '<c r="$ref"$styleAttr t="inlineStr"><is><t xml:space="preserve">'
            '${escape(text)}</t></is></c>',
          );
        } else if (cell.number case final number?) {
          out.write('<c r="$ref"$styleAttr><v>$number</v></c>');
        } else if (style != 0) {
          out.write('<c r="$ref"$styleAttr/>');
        }
      }
      out.write('</row>');
    }
    out.write(
      '</sheetData>'
      '<pageMargins left="0.5" right="0.5" top="0.75" bottom="0.75" header="0.3" footer="0.3"/>'
      '<pageSetup orientation="landscape" fitToWidth="1" fitToHeight="0"/>'
      '</worksheet>',
    );
    return out.toString();
  }
}

/// Writes ZIP files with stored (uncompressed) entries, which is all an
/// .xlsx needs.
abstract final class ZipWriter {
  /// A ZIP file holding [files], by path, in the given order.
  static Uint8List store(Map<String, List<int>> files, {DateTime? modified}) {
    final when = modified ?? DateTime(1980);
    final dosTime = (when.hour << 11) | (when.minute << 5) | (when.second ~/ 2);
    final dosDate =
        ((when.year.clamp(1980, 2107) - 1980) << 9) |
        (when.month << 5) |
        when.day;

    final body = BytesBuilder(copy: false);
    final directory = BytesBuilder(copy: false);
    for (final MapEntry(key: path, value: data) in files.entries) {
      final name = utf8.encode(path);
      final crc = crc32(data);
      final offset = body.length;

      body
        ..add(_uint32(0x04034b50))
        ..add(_uint16(20)) // version needed: 2.0
        ..add(_uint16(0x0800)) // flags: names are UTF-8
        ..add(_uint16(0)) // method: stored
        ..add(_uint16(dosTime))
        ..add(_uint16(dosDate))
        ..add(_uint32(crc))
        ..add(_uint32(data.length))
        ..add(_uint32(data.length))
        ..add(_uint16(name.length))
        ..add(_uint16(0)) // extra field length
        ..add(name)
        ..add(data);

      directory
        ..add(_uint32(0x02014b50))
        ..add(_uint16(20)) // made by
        ..add(_uint16(20)) // version needed
        ..add(_uint16(0x0800))
        ..add(_uint16(0))
        ..add(_uint16(dosTime))
        ..add(_uint16(dosDate))
        ..add(_uint32(crc))
        ..add(_uint32(data.length))
        ..add(_uint32(data.length))
        ..add(_uint16(name.length))
        ..add(_uint16(0)) // extra
        ..add(_uint16(0)) // comment
        ..add(_uint16(0)) // disk number
        ..add(_uint16(0)) // internal attributes
        ..add(_uint32(0)) // external attributes
        ..add(_uint32(offset))
        ..add(name);
    }

    final directoryOffset = body.length;
    final directoryBytes = directory.takeBytes();
    body
      ..add(directoryBytes)
      ..add(_uint32(0x06054b50))
      ..add(_uint16(0)) // this disk
      ..add(_uint16(0)) // disk with the directory
      ..add(_uint16(files.length))
      ..add(_uint16(files.length))
      ..add(_uint32(directoryBytes.length))
      ..add(_uint32(directoryOffset))
      ..add(_uint16(0)); // comment length
    return body.takeBytes();
  }

  /// The CRC-32 (IEEE) of [data], as ZIP uses.
  static int crc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (final byte in data) {
      crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >>> 8);
    }
    return crc ^ 0xFFFFFFFF;
  }

  static final List<int> _crcTable = List.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    }
    return c;
  }, growable: false);

  static Uint8List _uint16(int value) =>
      Uint8List(2)..buffer.asByteData().setUint16(0, value, Endian.little);

  static Uint8List _uint32(int value) =>
      Uint8List(4)
        ..buffer.asByteData().setUint32(0, value & 0xFFFFFFFF, Endian.little);
}
