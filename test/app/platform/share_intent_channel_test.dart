import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/app/platform/share_intent_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SharedAttachmentFile classification', () {
    test('detects images and PDFs with full backward compatibility', () {
      const jpg = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_receipt.jpg',
        mimeType: 'image/jpeg',
        originalName: 'receipt.jpg',
      );
      expect(jpg.isImage, isTrue);
      expect(jpg.isPdf, isFalse);
      expect(jpg.isCsv, isFalse);
      expect(jpg.isXlsx, isFalse);
      expect(jpg.isZipArchive, isFalse);
      expect(jpg.isBillFile, isFalse);

      const pdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_invoice.pdf',
        mimeType: 'application/pdf',
        originalName: 'dzfp_2026.pdf',
      );
      expect(pdf.isPdf, isTrue);
      expect(pdf.isImage, isFalse);
      expect(pdf.isBillFile, isFalse);

      const pdfByExtension = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_file.PDF',
        mimeType: 'application/octet-stream',
        originalName: 'invoice.PDF',
      );
      expect(pdfByExtension.isPdf, isTrue);
      expect(pdfByExtension.isBillFile, isFalse);
    });

    test('detects CSV bill statements by MIME (including charset params) and extension', () {
      const alipayGbkCsv = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_alipay_record.csv',
        mimeType: 'text/csv; charset=gbk',
        originalName: 'alipay_record_20261228.csv',
      );
      expect(alipayGbkCsv.isCsv, isTrue);
      expect(alipayGbkCsv.isBillFile, isTrue);
      expect(alipayGbkCsv.isImage, isFalse);
      expect(alipayGbkCsv.isPdf, isFalse);

      const commaSeparatedMime = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_bill',
        mimeType: 'text/comma-separated-values',
        originalName: 'statement',
      );
      expect(commaSeparatedMime.isCsv, isTrue);
      expect(commaSeparatedMime.isBillFile, isTrue);

      const plainTextWithCsvName = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_attachment.csv',
        mimeType: 'text/plain',
        originalName: '微信支付账单.csv',
      );
      expect(plainTextWithCsvName.isCsv, isTrue);
      expect(plainTextWithCsvName.isBillFile, isTrue);

      const octetStreamTsv = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_bank.tsv',
        mimeType: 'application/octet-stream',
        originalName: 'cmb_export.tsv',
      );
      expect(octetStreamTsv.isCsv, isTrue);
      expect(octetStreamTsv.isBillFile, isTrue);
    });

    test('detects XLSX, legacy XLS, and unextracted ZIP bill files for routing/guidance', () {
      const wechatXlsx = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_wechat.xlsx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        originalName: '微信支付账单(20260101-20261228).xlsx',
      );
      expect(wechatXlsx.isXlsx, isTrue);
      expect(wechatXlsx.isCsv, isFalse);
      expect(wechatXlsx.isBillFile, isTrue);

      const legacyXls = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_icbc.xls',
        mimeType: 'application/vnd.ms-excel',
        originalName: '工行明细.xls',
      );
      expect(legacyXls.isXlsx, isTrue);
      expect(legacyXls.isBillFile, isTrue);

      const zipArchive = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_alipay.zip',
        mimeType: 'application/zip',
        originalName: '支付宝交易流水(加密).zip',
      );
      expect(zipArchive.isZipArchive, isTrue);
      expect(zipArchive.isBillFile, isTrue);

      const octetStreamXlsx = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_statement.XLSX',
        mimeType: 'application/octet-stream',
        originalName: 'statement.XLSX',
      );
      expect(octetStreamXlsx.isXlsx, isTrue);
      expect(octetStreamXlsx.isBillFile, isTrue);
    });

    test('routes bank statement PDFs to Bill Import while keeping invoice/receipt PDFs on Receipt Capture', () {
      const chengduPdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_chengdu.pdf',
        mimeType: 'application/pdf',
        originalName: '成都银行交易明细.pdf',
      );
      expect(chengduPdf.isPdf, isTrue);
      expect(chengduPdf.isBillPdf, isTrue);
      expect(chengduPdf.isBillFile, isTrue);

      const icbcPdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_icbc.pdf',
        mimeType: 'application/pdf',
        originalName: '工商银行流水.pdf',
      );
      expect(icbcPdf.isPdf, isTrue);
      expect(icbcPdf.isBillPdf, isTrue);
      expect(icbcPdf.isBillFile, isTrue);

      const enStatementPdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_stmt.pdf',
        mimeType: 'application/pdf',
        originalName: 'ICBC_Statement_2026.pdf',
      );
      expect(enStatementPdf.isBillPdf, isTrue);
      expect(enStatementPdf.isBillFile, isTrue);

      const invoicePdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_dzfp.pdf',
        mimeType: 'application/pdf',
        originalName: '电子发票.pdf',
      );
      expect(invoicePdf.isPdf, isTrue);
      expect(invoicePdf.isBillPdf, isFalse);
      expect(invoicePdf.isBillFile, isFalse);

      const receiptPdf = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_receipt.pdf',
        mimeType: 'application/pdf',
        originalName: 'hotel_receipt_2026.pdf',
      );
      expect(receiptPdf.isPdf, isTrue);
      expect(receiptPdf.isBillPdf, isFalse);
      expect(receiptPdf.isBillFile, isFalse);
    });

    test('does not misclassify plain text notes or unknown binaries as bill files', () {
      const plainTxt = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_note.txt',
        mimeType: 'text/plain',
        originalName: 'note.txt',
      );
      expect(plainTxt.isBillFile, isFalse);

      const binary = SharedAttachmentFile(
        path: '/cache/shared_inbox/uuid_file.bin',
        mimeType: 'application/octet-stream',
        originalName: 'file.bin',
      );
      expect(binary.isBillFile, isFalse);
    });
  });

  group('SharedAttachmentPayload & SharedBillFilePayload', () {
    test('reports isBillFile and firstBillFile accurately', () {
      const emptyPayload = SharedAttachmentPayload(files: []);
      expect(emptyPayload.isBillFile, isFalse);
      expect(emptyPayload.firstBillFile, isNull);

      const receiptPayload = SharedAttachmentPayload(
        files: [
          SharedAttachmentFile(
            path: '/cache/receipt.png',
            mimeType: 'image/png',
            originalName: 'receipt.png',
          ),
        ],
      );
      expect(receiptPayload.isBillFile, isFalse);
      expect(receiptPayload.firstBillFile, isNull);

      const billFile = SharedAttachmentFile(
        path: '/cache/wechat.xlsx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        originalName: 'wechat.xlsx',
      );
      const billPayload = SharedAttachmentPayload(files: [billFile]);
      expect(billPayload.isBillFile, isTrue);
      expect(billPayload.firstBillFile, same(billFile));

      const typedBillPayload = SharedBillFilePayload(file: billFile);
      expect(typedBillPayload.file, same(billFile));
    });
  });

  group('ShareIntentChannel platform bridge', () {
    const channel = MethodChannel(ShareIntentChannel.methodChannelName);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('parses incoming shared bill files from MethodChannel', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'getInitialSharedFiles') {
              return <Map<String, String>>[
                {
                  'path': '/cache/shared_inbox/123_bill.csv',
                  'mimeType': 'text/csv',
                  'originalName': '支付宝账单.csv',
                },
                {
                  'path': '',
                  'mimeType': 'text/csv',
                  'originalName': 'empty_path_ignored.csv',
                },
              ];
            }
            return null;
          });

      final bridge = ShareIntentChannel();
      final files = await bridge.getInitialSharedFiles();

      expect(files, hasLength(1));
      expect(files.single.originalName, '支付宝账单.csv');
      expect(files.single.isCsv, isTrue);
      expect(files.single.isBillFile, isTrue);
    });

    test('returns empty list gracefully on MissingPluginException', () async {
      final bridge = ShareIntentChannel();
      final files = await bridge.getInitialSharedFiles();
      expect(files, isEmpty);
    });
  });
}
