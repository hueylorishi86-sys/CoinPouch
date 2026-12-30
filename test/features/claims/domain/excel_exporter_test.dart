import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/claims/data/excel_exporter_impl.dart';
import 'package:leakguard/features/claims/data/export_providers.dart';
import 'package:leakguard/features/claims/domain/excel_exporter.dart';
import 'package:path/path.dart' as p;

ReimbursementProject _buildProject({
  String id = '11111111-1111-4111-8111-111111111111',
  String title = '上海出差报销单',
  String baseCurrency = 'CNY',
}) {
  final now = DateTime.utc(2026, 12, 24, 8);
  return ReimbursementProject(
    id: id,
    title: title,
    status: ProjectStatus.pending,
    baseCurrency: baseCurrency,
    deadlineAtUtc: DateTime.utc(2026, 12, 31),
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

ExpenseItem _buildExpense({
  required int index,
  String projectId = '11111111-1111-4111-8111-111111111111',
  required int amountMinor,
  required String currency,
  required int convertedAmountMinor,
  String baseCurrency = 'CNY',
  int rateMicros = 1000000,
  String merchant = '上海全季酒店',
  ExpenseCategory category = ExpenseCategory.lodging,
  String? invoiceNumber,
  String notes = '',
  DateTime? incurredAtUtc,
  DateTime? createdAtUtc,
}) {
  final incurred = incurredAtUtc ?? DateTime.utc(2026, 12, 10 + index);
  final created = createdAtUtc ?? DateTime.utc(2026, 12, 10 + index, 10, index);
  final idSuffix = index.toString().padLeft(12, '0');
  return ExpenseItem(
    id: '22222222-2222-4222-8222-$idSuffix',
    projectId: projectId,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    exchangeRate: ExchangeRate(
      fromCurrency: currency,
      toCurrency: baseCurrency,
      rateMicros: rateMicros,
    ),
    convertedAmount: Money(
      amountMinor: convertedAmountMinor,
      currencyCode: baseCurrency,
    ),
    incurredAtUtc: incurred,
    merchant: merchant,
    merchantNormalized: merchant.toLowerCase(),
    category: category,
    invoiceNumber: invoiceNumber,
    notes: notes,
    createdAtUtc: created,
    updatedAtUtc: created,
  );
}

String _readText(Sheet sheet, String ref) {
  final value = sheet.cell(CellIndex.indexByString(ref)).value;
  expect(value, isA<TextCellValue>(), reason: 'Expected TextCellValue at $ref, got $value');
  return (value! as TextCellValue).value.toString();
}

num _readNumber(Sheet sheet, String ref) {
  final value = sheet.cell(CellIndex.indexByString(ref)).value;
  return switch (value) {
    IntCellValue() => value.value,
    DoubleCellValue() => value.value,
    _ => fail('Expected numeric cell at $ref, got $value (${value.runtimeType})'),
  };
}

void main() {
  late Directory tempDir;
  const exporter = ExcelExporterImpl();

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('leakguard_excel_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('ExcelExporterImpl (XLS-01..XLS-08)', () {
    test('XLS-01: decodes cleanly with localized sheet name and 11 headers at A4:K4', () {
      final project = _buildProject(title: 'Q4 出差');
      final item = _buildExpense(
        index: 1,
        amountMinor: 10000,
        currency: 'CNY',
        convertedAmountMinor: 10000,
      );

      // Chinese workbook
      final zhBytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: project,
          items: [item],
          attachmentCountsByExpenseId: {item.id: 1},
          outputFilePath: p.join(tempDir.path, 'zh.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          config: const ExcelExportConfig(locale: 'zh_CN'),
        ),
      );
      final zhBook = Excel.decodeBytes(zhBytes);
      expect(zhBook.tables.keys, contains('报销明细'));
      expect(zhBook.tables.length, equals(1));
      final zhSheet = zhBook.tables['报销明细']!;
      final zhHeaders = [
        for (var col = 0; col < 11; col++)
          _readText(zhSheet, CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 3).cellId),
      ];
      expect(
        zhHeaders,
        equals([
          '序号',
          '消费日期',
          '费用类别',
          '商户/事由',
          '原币种',
          '原币金额',
          '汇率',
          '折算金额 (CNY)',
          '发票号码',
          '票据附件',
          '备注',
        ]),
      );

      // English workbook
      final enBytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: _buildProject(title: 'Q4 Business Trip'),
          items: [item],
          attachmentCountsByExpenseId: {item.id: 1},
          outputFilePath: p.join(tempDir.path, 'en.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          config: const ExcelExportConfig(locale: 'en_US'),
        ),
      );
      final enBook = Excel.decodeBytes(enBytes);
      expect(enBook.tables.keys, contains('Expense Details'));
      expect(enBook.tables.length, equals(1));
      final enSheet = enBook.tables['Expense Details']!;
      final enHeaders = [
        for (var col = 0; col < 11; col++)
          _readText(enSheet, CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 3).cellId),
      ];
      expect(
        enHeaders,
        equals([
          '#',
          'Date',
          'Category',
          'Merchant',
          'Currency',
          'Original Amount',
          'Exchange Rate',
          'Converted (CNY)',
          'Invoice No.',
          'Receipt Status',
          'Notes',
        ]),
      );
    });

    test('XLS-02: preserves 20-digit Chinese e-invoice number strictly as TextCellValue', () {
      const invoiceNo = '26312000000188219402';
      final project = _buildProject();
      final item = _buildExpense(
        index: 1,
        amountMinor: 92000,
        currency: 'CNY',
        convertedAmountMinor: 92000,
        invoiceNumber: invoiceNo,
      );

      final bytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: project,
          items: [item],
          attachmentCountsByExpenseId: {item.id: 1},
          outputFilePath: p.join(tempDir.path, 'invoice20.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
        ),
      );

      final sheet = Excel.decodeBytes(bytes).tables['报销明细']!;
      final cellVal = sheet.cell(CellIndex.indexByString('I5')).value;
      expect(cellVal, isA<TextCellValue>());
      expect((cellVal! as TextCellValue).value.toString(), equals(invoiceNo));
    });

    test('XLS-03: converts minor units accurately for CNY (2), USD (2), and JPY (0)', () {
      final project = _buildProject(baseCurrency: 'CNY');
      final items = <ExpenseItem>[
        _buildExpense(
          index: 1,
          amountMinor: 6850,
          currency: 'CNY',
          convertedAmountMinor: 6850,
          incurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
        _buildExpense(
          index: 2,
          amountMinor: 5,
          currency: 'USD',
          rateMicros: 7250000,
          convertedAmountMinor: 36,
          incurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _buildExpense(
          index: 3,
          amountMinor: 1500,
          currency: 'JPY',
          rateMicros: 48500,
          convertedAmountMinor: 7275,
          incurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
      ];

      final bytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: project,
          items: items,
          attachmentCountsByExpenseId: const {},
          outputFilePath: p.join(tempDir.path, 'minor_units.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
        ),
      );

      final sheet = Excel.decodeBytes(bytes).tables['报销明细']!;
      expect(_readNumber(sheet, 'F5'), equals(68.5));
      expect(_readNumber(sheet, 'F6'), equals(0.05));
      final jpyCell = sheet.cell(CellIndex.indexByString('F7')).value;
      expect(jpyCell, isA<IntCellValue>());
      expect((jpyCell! as IntCellValue).value, equals(1500));
    });

    test('XLS-04: multi-currency conversion row preserves currency, amount, rate, converted', () {
      final project = _buildProject(baseCurrency: 'CNY');
      final item = _buildExpense(
        index: 1,
        amountMinor: 2000, // $20.00
        currency: 'USD',
        rateMicros: 7250000, // 7.250000
        convertedAmountMinor: 14500, // ¥145.00
        baseCurrency: 'CNY',
      );

      final bytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: project,
          items: [item],
          attachmentCountsByExpenseId: {item.id: 1},
          outputFilePath: p.join(tempDir.path, 'fx_row.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
        ),
      );

      final sheet = Excel.decodeBytes(bytes).tables['报销明细']!;
      expect(_readText(sheet, 'E5'), equals('USD'));
      expect(_readNumber(sheet, 'F5'), equals(20.0));
      expect(_readNumber(sheet, 'G5'), equals(7.25));
      expect(_readNumber(sheet, 'H5'), equals(145.0));
    });

    test('XLS-05: writes exact SUM(H5:H7) formula at H8 and integer total for 3 rows', () async {
      final project = _buildProject(baseCurrency: 'CNY');
      final item1 = _buildExpense(
        index: 1,
        amountMinor: 10050,
        currency: 'CNY',
        convertedAmountMinor: 10050,
        incurredAtUtc: DateTime.utc(2026, 12, 1),
      );
      final item2 = _buildExpense(
        index: 2,
        amountMinor: 20025,
        currency: 'CNY',
        convertedAmountMinor: 20025,
        incurredAtUtc: DateTime.utc(2026, 12, 2),
      );
      final item3 = _buildExpense(
        index: 3,
        amountMinor: 5000,
        currency: 'CNY',
        convertedAmountMinor: 5000,
        incurredAtUtc: DateTime.utc(2026, 12, 3),
      );

      final outPath = p.join(tempDir.path, 'sum_3_rows.xlsx');
      final result = await exporter.export(
        ExcelExportRequest(
          project: project,
          // Deliberately unsorted to verify deterministic incurredAt ASC sorting.
          items: [item3, item1, item2],
          attachmentCountsByExpenseId: {item1.id: 1, item2.id: 1, item3.id: 1},
          outputFilePath: outPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          config: const ExcelExportConfig(locale: 'zh_CN'),
        ),
      );

      expect(File(outPath).existsSync(), isTrue);
      expect(result.sheetName, equals('报销明细'));
      expect(result.dataRowCount, equals(3));
      expect(result.sumCellRef, equals('H8'));
      expect(result.sumFormula, equals('SUM(H5:H7)'));
      expect(
        result.totalConverted,
        equals(Money(amountMinor: 35075, currencyCode: 'CNY')),
      );
      expect(result.fileSizeBytes, equals(File(outPath).lengthSync()));

      final sheet = Excel.decodeBytes(File(outPath).readAsBytesSync()).tables['报销明细']!;
      expect(_readText(sheet, 'B5'), equals('2026-12-01'));
      expect(_readText(sheet, 'B6'), equals('2026-12-02'));
      expect(_readText(sheet, 'B7'), equals('2026-12-03'));
      expect(_readText(sheet, 'A8'), equals('合计'));
      final sumCell = sheet.cell(CellIndex.indexByString('H8')).value;
      expect(sumCell, equals(const FormulaCellValue('SUM(H5:H7)')));
    });

    test('XLS-06: empty project writes IntCellValue(0) at H5 with null sumFormula', () async {
      final project = _buildProject(baseCurrency: 'CNY');
      final outPath = p.join(tempDir.path, 'empty.xlsx');

      final result = await exporter.export(
        ExcelExportRequest(
          project: project,
          items: const [],
          attachmentCountsByExpenseId: const {},
          outputFilePath: outPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
        ),
      );

      expect(result.dataRowCount, equals(0));
      expect(result.sumCellRef, equals('H5'));
      expect(result.sumFormula, isNull);
      expect(result.totalConverted, equals(Money.zero('CNY')));

      final sheet = Excel.decodeBytes(File(outPath).readAsBytesSync()).tables['报销明细']!;
      expect(_readText(sheet, 'A5'), equals('合计'));
      expect(sheet.cell(CellIndex.indexByString('H5')).value, equals(const IntCellValue(0)));
    });

    test('XLS-07: sanitizes spreadsheet formula injection prefixes across text cells', () {
      expect(
        ExcelExporter.sanitizeTextCell("=CMD|' /C calc'!A0"),
        equals("'=CMD|' /C calc'!A0"),
      );
      expect(ExcelExporter.sanitizeTextCell('+1+1'), equals("'+1+1"));
      expect(ExcelExporter.sanitizeTextCell('-2+3'), equals("'-2+3"));
      expect(ExcelExporter.sanitizeTextCell('@SUM(A1)'), equals("'@SUM(A1)"));
      expect(ExcelExporter.sanitizeTextCell('\t=1+1'), equals("'\t=1+1"));
      expect(ExcelExporter.sanitizeTextCell('\r+1'), equals("'\r+1"));
      expect(ExcelExporter.sanitizeTextCell('  =SUM(A1:A5)'), equals("'  =SUM(A1:A5)"));
      expect(ExcelExporter.sanitizeTextCell('蓝瓶咖啡'), equals('蓝瓶咖啡'));
      expect(ExcelExporter.sanitizeTextCell(''), equals(''));

      final project = _buildProject(title: '=HYPERLINK("http://evil")');
      final items = <ExpenseItem>[
        _buildExpense(
          index: 1,
          amountMinor: 1000,
          currency: 'CNY',
          convertedAmountMinor: 1000,
          merchant: "=CMD|' /C calc'!A0",
          notes: '+1+1',
          incurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
        _buildExpense(
          index: 2,
          amountMinor: 2000,
          currency: 'CNY',
          convertedAmountMinor: 2000,
          merchant: '-2+3',
          notes: '@SUM(A1)',
          incurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
      ];

      final bytes = exporter.buildWorkbookBytes(
        ExcelExportRequest(
          project: project,
          items: items,
          attachmentCountsByExpenseId: const {},
          outputFilePath: p.join(tempDir.path, 'sanitize.xlsx'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
        ),
      );

      final sheet = Excel.decodeBytes(bytes).tables['报销明细']!;
      expect(_readText(sheet, 'A1'), startsWith("'="));
      expect(_readText(sheet, 'D5'), equals("'=CMD|' /C calc'!A0"));
      expect(_readText(sheet, 'K5'), equals("'+1+1"));
      expect(_readText(sheet, 'D6'), equals("'-2+3"));
      expect(_readText(sheet, 'K6'), equals("'@SUM(A1)"));
    });

    test('XLS-08: renders missing vs attached receipt status in column J (zh and en)', () async {
      final project = _buildProject();
      final itemAttached = _buildExpense(
        index: 1,
        amountMinor: 5000,
        currency: 'CNY',
        convertedAmountMinor: 5000,
        incurredAtUtc: DateTime.utc(2026, 12, 1),
      );
      final itemMissing = _buildExpense(
        index: 2,
        amountMinor: 3000,
        currency: 'CNY',
        convertedAmountMinor: 3000,
        incurredAtUtc: DateTime.utc(2026, 12, 2),
      );

      final zhPath = p.join(tempDir.path, 'status_zh.xlsx');
      final zhResult = await exporter.export(
        ExcelExportRequest(
          project: project,
          items: [itemAttached, itemMissing],
          attachmentCountsByExpenseId: {itemAttached.id: 2},
          outputFilePath: zhPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          config: const ExcelExportConfig(locale: 'zh_CN'),
        ),
      );
      expect(zhResult.missingAttachmentExpenseCount, equals(1));
      final zhSheet = Excel.decodeBytes(File(zhPath).readAsBytesSync()).tables['报销明细']!;
      expect(_readText(zhSheet, 'J5'), equals('已附 (2)'));
      expect(_readText(zhSheet, 'J6'), equals('缺票'));

      final enPath = p.join(tempDir.path, 'status_en.xlsx');
      final enResult = await exporter.export(
        ExcelExportRequest(
          project: project,
          items: [itemAttached, itemMissing],
          attachmentCountsByExpenseId: {itemAttached.id: 2},
          outputFilePath: enPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          config: const ExcelExportConfig(locale: 'en_US'),
        ),
      );
      expect(enResult.missingAttachmentExpenseCount, equals(1));
      final enSheet = Excel.decodeBytes(File(enPath).readAsBytesSync()).tables['Expense Details']!;
      expect(_readText(enSheet, 'J5'), equals('Attached (2)'));
      expect(_readText(enSheet, 'J6'), equals('Missing'));
    });

    test(
      'atomic write cleans up .tmp file on write error and respects sheetNameOverride',
      () async {
        final project = _buildProject();
        final outPath = p.join(tempDir.path, 'fail_atomic.xlsx');
        final failingExporter = ExcelExporterImpl(
          writeTempFile: (tempFile, bytes) async {
            await tempFile.writeAsBytes(bytes.sublist(0, 8), flush: true);
            throw const FileSystemException('Simulated write error');
          },
        );

        await expectLater(
          failingExporter.export(
            ExcelExportRequest(
              project: project,
              items: const [],
              attachmentCountsByExpenseId: const {},
              outputFilePath: outPath,
              exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            ),
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(File(outPath).existsSync(), isFalse);
        expect(File('$outPath.tmp').existsSync(), isFalse);

        // Verify sheetNameOverride sanitizes illegal characters and clamps to <= 31 chars
        final overrideBytes = exporter.buildWorkbookBytes(
          ExcelExportRequest(
            project: project,
            items: const [],
            attachmentCountsByExpenseId: const {},
            outputFilePath: p.join(tempDir.path, 'override.xlsx'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            config: const ExcelExportConfig(
              sheetNameOverride: 'A/B:C*D?E[F]G_123456789012345678901234567890',
            ),
          ),
        );
        final book = Excel.decodeBytes(overrideBytes);
        final sheetName = book.tables.keys.single;
        expect(sheetName.length, lessThanOrEqualTo(31));
        expect(RegExp(r'[:\\/?*\[\]]').hasMatch(sheetName), isFalse);
      },
    );

    test('excelExporterProvider provides ExcelExporterImpl', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(excelExporterProvider), isA<ExcelExporterImpl>());
    });
  });
}
