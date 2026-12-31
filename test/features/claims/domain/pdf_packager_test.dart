import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/claims/data/export_providers.dart';
import 'package:coinpouch/features/claims/data/image_downscaler_impl.dart';
import 'package:coinpouch/features/claims/data/pdf_packager_impl.dart';
import 'package:coinpouch/features/claims/data/pdfrx_rasterizer_impl.dart';
import 'package:coinpouch/features/claims/domain/pdf_packager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Generates a minimal valid JPEG in memory so `package:pdf`'s `MemoryImage`
/// decodes dimensions cleanly without hitting disk.
Uint8List _createSampleJpegBytes({int width = 32, int height = 24}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(240, 245, 250));
  img.drawRect(
    image,
    x1: 2,
    y1: 2,
    x2: width - 3,
    y2: height - 3,
    color: img.ColorRgb8(30, 64, 175),
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

/// Locates a real TrueType font, preferring the repo's bundled TTF assets so
/// tests run identically on Linux, macOS, and Windows (preferring CJK TTFs for
/// `PDF-05` Unicode verification).
PdfFontBundle _loadSystemFontBundle({required bool requireCjk}) {
  final candidates = requireCjk
      ? <String>[
          p.join('assets', 'fonts', 'NotoSansSC-Regular.ttf'),
          '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
          '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
          r'C:\Windows\Fonts\Deng.ttf',
          r'C:\Windows\Fonts\simhei.ttf',
          r'C:\Windows\Fonts\STXIHEI.TTF',
          r'C:\Windows\Fonts\simkai.ttf',
          r'C:\Windows\Fonts\simfang.ttf',
        ]
      : <String>[
          p.join('assets', 'fonts', 'Inter-Regular.ttf'),
          p.join('assets', 'fonts', 'NotoSansSC-Regular.ttf'),
          '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
          r'C:\Windows\Fonts\arial.ttf',
          r'C:\Windows\Fonts\simhei.ttf',
          r'C:\Windows\Fonts\Deng.ttf',
        ];
  final boldCandidates = requireCjk
      ? <String>[
          p.join('assets', 'fonts', 'NotoSansSC-Regular.ttf'),
          r'C:\Windows\Fonts\Dengb.ttf',
          r'C:\Windows\Fonts\simhei.ttf',
          r'C:\Windows\Fonts\Deng.ttf',
        ]
      : <String>[
          p.join('assets', 'fonts', 'Inter-Bold.ttf'),
          p.join('assets', 'fonts', 'Inter-Regular.ttf'),
          p.join('assets', 'fonts', 'NotoSansSC-Regular.ttf'),
          '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
          r'C:\Windows\Fonts\arialbd.ttf',
          r'C:\Windows\Fonts\arial.ttf',
          r'C:\Windows\Fonts\simhei.ttf',
        ];

  Uint8List? regularBytes;
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      regularBytes = file.readAsBytesSync();
      break;
    }
  }
  Uint8List? boldBytes;
  for (final path in boldCandidates) {
    final file = File(path);
    if (file.existsSync()) {
      boldBytes = file.readAsBytesSync();
      break;
    }
  }

  if (regularBytes == null) {
    fail('No suitable TTF font found on host machine (requireCjk=$requireCjk).');
  }
  return PdfFontBundle(
    regularTtfBytes: regularBytes,
    boldTtfBytes: boldBytes ?? regularBytes,
  );
}

final class _FakeImageDownscaler implements ImageDownscaler {
  _FakeImageDownscaler({
    required this.sampleJpegBytes,
    this.artificialDelay = Duration.zero,
    this.eventLog,
  });

  final Uint8List sampleJpegBytes;
  final Duration artificialDelay;
  final List<String>? eventLog;

  int inFlight = 0;
  int maxObservedConcurrency = 0;
  int callCount = 0;
  final List<int> observedMaxLongEdgePx = <int>[];
  final List<String> processedPaths = <String>[];

  @override
  Future<DownscaledImage> downscaleToJpeg({
    required String absoluteFilePath,
    required int maxLongEdgePx,
    required int jpegQuality,
  }) async {
    inFlight++;
    if (inFlight > maxObservedConcurrency) {
      maxObservedConcurrency = inFlight;
    }
    callCount++;
    observedMaxLongEdgePx.add(maxLongEdgePx);
    processedPaths.add(absoluteFilePath);
    eventLog?.add('img:${p.basename(absoluteFilePath)}');
    try {
      if (artificialDelay > Duration.zero) {
        await Future<void>.delayed(artificialDelay);
      }
      return DownscaledImage(
        jpegBytes: sampleJpegBytes,
        widthPx: 32,
        heightPx: 24,
      );
    } finally {
      inFlight--;
    }
  }
}

final class _FakePdfPageRasterizer implements PdfPageRasterizer {
  _FakePdfPageRasterizer({
    required this.sampleJpegBytes,
    required this.pageCountByPath,
    this.artificialDelay = Duration.zero,
    this.eventLog,
  });

  final Uint8List sampleJpegBytes;
  final Map<String, int> pageCountByPath;
  final Duration artificialDelay;
  final List<String>? eventLog;

  int inFlight = 0;
  int maxObservedConcurrency = 0;
  int getPageCountCalls = 0;
  int rasterizeCallCount = 0;

  @override
  Future<int> getPageCount(String absolutePdfPath) async {
    getPageCountCalls++;
    return pageCountByPath[absolutePdfPath] ?? 1;
  }

  @override
  Future<DownscaledImage> rasterizePageToJpeg({
    required String absolutePdfPath,
    required int pageIndexZeroBased,
    required int dpi,
    required int jpegQuality,
  }) async {
    inFlight++;
    if (inFlight > maxObservedConcurrency) {
      maxObservedConcurrency = inFlight;
    }
    rasterizeCallCount++;
    eventLog?.add('pdf:${p.basename(absolutePdfPath)}#$pageIndexZeroBased');
    try {
      if (artificialDelay > Duration.zero) {
        await Future<void>.delayed(artificialDelay);
      }
      return DownscaledImage(
        jpegBytes: sampleJpegBytes,
        widthPx: 32,
        heightPx: 24,
      );
    } finally {
      inFlight--;
    }
  }
}

ReimbursementProject _buildProject({
  String id = '11111111-1111-4111-8111-111111111111',
  String title = 'Q4 Business Trip',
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
  int amountMinor = 12850,
  String currency = 'CNY',
  int? convertedMinor,
  String baseCurrency = 'CNY',
  int rateMicros = 1000000,
  String merchant = 'Acme Hotel',
  ExpenseCategory category = ExpenseCategory.lodging,
  String? invoiceNumber,
  DateTime? incurredAtUtc,
}) {
  final day = 1 + (index % 25);
  final created = DateTime.utc(2026, 12, day, 10, index % 60);
  final amount = Money(amountMinor: amountMinor, currencyCode: currency);
  final rate = ExchangeRate(
    fromCurrency: currency,
    toCurrency: baseCurrency,
    rateMicros: rateMicros,
  );
  final converted = Money(
    amountMinor: convertedMinor ?? amountMinor,
    currencyCode: baseCurrency,
  );
  final idSuffix = index.toString().padLeft(12, '0');
  return ExpenseItem(
    id: '22222222-2222-4222-8222-$idSuffix',
    projectId: projectId,
    amount: amount,
    exchangeRate: rate,
    convertedAmount: converted,
    incurredAtUtc: incurredAtUtc ?? DateTime.utc(2026, 12, day),
    merchant: merchant,
    merchantNormalized: merchant.toLowerCase(),
    category: category,
    invoiceNumber: invoiceNumber,
    createdAtUtc: created,
    updatedAtUtc: created,
  );
}

AttachmentFile _buildAttachment({
  required int index,
  required String expenseId,
  required AttachmentFileType fileType,
  required String filename,
  int fileSizeBytes = 1024,
  int pageCount = 1,
  int sortOrder = 0,
}) {
  final idSuffix = index.toString().padLeft(12, '0');
  return AttachmentFile(
    id: '33333333-3333-4333-8333-$idSuffix',
    expenseId: expenseId,
    fileType: fileType,
    mimeType: fileType == AttachmentFileType.pdf ? 'application/pdf' : 'image/jpeg',
    localRelPath: 'vault/2026/12/$filename',
    originalFilename: filename,
    sha256Hash: List<String>.filled(64, 'a').join(),
    fileSizeBytes: fileSizeBytes,
    pageCount: pageCount,
    sortOrder: sortOrder,
    createdAtUtc: DateTime.utc(2026, 12, 24, 9, index % 60),
  );
}

void main() {
  late Directory tempDir;
  late Uint8List sampleJpeg;
  late PdfFontBundle asciiFonts;
  late PdfFontBundle cjkFonts;

  setUpAll(() {
    sampleJpeg = _createSampleJpegBytes();
    asciiFonts = _loadSystemFontBundle(requireCjk: false);
    cjkFonts = _loadSystemFontBundle(requireCjk: true);
  });

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('coinpouch_pdf_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  String createDummyFile(String name, {int sizeBytes = 64}) {
    final path = p.join(tempDir.path, name);
    File(path).writeAsBytesSync(Uint8List(sizeBytes));
    return path;
  }

  group('PdfPackagerImpl (PDF-01..PDF-10)', () {
    test('PDF-01: basic 1-up export produces valid PDF header and exact page counts', () async {
      final project = _buildProject();
      final exp1 = _buildExpense(index: 1, merchant: 'Grand Hotel', amountMinor: 92000);
      final exp2 = _buildExpense(index: 2, merchant: 'City Taxi', amountMinor: 5830);
      final imgPath = createDummyFile('receipt_1.jpg');
      final att1 = _buildAttachment(
        index: 1,
        expenseId: exp1.id,
        fileType: AttachmentFileType.image,
        filename: 'receipt_1.jpg',
      );

      final outPath = p.join(tempDir.path, 'basic_1up.pdf');
      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: const {},
        ),
      );

      final result = await packager.package(
        PdfExportRequest(
          project: project,
          items: [exp1, exp2],
          attachmentsByExpenseId: {
            exp1.id: [att1],
          },
          resolvedPathsByAttachmentId: {att1.id: imgPath},
          outputFilePath: outPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          fontBundle: asciiFonts,
          config: const PdfExportConfig(
            layout: PdfImageLayout.onePerPage,
            locale: 'en_US',
          ),
        ),
      );

      final outFile = File(outPath);
      expect(outFile.existsSync(), isTrue);
      final bytes = outFile.readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(5)), equals('%PDF-'));
      expect(result.outputFilePath, equals(outPath));
      expect(result.coverPages, equals(1));
      expect(result.attachmentPages, equals(1));
      expect(result.totalPages, equals(2));
      expect(result.missingAttachmentExpenseCount, equals(1));
      expect(result.fileSizeBytes, equals(bytes.length));
      expect(result.warnings, isEmpty);
    });

    test('PDF-02: 2-up image layout page boundaries for 1, 2, 3, and 4 images', () async {
      final expectedAttachmentPages = <int, int>{1: 1, 2: 1, 3: 2, 4: 2};

      for (final entry in expectedAttachmentPages.entries) {
        final imageCount = entry.key;
        final expectedPages = entry.value;
        final project = _buildProject();
        final expense = _buildExpense(index: 1);
        final attachments = <AttachmentFile>[];
        final paths = <String, String>{};

        for (var i = 0; i < imageCount; i++) {
          final filePath = createDummyFile('img_${imageCount}_$i.jpg');
          final att = _buildAttachment(
            index: i + 1,
            expenseId: expense.id,
            fileType: AttachmentFileType.image,
            filename: 'img_${imageCount}_$i.jpg',
            sortOrder: i,
          );
          attachments.add(att);
          paths[att.id] = filePath;
        }

        final packager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: const {},
          ),
        );
        final outPath = p.join(tempDir.path, 'two_up_$imageCount.pdf');
        final result = await packager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {expense.id: attachments},
            resolvedPathsByAttachmentId: paths,
            outputFilePath: outPath,
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(
              layout: PdfImageLayout.twoPerPage,
              locale: 'en_US',
            ),
          ),
        );

        expect(
          result.attachmentPages,
          equals(expectedPages),
          reason: 'Expected $expectedPages attachment pages for $imageCount images in 2-up mode',
        );
        expect(result.totalPages, equals(result.coverPages + expectedPages));
      }
    });

    test(
      'PDF-03: mixed 2-up order [img1, pdf(2p), img2, img3] flushes partial image page before PDF',
      () async {
        final project = _buildProject();
        final exp1 = _buildExpense(
          index: 1,
          incurredAtUtc: DateTime.utc(2026, 12, 1),
          merchant: 'Expense 1',
        );
        final exp2 = _buildExpense(
          index: 2,
          incurredAtUtc: DateTime.utc(2026, 12, 2),
          merchant: 'Expense 2',
        );
        final exp3 = _buildExpense(
          index: 3,
          incurredAtUtc: DateTime.utc(2026, 12, 3),
          merchant: 'Expense 3',
        );
        final exp4 = _buildExpense(
          index: 4,
          incurredAtUtc: DateTime.utc(2026, 12, 4),
          merchant: 'Expense 4',
        );

        final pImg1 = createDummyFile('img1.jpg');
        final pPdf = createDummyFile('invoice.pdf');
        final pImg2 = createDummyFile('img2.jpg');
        final pImg3 = createDummyFile('img3.jpg');

        final a1 = _buildAttachment(
          index: 1,
          expenseId: exp1.id,
          fileType: AttachmentFileType.image,
          filename: 'img1.jpg',
        );
        final a2 = _buildAttachment(
          index: 2,
          expenseId: exp2.id,
          fileType: AttachmentFileType.pdf,
          filename: 'invoice.pdf',
          pageCount: 2,
        );
        final a3 = _buildAttachment(
          index: 3,
          expenseId: exp3.id,
          fileType: AttachmentFileType.image,
          filename: 'img2.jpg',
        );
        final a4 = _buildAttachment(
          index: 4,
          expenseId: exp4.id,
          fileType: AttachmentFileType.image,
          filename: 'img3.jpg',
        );

        final eventLog = <String>[];
        final packager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(
            sampleJpegBytes: sampleJpeg,
            eventLog: eventLog,
          ),
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: {pPdf: 2},
            eventLog: eventLog,
          ),
        );

        final outPath = p.join(tempDir.path, 'mixed_2up.pdf');
        final result = await packager.package(
          PdfExportRequest(
            project: project,
            // Pass out-of-order to also confirm cover-date sorting applies to attachment sequence.
            items: [exp3, exp1, exp4, exp2],
            attachmentsByExpenseId: {
              exp1.id: [a1],
              exp2.id: [a2],
              exp3.id: [a3],
              exp4.id: [a4],
            },
            resolvedPathsByAttachmentId: {
              a1.id: pImg1,
              a2.id: pPdf,
              a3.id: pImg2,
              a4.id: pImg3,
            },
            outputFilePath: outPath,
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(
              layout: PdfImageLayout.twoPerPage,
              locale: 'en_US',
            ),
          ),
        );

        expect(result.coverPages, equals(1));
        // img1 flushed alone (1) + pdf (2) + img2&img3 paired (1) = 4 attachment pages
        expect(result.attachmentPages, equals(4));
        expect(result.totalPages, equals(5));
        expect(
          eventLog,
          equals([
            'img:img1.jpg',
            'pdf:invoice.pdf#0',
            'pdf:invoice.pdf#1',
            'img:img2.jpg',
            'img:img3.jpg',
          ]),
        );
      },
    );

    test('PDF-04: cover table auto-paginates cleanly across 35 expense rows', () async {
      final project = _buildProject(title: 'Annual Conference Expenses');
      final items = List<ExpenseItem>.generate(
        35,
        (i) => _buildExpense(
          index: i + 1,
          amountMinor: (i + 1) * 1500,
          merchant: 'Vendor Merchant Number ${i + 1}',
          invoiceNumber: '2631200000018821${(1000 + i)}',
        ),
      );

      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: const {},
        ),
      );

      final outPath = p.join(tempDir.path, 'cover_35_rows.pdf');
      final result = await packager.package(
        PdfExportRequest(
          project: project,
          items: items,
          attachmentsByExpenseId: const {},
          resolvedPathsByAttachmentId: const {},
          outputFilePath: outPath,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          fontBundle: asciiFonts,
          config: const PdfExportConfig(locale: 'en_US'),
        ),
      );

      expect(result.coverPages, greaterThanOrEqualTo(2));
      expect(result.attachmentPages, equals(0));
      expect(result.totalPages, equals(result.coverPages));
      expect(result.missingAttachmentExpenseCount, equals(35));
      expect(File(outPath).existsSync(), isTrue);
    });

    test(
      'PDF-05: CJK Chinese rendering succeeds with real TTF bundle without Unicode error',
      () async {
        final project = _buildProject(title: '2026年12月上海出差报销单');
        final items = <ExpenseItem>[
          _buildExpense(
            index: 1,
            amountMinor: 92000,
            merchant: '上海全季虹桥酒店管理有限公司',
            category: ExpenseCategory.lodging,
            invoiceNumber: '26312000000188219402',
          ),
          _buildExpense(
            index: 2,
            amountMinor: 12680,
            merchant: '滴滴出行科技有限公司',
            category: ExpenseCategory.transport,
          ),
        ];

        final imgPath = createDummyFile('cn_invoice.jpg');
        final att = _buildAttachment(
          index: 1,
          expenseId: items.first.id,
          fileType: AttachmentFileType.image,
          filename: '上海住宿电子发票.jpg',
        );

        final packager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: const {},
          ),
        );

        final outPath = p.join(tempDir.path, 'cjk_export.pdf');
        final printedLogs = <String>[];
        final result = await runZoned(
          () => packager.package(
            PdfExportRequest(
              project: project,
              items: items,
              attachmentsByExpenseId: {
                items.first.id: [att],
              },
              resolvedPathsByAttachmentId: {att.id: imgPath},
              outputFilePath: outPath,
              exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
              fontBundle: cjkFonts,
              config: const PdfExportConfig(
                layout: PdfImageLayout.twoPerPage,
                locale: 'zh_CN',
              ),
            ),
          ),
          zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) {
              printedLogs.add(line);
            },
          ),
        );

        final bytes = File(outPath).readAsBytesSync();
        expect(String.fromCharCodes(bytes.take(5)), equals('%PDF-'));
        expect(result.coverPages, equals(1));
        expect(result.attachmentPages, equals(1));
        expect(result.totalPages, equals(2));
        expect(
          printedLogs.where(
            (line) => line.contains('Helvetica') || line.contains('Unable to find a font'),
          ),
          isEmpty,
          reason: 'Unexpected PDF font warning logs: $printedLogs',
        );
      },
    );

    test(
      'PDF-06: strict serial concurrency == 1 across 20 images and exact long-edge caps',
      () async {
        final project = _buildProject();
        final expense = _buildExpense(index: 1);
        final attachments = <AttachmentFile>[];
        final paths = <String, String>{};
        for (var i = 0; i < 20; i++) {
          final filePath = createDummyFile('serial_$i.jpg');
          final att = _buildAttachment(
            index: i + 1,
            expenseId: expense.id,
            fileType: AttachmentFileType.image,
            filename: 'serial_$i.jpg',
            sortOrder: i,
          );
          attachments.add(att);
          paths[att.id] = filePath;
        }

        // Verify 1-up mode (maxLongEdgePx <= 1754)
        final oneUpDownscaler = _FakeImageDownscaler(
          sampleJpegBytes: sampleJpeg,
          artificialDelay: const Duration(milliseconds: 2),
        );
        final oneUpPackager = PdfPackagerImpl(
          imageDownscaler: oneUpDownscaler,
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: const {},
          ),
        );
        await oneUpPackager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {expense.id: attachments},
            resolvedPathsByAttachmentId: paths,
            outputFilePath: p.join(tempDir.path, 'serial_1up.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(
              layout: PdfImageLayout.onePerPage,
              locale: 'en_US',
            ),
          ),
        );
        expect(oneUpDownscaler.callCount, equals(20));
        expect(oneUpDownscaler.maxObservedConcurrency, equals(1));
        expect(oneUpDownscaler.observedMaxLongEdgePx, everyElement(lessThanOrEqualTo(1754)));

        // Verify 2-up mode (maxLongEdgePx <= 1240)
        final twoUpDownscaler = _FakeImageDownscaler(
          sampleJpegBytes: sampleJpeg,
          artificialDelay: const Duration(milliseconds: 2),
        );
        final twoUpPackager = PdfPackagerImpl(
          imageDownscaler: twoUpDownscaler,
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: const {},
          ),
        );
        await twoUpPackager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {expense.id: attachments},
            resolvedPathsByAttachmentId: paths,
            outputFilePath: p.join(tempDir.path, 'serial_2up.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(
              layout: PdfImageLayout.twoPerPage,
              locale: 'en_US',
            ),
          ),
        );
        expect(twoUpDownscaler.callCount, equals(20));
        expect(twoUpDownscaler.maxObservedConcurrency, equals(1));
        expect(twoUpDownscaler.observedMaxLongEdgePx, everyElement(lessThanOrEqualTo(1240)));

        // Verify strict serial concurrency == 1 across multi-page PDF rasterization as well
        final pdfPath = createDummyFile('serial_multi.pdf');
        final pdfAtt = _buildAttachment(
          index: 99,
          expenseId: expense.id,
          fileType: AttachmentFileType.pdf,
          filename: 'serial_multi.pdf',
          pageCount: 5,
        );
        final serialRasterizer = _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: {pdfPath: 5},
          artificialDelay: const Duration(milliseconds: 2),
        );
        final pdfSerialPackager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
          pdfRasterizer: serialRasterizer,
        );
        await pdfSerialPackager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {
              expense.id: [pdfAtt],
            },
            resolvedPathsByAttachmentId: {pdfAtt.id: pdfPath},
            outputFilePath: p.join(tempDir.path, 'serial_pdf.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(locale: 'en_US'),
          ),
        );
        expect(serialRasterizer.rasterizeCallCount, equals(5));
        expect(serialRasterizer.maxObservedConcurrency, equals(1));
      },
    );

    test('PDF-07: missing file policy insertPlaceholderPage vs failFast', () async {
      final project = _buildProject();
      final expense = _buildExpense(index: 1, merchant: 'Missing Receipt Vendor');
      final att = _buildAttachment(
        index: 1,
        expenseId: expense.id,
        fileType: AttachmentFileType.image,
        filename: 'gone.jpg',
      );
      final missingPath = p.join(tempDir.path, 'does_not_exist.jpg');

      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: const {},
        ),
      );

      // 1. insertPlaceholderPage succeeds with warning and 1 placeholder page
      final placeholderOut = p.join(tempDir.path, 'placeholder.pdf');
      final placeholderResult = await packager.package(
        PdfExportRequest(
          project: project,
          items: [expense],
          attachmentsByExpenseId: {
            expense.id: [att],
          },
          resolvedPathsByAttachmentId: {att.id: missingPath},
          outputFilePath: placeholderOut,
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          fontBundle: asciiFonts,
          config: const PdfExportConfig(
            missingFilePolicy: MissingFilePolicy.insertPlaceholderPage,
            locale: 'en_US',
          ),
        ),
      );

      expect(File(placeholderOut).existsSync(), isTrue);
      expect(placeholderResult.warnings, isNotEmpty);
      expect(placeholderResult.coverPages, equals(1));
      expect(placeholderResult.attachmentPages, equals(1));
      expect(placeholderResult.totalPages, equals(2));

      // 2. failFast throws attachmentReadFailed
      final failFastOut = p.join(tempDir.path, 'fail_fast.pdf');
      await expectLater(
        packager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {
              expense.id: [att],
            },
            resolvedPathsByAttachmentId: {att.id: missingPath},
            outputFilePath: failFastOut,
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(
              missingFilePolicy: MissingFilePolicy.failFast,
              locale: 'en_US',
            ),
          ),
        ),
        throwsA(
          isA<PdfExportException>().having(
            (e) => e.code,
            'code',
            PdfExportErrorCode.attachmentReadFailed,
          ),
        ),
      );
      expect(File(failFastOut).existsSync(), isFalse);
    });

    test(
      'PDF-08: page limit exceeded pre-check aborts before rasterizing a 250-page PDF',
      () async {
        final project = _buildProject();
        final expense = _buildExpense(index: 1);
        final hugePdfPath = createDummyFile('huge.pdf');
        final att = _buildAttachment(
          index: 1,
          expenseId: expense.id,
          fileType: AttachmentFileType.pdf,
          filename: 'huge.pdf',
          pageCount: 250,
        );

        final fakeRasterizer = _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: {hugePdfPath: 250},
        );
        final packager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
          pdfRasterizer: fakeRasterizer,
        );

        final outPath = p.join(tempDir.path, 'too_many_pages.pdf');
        await expectLater(
          packager.package(
            PdfExportRequest(
              project: project,
              items: [expense],
              attachmentsByExpenseId: {
                expense.id: [att],
              },
              resolvedPathsByAttachmentId: {att.id: hugePdfPath},
              outputFilePath: outPath,
              exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
              fontBundle: asciiFonts,
              config: const PdfExportConfig(
                maxTotalPages: 200,
                locale: 'en_US',
              ),
            ),
          ),
          throwsA(
            isA<PdfExportException>().having(
              (e) => e.code,
              'code',
              PdfExportErrorCode.pageLimitExceeded,
            ),
          ),
        );

        expect(fakeRasterizer.getPageCountCalls, equals(1));
        expect(fakeRasterizer.rasterizeCallCount, equals(0));
        expect(File(outPath).existsSync(), isFalse);
      },
    );

    test('PDF-09: atomic temp write failure leaves no target file and cleans up .tmp', () async {
      final project = _buildProject();
      final expense = _buildExpense(index: 1);
      final outPath = p.join(tempDir.path, 'atomic_fail.pdf');
      final tmpPath = '$outPath.tmp';

      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: const {},
        ),
        writeTempFile: (tempFile, bytes) async {
          await tempFile.writeAsBytes(bytes.sublist(0, 16), flush: true);
          throw const FileSystemException('Simulated disk full');
        },
      );

      await expectLater(
        packager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: const {},
            resolvedPathsByAttachmentId: const {},
            outputFilePath: outPath,
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(locale: 'en_US'),
          ),
        ),
        throwsA(
          isA<PdfExportException>().having(
            (e) => e.code,
            'code',
            PdfExportErrorCode.diskWriteFailed,
          ),
        ),
      );

      expect(File(outPath).existsSync(), isFalse);
      expect(File(tmpPath).existsSync(), isFalse);
    });

    test('PDF-10: progress callbacks advance monotonically through all stages', () async {
      final project = _buildProject();
      final exp1 = _buildExpense(index: 1, incurredAtUtc: DateTime.utc(2026, 12, 1));
      final exp2 = _buildExpense(index: 2, incurredAtUtc: DateTime.utc(2026, 12, 2));

      final imgPath = createDummyFile('p_img.jpg');
      final pdfPath = createDummyFile('p_doc.pdf');
      final att1 = _buildAttachment(
        index: 1,
        expenseId: exp1.id,
        fileType: AttachmentFileType.image,
        filename: 'p_img.jpg',
      );
      final att2 = _buildAttachment(
        index: 2,
        expenseId: exp2.id,
        fileType: AttachmentFileType.pdf,
        filename: 'p_doc.pdf',
        pageCount: 2,
      );

      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: {pdfPath: 2},
        ),
      );

      final events = <PdfExportProgress>[];
      await packager.package(
        PdfExportRequest(
          project: project,
          items: [exp1, exp2],
          attachmentsByExpenseId: {
            exp1.id: [att1],
            exp2.id: [att2],
          },
          resolvedPathsByAttachmentId: {
            att1.id: imgPath,
            att2.id: pdfPath,
          },
          outputFilePath: p.join(tempDir.path, 'progress.pdf'),
          exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
          fontBundle: asciiFonts,
          config: const PdfExportConfig(locale: 'en_US'),
        ),
        onProgress: events.add,
      );

      expect(events, isNotEmpty);
      expect(events.first.stage, equals(PdfExportStage.coverPage));
      expect(events.last.stage, equals(PdfExportStage.done));
      expect(events.last.completedUnits, equals(events.last.totalUnits));

      final seenStages = events.map((e) => e.stage).toSet();
      expect(
        seenStages,
        containsAll([
          PdfExportStage.coverPage,
          PdfExportStage.processingAttachment,
          PdfExportStage.writingFile,
          PdfExportStage.done,
        ]),
      );

      var prevStageOrder = 0;
      var prevCompleted = 0;
      final expectedTotal = events.first.totalUnits;
      expect(expectedTotal, greaterThan(0));

      for (final e in events) {
        expect(e.totalUnits, equals(expectedTotal));
        expect(e.completedUnits, greaterThanOrEqualTo(prevCompleted));
        expect(e.completedUnits, lessThanOrEqualTo(e.totalUnits));
        expect(e.stage.index, greaterThanOrEqualTo(prevStageOrder));
        prevCompleted = e.completedUnits;
        prevStageOrder = e.stage.index;
      }
    });

    test('validates empty project, missing font bytes, and maxInputFileBytes', () async {
      final project = _buildProject();
      final packager = PdfPackagerImpl(
        imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
        pdfRasterizer: _FakePdfPageRasterizer(
          sampleJpegBytes: sampleJpeg,
          pageCountByPath: const {},
        ),
      );

      await expectLater(
        packager.package(
          PdfExportRequest(
            project: project,
            items: const [],
            attachmentsByExpenseId: const {},
            resolvedPathsByAttachmentId: const {},
            outputFilePath: p.join(tempDir.path, 'empty.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
          ),
        ),
        throwsA(
          isA<PdfExportException>().having((e) => e.code, 'code', PdfExportErrorCode.emptyProject),
        ),
      );

      final expense = _buildExpense(index: 1);
      await expectLater(
        packager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: const {},
            resolvedPathsByAttachmentId: const {},
            outputFilePath: p.join(tempDir.path, 'nofont.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: PdfFontBundle(
              regularTtfBytes: Uint8List(0),
              boldTtfBytes: Uint8List(0),
            ),
          ),
        ),
        throwsA(
          isA<PdfExportException>().having(
            (e) => e.code,
            'code',
            PdfExportErrorCode.missingFontAsset,
          ),
        ),
      );

      final bigPath = createDummyFile('big.jpg', sizeBytes: 2048);
      final bigAtt = _buildAttachment(
        index: 1,
        expenseId: expense.id,
        fileType: AttachmentFileType.image,
        filename: 'big.jpg',
        fileSizeBytes: 2048,
      );
      await expectLater(
        packager.package(
          PdfExportRequest(
            project: project,
            items: [expense],
            attachmentsByExpenseId: {
              expense.id: [bigAtt],
            },
            resolvedPathsByAttachmentId: {bigAtt.id: bigPath},
            outputFilePath: p.join(tempDir.path, 'oversize.pdf'),
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(maxInputFileBytes: 1024),
          ),
        ),
        throwsA(
          isA<PdfExportException>().having(
            (e) => e.code,
            'code',
            PdfExportErrorCode.fileSizeLimitExceeded,
          ),
        ),
      );
    });
  });

  group('ImageDownscalerImpl & Export Providers', () {
    test(
      'ImageDownscalerImpl resizes oversized image within maxLongEdgePx and outputs JPEG',
      () async {
        final large = img.Image(width: 2400, height: 1200);
        img.fill(large, color: img.ColorRgb8(255, 255, 255));
        final pngPath = p.join(tempDir.path, 'large_receipt.png');
        File(pngPath).writeAsBytesSync(img.encodePng(large));

        const downscaler = ImageDownscalerImpl();
        final result = await downscaler.downscaleToJpeg(
          absoluteFilePath: pngPath,
          maxLongEdgePx: 1240,
          jpegQuality: 82,
        );

        expect(result.widthPx, equals(1240));
        expect(result.heightPx, equals(620));
        expect(result.jpegBytes.length, greaterThan(2));
        // JPEG SOI marker: 0xFF 0xD8
        expect(result.jpegBytes[0], equals(0xFF));
        expect(result.jpegBytes[1], equals(0xD8));
      },
    );

    test(
      'PdfrxRasterizerImpl.getPageCount reads exact page count from real generated PDF',
      () async {
        final project = _buildProject(title: 'Multi Page Sample');
        final items = List<ExpenseItem>.generate(35, (i) => _buildExpense(index: i + 1));
        final outPath = p.join(tempDir.path, 'real_multipage.pdf');
        final packager = PdfPackagerImpl(
          imageDownscaler: _FakeImageDownscaler(sampleJpegBytes: sampleJpeg),
          pdfRasterizer: _FakePdfPageRasterizer(
            sampleJpegBytes: sampleJpeg,
            pageCountByPath: const {},
          ),
        );
        final generated = await packager.package(
          PdfExportRequest(
            project: project,
            items: items,
            attachmentsByExpenseId: const {},
            resolvedPathsByAttachmentId: const {},
            outputFilePath: outPath,
            exportedAtUtc: DateTime.utc(2026, 12, 24, 12),
            fontBundle: asciiFonts,
            config: const PdfExportConfig(locale: 'en_US'),
          ),
        );

        const rasterizer = PdfrxRasterizerImpl();
        final countedPages = await rasterizer.getPageCount(outPath);
        expect(countedPages, equals(generated.totalPages));
        expect(countedPages, greaterThanOrEqualTo(2));
      },
    );

    test('pdfPackagerProvider provides PdfPackagerImpl', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(pdfPackagerProvider), isA<PdfPackagerImpl>());
    });
  });
}
