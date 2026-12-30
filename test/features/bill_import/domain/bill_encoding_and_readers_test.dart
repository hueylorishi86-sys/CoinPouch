import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/bill_import/domain/bill_encoding_decoder.dart';
import 'package:leakguard/features/bill_import/domain/bill_import_models.dart';
import 'package:leakguard/features/bill_import/domain/csv_table_reader.dart';
import 'package:leakguard/features/bill_import/domain/xlsx_table_reader.dart';

void main() {
  const decoder = BillEncodingDecoder();
  const csvReader = CsvTableReader();
  const xlsxReader = XlsxTableReader();

  group('IMP-01: BillEncodingDecoder auto-detection', () {
    test('detects UTF-8 with BOM and strips BOM', () {
      const sample = '交易时间,交易对方,金额(元)\r\n2026-12-01,瑞幸咖啡,¥18.50\r\n';
      final bytes = Uint8List.fromList(<int>[
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode(sample),
      ]);

      final decoded = decoder.decode(bytes, filename: 'wechat.csv');

      expect(decoded.encoding, BillTextEncoding.utf8Bom);
      expect(decoded.text.startsWith('\uFEFF'), isFalse);
      expect(decoded.text, '交易时间,交易对方,金额(元)\n2026-12-01,瑞幸咖啡,¥18.50\n');
    });

    test('detects pure UTF-8 without BOM', () {
      const sample = '交易时间,商品,金额\n2026-12-02,星巴克,32.00\n';
      final bytes = Uint8List.fromList(utf8.encode(sample));

      final decoded = decoder.decode(bytes, filename: 'bank.csv');

      expect(decoded.encoding, BillTextEncoding.utf8);
      expect(decoded.text, sample);
    });

    test('detects and decodes GBK bytes with Chinese headers cleanly', () {
      const sample = '交易时间,交易分类,交易对方,商品说明,收/支,金额\r\n2026-12-05,餐饮美食,海底捞火锅,双人套餐,支出,268.50';
      final bytes = Uint8List.fromList(gbk.encode(sample));

      final decoded = decoder.decode(bytes, filename: 'alipay_gbk.csv');

      expect(decoded.encoding, BillTextEncoding.gbk);
      expect(decoded.text, contains('餐饮美食'));
      expect(decoded.text, contains('海底捞火锅'));
      expect(decoded.text, contains('268.50'));
      expect(decoded.text, isNot(contains('\r')));
    });

    test('detects and decodes UTF-16 LE BOM and UTF-16 BE BOM', () {
      const sample = '交易日期,商户,金额\n2026-12-06,美团外卖,-45.00';
      const encoder = Utf16Encoder();
      final leBytes = encoder.encodeUtf16Le(sample, true);
      final beBytes = encoder.encodeUtf16Be(sample, true);

      final decodedLe = decoder.decode(leBytes, filename: 'utf16_le.csv');
      final decodedBe = decoder.decode(beBytes, filename: 'utf16_be.csv');

      expect(decodedLe.encoding, BillTextEncoding.utf16);
      expect(decodedLe.text, sample);
      expect(decodedBe.encoding, BillTextEncoding.utf16);
      expect(decodedBe.text, sample);
    });
  });

  group('IMP-02: Magic-byte & size guards', () {
    test('rejects unextracted ZIP archive (PK 03 04 + .zip)', () {
      final zipBytes = Uint8List.fromList(<int>[
        0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x01, 0x00,
        ...utf8.encode('wechat_bill.csv'),
      ]);

      expect(
        () => decoder.sniffFormat(zipBytes, filename: '微信支付账单.zip'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.zipArchiveNeedsExtraction,
          ),
        ),
      );
      expect(
        () => decoder.decode(zipBytes, filename: '微信支付账单.zip'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.zipArchiveNeedsExtraction,
          ),
        ),
      );
    });

    test('rejects non-XLSX PK archive even without .zip extension', () {
      final nonXlsxZip = Uint8List.fromList(<int>[
        0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00,
        ...utf8.encode('notes.txt'),
      ]);

      expect(
        () => decoder.sniffFormat(nonXlsxZip, filename: 'statement_archive'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.zipArchiveNeedsExtraction,
          ),
        ),
      );
    });

    test('rejects legacy OLE2 .xls header (D0 CF 11 E0)', () {
      final xlsBytes = Uint8List.fromList(<int>[
        0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, 0x00, 0x00,
      ]);

      expect(
        () => decoder.sniffFormat(xlsBytes, filename: 'icbc_old.xls'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.legacyXlsOrEncrypted,
          ),
        ),
      );
      expect(
        () => decoder.decode(xlsBytes, filename: 'icbc_old.xls'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.legacyXlsOrEncrypted,
          ),
        ),
      );
    });

    test('rejects empty byte input with emptyFile', () {
      expect(
        () => decoder.sniffFormat(Uint8List(0), filename: 'empty.csv'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.emptyFile,
          ),
        ),
      );
      expect(
        () => decoder.decode(Uint8List(0), filename: 'empty.csv'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.emptyFile,
          ),
        ),
      );
    });

    test('enforces maxFileSizeBytes and maxRows limits with fileTooLarge', () {
      const tinyDecoder = BillEncodingDecoder(maxFileSizeBytes: 16);
      final oversized = Uint8List.fromList(utf8.encode('12345678901234567'));
      expect(
        () => tinyDecoder.sniffFormat(oversized, filename: 'big.csv'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.fileTooLarge,
          ),
        ),
      );

      const tinyCsvReader = CsvTableReader(maxRows: 2);
      expect(
        () => tinyCsvReader.readText('a,b\n1,2\n3,4\n', filename: 'many.csv'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.fileTooLarge,
          ),
        ),
      );
    });
  });

  group('IMP-03: RFC 4180 CsvTableReader', () {
    test('handles quoted commas, embedded newlines, escaped quotes, trailing tabs, and trailing empty columns', () {
      const csv = '商户,商品,订单号,备注,\r\n'
          '"瑞幸, 拿铁","第一行\n第二行",4200001234567890\t ,"""VIP"" 专享",\r\n'
          '星巴克,美式,\'2026120199999999,普通,\r\n';

      final table = csvReader.readText(csv, filename: 'rfc4180.csv');

      expect(table.rows.length, 3);
      expect(table.rows[0], <String>['商户', '商品', '订单号', '备注', '']);
      expect(table.rows[1], <String>[
        '瑞幸, 拿铁',
        '第一行\n第二行',
        '4200001234567890',
        '"VIP" 专享',
        '',
      ]);
      expect(table.rows[2], <String>[
        '星巴克',
        '美式',
        '2026120199999999',
        '普通',
        '',
      ]);
    });

    test('auto-detects TSV when rows have tabs and no commas', () {
      const tsv = '交易日期\t摘要\t金额\n2026-12-01\t滴滴出行\t-28.50\n';

      final table = csvReader.readText(tsv, filename: 'bank.tsv');

      expect(table.rows.length, 2);
      expect(table.rows[0], <String>['交易日期', '摘要', '金额']);
      expect(table.rows[1], <String>['2026-12-01', '滴滴出行', '-28.50']);
    });
  });

  group('IMP-04: XlsxTableReader zero-float cell extraction', () {
    test('reads real XLSX workbook with Text, Int, Double(19.99), Date, DateTime, Formula cells', () {
      final excel = Excel.createExcel();
      final sheet = excel[excel.getDefaultSheet() ?? 'Sheet1'];

      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        TextCellValue('交易日期'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0),
        TextCellValue('交易时间'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0),
        TextCellValue('商户'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 0),
        TextCellValue('整数金额'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 0),
        TextCellValue('小数金额'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 0),
        TextCellValue('公式'),
      );

      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        const DateCellValue(year: 2026, month: 12, day: 15),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1),
        const DateTimeCellValue(
          year: 2026,
          month: 12,
          day: 15,
          hour: 9,
          minute: 5,
          second: 3,
        ),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 1),
        TextCellValue('Apple Services\t'),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 1),
        const IntCellValue(25),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 1),
        const DoubleCellValue(19.99),
      );
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 1),
        const FormulaCellValue('SUM(D2:E2)'),
      );

      final bytes = Uint8List.fromList(excel.encode()!);

      expect(
        decoder.sniffFormat(bytes, filename: 'statement.xlsx'),
        BillFileFormat.xlsx,
      );

      final table = xlsxReader.readBytes(bytes, filename: 'statement.xlsx');

      expect(table.encoding, BillTextEncoding.xlsxBinary);
      expect(table.rows.length, 2);
      expect(table.rows[1][0], '2026-12-15');
      expect(table.rows[1][1], '2026-12-15 09:05:03');
      expect(table.rows[1][2], 'Apple Services');
      expect(table.rows[1][3], '25');
      expect(table.rows[1][4], '19.99');
      expect(table.rows[1][5], 'SUM(D2:E2)');

      final parsedMoney = Money.parse(
        table.rows[1][4],
        currencyCode: 'USD',
        allowTruncatingZeroFraction: true,
      );
      expect(parsedMoney.amountMinor, 1999);
    });

    test('normalizes scientific notation and IEEE-754 decimal tails without floating-point money math', () {
      expect(XlsxTableReader.normalizeDecimalString('19.99'), '19.99');
      expect(XlsxTableReader.normalizeDecimalString('100.0'), '100');
      expect(XlsxTableReader.normalizeDecimalString('1.25e+3'), '1250');
      expect(XlsxTableReader.normalizeDecimalString('5e-2'), '0.05');
      expect(XlsxTableReader.normalizeDecimalString('19.990000000000002'), '19.99');
      expect(XlsxTableReader.normalizeDecimalString('35.799999999999997'), '35.8');
      expect(XlsxTableReader.normalizeDecimalString('-0.0'), '0');
    });

    test('throws corruptedSpreadsheet on invalid XLSX bytes', () {
      final badBytes = Uint8List.fromList(<int>[
        0x50, 0x4B, 0x03, 0x04, ...utf8.encode('xl/workbook.xmlCORRUPTED'),
      ]);

      expect(
        () => xlsxReader.readBytes(badBytes, filename: 'broken.xlsx'),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.corruptedSpreadsheet,
          ),
        ),
      );
    });

    test('sniffs extensionless XLSX payload and selects bill worksheet over cover sheet', () {
      final excel = Excel.createExcel();
      final coverName = excel.getDefaultSheet() ?? 'Sheet1';
      excel[coverName].updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        TextCellValue('Export Summary Cover Page'),
      );

      final billSheet = excel['账单明细'];
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        TextCellValue('交易日期'),
      );
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0),
        TextCellValue('交易对方'),
      );
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0),
        TextCellValue('金额'),
      );
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        const DateCellValue(year: 2026, month: 12, day: 20),
      );
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1),
        TextCellValue('瑞幸咖啡'),
      );
      billSheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 1),
        const DoubleCellValue(-18.5),
      );

      final bytes = Uint8List.fromList(excel.encode()!);

      expect(
        decoder.sniffFormat(bytes, filename: 'shared_temp_file_no_ext'),
        BillFileFormat.xlsx,
      );

      final table = xlsxReader.readBytes(bytes, filename: 'shared_temp_file_no_ext');
      expect(table.rows.length, 2);
      expect(table.rows[0][0], '交易日期');
      expect(table.rows[1][1], '瑞幸咖啡');
      expect(table.rows[1][2], '-18.5');
    });
  });
}
