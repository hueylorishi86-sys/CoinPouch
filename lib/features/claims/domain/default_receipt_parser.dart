import 'dart:math' as math;

import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';

import 'receipt_parser.dart';

/// Pure Dart offline rule-based receipt & invoice parser implementing
/// `docs/DOMAIN_CONTRACTS.md` §3.2.
///
/// Strictly avoids floating-point arithmetic for monetary values and never
/// throws on empty or corrupted OCR input.
final class DefaultReceiptParser implements ReceiptParser {
  const DefaultReceiptParser();

  static final RegExp _wordOrCjkChar = RegExp(
    r'[A-Za-z0-9\u4E00-\u9FFF\u3400-\u4DBF\u3040-\u30FF\uAC00-\uD7AF]',
  );
  static final RegExp _latinLetter = RegExp(r'[A-Za-z]');
  static final RegExp _cjkChar = RegExp(r'[\u4E00-\u9FFF\u3400-\u4DBF\u3040-\u30FF\uAC00-\uD7AF]');

  static final RegExp _didiSignal = RegExp(
    r'(?:滴滴出行|高德打车|曹操出行|T3出行|网约车)[\s\S]*?行程单|行程起止日期',
  );
  static final RegExp _didiCroppedTableSignal = RegExp(
    r'(?:上车时间[^\n]*?里程|车型[^\n]*?上车时间)',
  );
  static final RegExp _cnVatSignal = RegExp(
    r'电子发票|增值税(?:电子)?(?:普通|专用)发票|价税合计|开票日期|发票号码',
  );
  static final RegExp _englishReceiptSignal = RegExp(
    r'\b(?:GRAND\s+TOTAL|SUBTOTAL|AMOUNT\s+DUE|TOTAL\s+DUE|BALANCE\s+DUE|TAX\s+INVOICE|RECEIPT|TOTAL)\b',
    caseSensitive: false,
  );

  // China VAT invoice regexes
  static final RegExp _cnVatLowerP1 = RegExp(
    r'(?:价税合计[^\n]*?小写[)）]?\s*|\(小写\)\s*)¥?\s*([0-9][0-9,]*\.\d{2})',
  );
  static final RegExp _cnVatLowerP2 = RegExp(
    r'价税合计[^\n]*?¥\s*([0-9][0-9,]*\.\d{2})',
  );
  static final RegExp _cnVatUpperP3 = RegExp(
    r'价税合计[^\n]*?([零〇壹贰貳貮叁參叄参肆伍陆陸柒捌玖拾佰仟万萬亿億圆圓元角分整正]{2,})',
  );
  static final RegExp _cnStandaloneUpperAmount = RegExp(
    r'(?:⊗|人民币)?([零〇壹贰貳貮叁參叄参肆伍陆陸柒捌玖拾佰仟万萬亿億]+[圆圓元][零〇壹贰貳貮叁參叄参肆伍陆陸柒捌玖角分整正]*|[零〇壹贰貳貮叁參叄参肆伍陆陸柒捌玖]+[角分][零〇壹贰貳貮叁參叄参肆伍陆陸柒捌玖分整正]*)',
  );
  static final RegExp _cnYenDecimalAmount = RegExp(r'¥\s*([0-9][0-9,]*\.\d{2})');
  static final RegExp _cnInvoiceCode = RegExp(r'发票代码\s*:\s*(\d{10,12})\b');
  static final RegExp _cnInvoiceNo20 = RegExp(r'发票号码\s*:\s*(\d{20})\b');
  static final RegExp _cnInvoiceNo8 = RegExp(r'发票号码\s*:\s*(\d{8})\b');
  static final RegExp _cnStandalone20 = RegExp(r'(?<!\d)(\d{20})(?!\d)');
  static final RegExp _cnTaxIdGuard = RegExp(r'税号|识别号|社会信用|账号|卡号');
  static final RegExp _cnTaxId18Line = RegExp(
    r'^(?:(?:统一社会信用代码|纳税人识别号|税号)[^0-9A-Za-z]*)?([0-9A-Z]{18})$',
  );
  static final RegExp _cnIssueDate = RegExp(
    r'开票日期\s*:\s*(20\d{2})\s*[年\-/.]\s*(\d{1,2})\s*[月\-/.]\s*(\d{1,2})\s*日?',
  );
  static final RegExp _cnSellerAnchor = RegExp(r'销\s*(?:售\s*)?方(?:\s*信\s*息)?');
  static final RegExp _cnNameField = RegExp(
    r'名\s*称\s*:\s*([^\n]+?)(?=\s+名\s*称\s*:|\n|$)',
  );
  static final RegExp _cnGluedSuffix = RegExp(
    r'\s*(?:统一社会信用代码|纳税人识别号|税号|开户行|地址|电话|账号).*$',
  );
  static final RegExp _cnNonMerchantLabel = RegExp(
    r'^(?:名\s*称|购\s*买\s*方|销\s*售\s*方|信\s*息|电子发票|增值税|普通发票|专用发票|发票号码|发票代码|开票日期|项目名称|规格型号|合\s*计|价税合计|备\s*注|开票人|成品油|统一社会信用代码|纳税人识别号|税\s*号|地\s*址|电\s*话|开户行|账\s*号)',
  );

  // Didi / ride-hailing itinerary regexes
  static final RegExp _didiTotalP1 = RegExp(
    r'(?:共\s*\d+\s*笔行程[,\s]*)?合计\s*¥?\s*([0-9][0-9,]*\.\d{2})\s*元?',
  );
  static final RegExp _didiTripLineAmount = RegExp(
    r'\d{2}-\d{2}\s+\d{2}:\d{2}[^\n]*?(\d+(?:,\d{3})*\.\d{2})\s*元?\s*$',
  );
  static final RegExp _didiDateRange = RegExp(
    r'行程起止日期\s*:\s*(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\s*[至~到\-]+\s*(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})',
  );
  static final RegExp _didiApplyDate = RegExp(
    r'申请日期\s*:\s*(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})',
  );

  // English / international receipt regexes
  static final RegExp _enHardExcludeLine = RegExp(
    r'\b(?:SUB[\s\-]?TOTAL|TIP|GRATUITY|CHANGE|TENDERED|SAVED|SAVINGS|DISCOUNT|CARD\s+ENDING)\b|\*{4}',
    caseSensitive: false,
  );
  static final RegExp _enTaxOnlyLine = RegExp(
    r'\b(?:SALES\s+TAX|TAX|VAT|GST)\b',
    caseSensitive: false,
  );
  static final RegExp _enTotalP1 = RegExp(
    r'\b(?:GRAND\s+TOTAL|AMOUNT\s+DUE|TOTAL\s+DUE|BALANCE\s+DUE|ORDER\s+TOTAL|TOTAL\s+PAID)\b[ \t]*[:\-]?[ \t]*(?:[A-Z]{3}[ \t]*)?(?:HK\$|NT\$|S\$|A\$|C\$|CHF|RM|KD|[£€$¥₩฿₫])?[ \t]*([0-9][0-9.,]*)[ \t]*(?:[€£$¥₩]|[A-Z]{3})?',
    caseSensitive: false,
  );
  static final RegExp _enTotalP2 = RegExp(
    r'(?<!SUB[\s\-])(?<!SUB)(?<!TAX\s)(?<!ITEM\s)(?<!QTY\s)(?<!UNIT\s)\bTOTAL\b[ \t]*[:\-]?[ \t]*(?:[A-Z]{3}[ \t]*)?(?:HK\$|NT\$|S\$|A\$|C\$|CHF|RM|KD|[£€$¥₩฿₫])?[ \t]*([0-9][0-9.,]*)[ \t]*(?:[€£$¥₩]|[A-Z]{3})?',
    caseSensitive: false,
  );
  static final RegExp _enBareTotalLabel = RegExp(
    r'(?<!SUB[\s\-])(?<!SUB)\b(?:GRAND\s+TOTAL|AMOUNT\s+DUE|TOTAL\s+DUE|TOTAL)\b[ \t]*[:\-]?[ \t]*$',
    caseSensitive: false,
  );
  static final RegExp _enStandaloneAmountLine = RegExp(
    r'^[ \t]*(?:[A-Z]{3}[ \t]*)?(?:HK\$|NT\$|S\$|A\$|C\$|CHF|RM|KD|[£€$¥₩฿₫])?[ \t]*([0-9][0-9.,]*)[ \t]*(?:[€£$¥₩]|[A-Z]{3})?[ \t]*$',
  );
  static final RegExp _enInvoiceRef = RegExp(
    r'\b(?:INVOICE|RECEIPT|ORDER|REF)[ \t]*(?:NO\.?|#|NUMBER)?[ \t]*[:\-#]?[ \t]*([A-Z0-9][A-Z0-9\-]{3,28})\b',
    caseSensitive: false,
  );
  static final RegExp _enMerchantSkipLine = RegExp(
    r'^(?:RECEIPT|TAX\s+INVOICE|INVOICE|WELCOME|THANK\s+YOU|CUSTOMER\s+COPY|MERCHANT\s+COPY|ORIGINAL|DUPLICATE|領収書|DATE\s*:|TIME\s*:|TEL\s*:|PHONE\s*:|FAX\s*:|\d+\s+[A-Za-z]|https?://|www\.)',
    caseSensitive: false,
  );

  // Date patterns
  static final RegExp _isoDatePattern = RegExp(r'\b(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b');
  static final RegExp _cnDatePattern = RegExp(r'(20\d{2})\s*年\s*(\d{1,2})\s*月\s*(\d{1,2})\s*日');
  static final RegExp _enMonthFirstDate = RegExp(
    r'\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(20\d{2})\b',
    caseSensitive: false,
  );
  static final RegExp _enDayFirstDate = RegExp(
    r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*\.?,?\s+(20\d{2})\b',
    caseSensitive: false,
  );
  static final RegExp _slashDatePattern = RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b');

  // European & comma-decimal patterns
  static final RegExp _euDotThousandsCommaDecimal = RegExp(r'^\d{1,3}(?:\.\d{3})+,\d{2}$');
  static final RegExp _euCommaDecimal = RegExp(r'^\d+,\d{2}$');
  static final RegExp _dotThousandsInteger = RegExp(r'^\d{1,3}(?:\.\d{3})+$');

  // Generic total fallback
  static final RegExp _genericTotalPattern = RegExp(
    r'(?:合计|总计|实付|应付|总额|TOTAL|AMOUNT)[ \t]*[:：\-]?[ \t]*(?:HK\$|NT\$|S\$|A\$|C\$|[£€$¥₩])?[ \t]*([0-9][0-9.,]*)',
    caseSensitive: false,
  );

  // Japanese indicators for ¥ disambiguation
  static final RegExp _japaneseSignal = RegExp(
    r'領収書|円|\bJPY\b|Shinkansen|Tokyo|Osaka|Kyoto|JR\s+EAST|[\u3040-\u309F\u30A0-\u30FF]',
    caseSensitive: false,
  );

  static const Map<String, int> _monthMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static const Set<String> _ddMmCurrencies = {
    'GBP',
    'EUR',
    'AUD',
    'SGD',
    'HKD',
    'MYR',
    'THB',
    'CHF',
  };

  static const List<String> _rideHailingMerchants = [
    '滴滴出行',
    '高德打车',
    '曹操出行',
    'T3出行',
    '首汽约车',
    '享道出行',
    '美团打车',
  ];

  @override
  ParsedReceipt parse(
    OcrDocument document, {
    String defaultCurrency = 'CNY',
    DateTime? clockNowUtc,
  }) {
    final safeDefaultCurrency = CurrencyRegistry.tryOf(defaultCurrency)?.code ?? 'CNY';
    final raw = document.fullText.isNotEmpty
        ? document.fullText
        : document.blocks.map((b) => b.text).join('\n');

    final normalized = _normalizeText(raw);
    if (_isEmptyOrNoise(normalized)) {
      return ParsedReceipt(
        documentType: ReceiptDocumentType.generic,
        amount: const ParsedField.empty(),
        incurredDate: const ParsedField.empty(),
        merchant: const ParsedField.empty(),
        category: const ParsedField.empty(),
        invoiceNumber: const ParsedField.empty(),
        invoiceCode: const ParsedField.empty(),
        rawText: raw,
        warnings: const ['empty_ocr_text'],
      );
    }

    final warnings = <String>[];
    final docType = _classifyDocument(normalized);

    final ParsedField<Money> amount;
    final ParsedField<DateTime> rawDate;
    final ParsedField<String> merchant;
    final ParsedField<ExpenseCategory> category;
    final ParsedField<String> invoiceNumber;
    final ParsedField<String> invoiceCode;

    switch (docType) {
      case ReceiptDocumentType.chinaVatInvoice:
        amount = _extractCnVatAmount(normalized, warnings);
        rawDate = _extractCnVatDate(normalized);
        merchant = _extractCnVatSeller(normalized);
        invoiceCode = _extractCnInvoiceCode(normalized);
        invoiceNumber = _extractCnInvoiceNumber(normalized);
        category = _inferCategory(merchant.value ?? '', normalized);
      case ReceiptDocumentType.didiItinerary:
        amount = _extractDidiAmount(normalized);
        rawDate = _extractDidiDate(normalized);
        merchant = _extractDidiMerchant(normalized);
        invoiceCode = const ParsedField.empty();
        invoiceNumber = _extractDidiInvoiceNumber(normalized);
        category = const ParsedField<ExpenseCategory>(
          value: ExpenseCategory.transport,
          confidence: 0.98,
          ruleId: 'didi_transport',
        );
      case ReceiptDocumentType.englishReceipt:
        final detectedCurrency = _detectEnglishCurrency(
          normalized,
          defaultCurrency: safeDefaultCurrency,
        );
        amount = _extractEnglishAmount(normalized, detectedCurrency);
        rawDate = _extractEnglishDate(
          normalized,
          currencyCode: amount.value?.currencyCode ?? detectedCurrency,
          warnings: warnings,
        );
        merchant = _extractEnglishMerchant(normalized);
        invoiceCode = const ParsedField.empty();
        invoiceNumber = _extractEnglishInvoiceNumber(normalized);
        category = _inferCategory(merchant.value ?? '', normalized);
      case ReceiptDocumentType.generic:
        final detectedCurrency = _detectEnglishCurrency(
          normalized,
          defaultCurrency: safeDefaultCurrency,
        );
        amount = _extractGenericAmount(normalized, detectedCurrency, warnings);
        rawDate = _extractGenericDate(
          normalized,
          currencyCode: amount.value?.currencyCode ?? detectedCurrency,
          warnings: warnings,
        );
        merchant = _extractEnglishMerchant(normalized, defaultConfidence: 0.60);
        invoiceCode = const ParsedField.empty();
        invoiceNumber = _extractEnglishInvoiceNumber(normalized);
        category = _inferCategory(merchant.value ?? '', normalized);
    }

    final validatedDate = _validateDate(
      rawDate,
      clockNowUtc: clockNowUtc,
      warnings: warnings,
    );

    return ParsedReceipt(
      documentType: docType,
      amount: amount,
      incurredDate: validatedDate,
      merchant: merchant,
      category: category,
      invoiceNumber: invoiceNumber,
      invoiceCode: invoiceCode,
      rawText: raw,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  String _normalizeText(String input) {
    if (input.isEmpty) {
      return '';
    }
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x3000) {
        buffer.write(' ');
      } else if (rune == 0xFFE5) {
        // Full-width '￥' -> '¥'
        buffer.write('¥');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        // Full-width ASCII (digits, punctuation, letters) -> half-width ASCII
        buffer.writeCharCode(rune - 0xFEE0);
      } else {
        buffer.writeCharCode(rune);
      }
    }

    var s = buffer.toString().replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    // Collapse horizontal whitespace while preserving line breaks.
    s = s.replaceAll(RegExp(r'[ \t]+'), ' ');
    // Merge OCR spaces inside decimal numbers (e.g. '412 . 00' -> '412.00').
    s = s.replaceAll(RegExp(r'(?<=\d)\s*\.\s*(?=\d{2}(?!\d))'), '.');
    // Merge OCR spaces right after currency symbol (e.g. '¥ 412.00' -> '¥412.00').
    s = s.replaceAllMapped(RegExp(r'([¥$€£₩])\s+(?=\d)'), (m) => m.group(1)!);
    return s;
  }

  bool _isEmptyOrNoise(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return true;
    }
    final nonWhitespaceCount = trimmed.replaceAll(RegExp(r'\s+'), '').length;
    if (nonWhitespaceCount == 0) {
      return true;
    }
    final wordCount = _wordOrCjkChar.allMatches(trimmed).length;
    if (wordCount < 2) {
      return true;
    }
    return wordCount / nonWhitespaceCount < 0.25;
  }

  ReceiptDocumentType _classifyDocument(String text) {
    if (_didiSignal.hasMatch(text) ||
        (_didiCroppedTableSignal.hasMatch(text) && _didiTripLineAmount.hasMatch(text))) {
      return ReceiptDocumentType.didiItinerary;
    }
    if (_cnVatSignal.hasMatch(text) && !text.contains('行程单')) {
      return ReceiptDocumentType.chinaVatInvoice;
    }

    final latinCount = _latinLetter.allMatches(text).length;
    final cjkCount = _cjkChar.allMatches(text).length;
    final totalLetters = latinCount + cjkCount;
    final latinRatio = totalLetters == 0 ? 0.0 : latinCount / totalLetters;

    if (latinRatio >= 0.60 || _englishReceiptSignal.hasMatch(text)) {
      return ReceiptDocumentType.englishReceipt;
    }
    return ReceiptDocumentType.generic;
  }

  // ---------------------------------------------------------------------------
  // China VAT / E-Invoice Extractors
  // ---------------------------------------------------------------------------

  ParsedField<Money> _extractCnVatAmount(String text, List<String> warnings) {
    int? lowerMinor;
    double lowerConf = 0.0;
    String? lowerSnippet;
    String? lowerRule;

    final p1 = _cnVatLowerP1.firstMatch(text);
    if (p1 != null) {
      final parsed = Money.tryParse(p1.group(1)!, currencyCode: 'CNY');
      if (parsed != null && parsed.isPositive) {
        lowerMinor = parsed.amountMinor;
        lowerConf = 0.96;
        lowerSnippet = p1.group(0);
        lowerRule = 'cn_vat_total_p1';
      }
    }

    if (lowerMinor == null) {
      final p2 = _cnVatLowerP2.firstMatch(text);
      if (p2 != null) {
        final parsed = Money.tryParse(p2.group(1)!, currencyCode: 'CNY');
        if (parsed != null && parsed.isPositive) {
          lowerMinor = parsed.amountMinor;
          lowerConf = 0.92;
          lowerSnippet = p2.group(0);
          lowerRule = 'cn_vat_total_p2';
        }
      }
    }

    int? upperMinor;
    String? upperSnippet;
    final p3 = _cnVatUpperP3.firstMatch(text);
    if (p3 != null) {
      final parsedUpper = parseChineseUppercaseAmountMinor(p3.group(1)!);
      if (parsedUpper != null && parsedUpper > 0) {
        upperMinor = parsedUpper;
        upperSnippet = p3.group(1);
      }
    }

    // P4: Decoupled block-ordered 全电发票 fallback where `价税合计（大写）（小写）`
    // labels appear separately from the value line `肆佰零柒圆整 ¥407.00`.
    if (lowerMinor == null || upperMinor == null) {
      final lines = text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList(growable: false);
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final upperMatch = _cnStandaloneUpperAmount.firstMatch(line);
        if (upperMatch == null) {
          continue;
        }
        final candidateUpper = parseChineseUppercaseAmountMinor(upperMatch.group(1)!);
        if (candidateUpper == null || candidateUpper <= 0) {
          continue;
        }

        upperMinor ??= candidateUpper;
        upperSnippet ??= upperMatch.group(1);

        if (lowerMinor == null) {
          // Check same line first, then immediate next/previous line for paired ¥ amount.
          final neighborIndices = <int>[
            i,
            if (i + 1 < lines.length) i + 1,
            if (i - 1 >= 0) i - 1,
          ];
          for (final idx in neighborIndices) {
            final yenMatches = _cnYenDecimalAmount.allMatches(lines[idx]).toList(growable: false);
            if (yenMatches.isEmpty) {
              continue;
            }
            // Prefer exact match to uppercase amount on same/adjacent line; otherwise last ¥ on line.
            for (final ym in yenMatches) {
              final parsed = Money.tryParse(ym.group(1)!, currencyCode: 'CNY');
              if (parsed != null && parsed.amountMinor == candidateUpper) {
                lowerMinor = parsed.amountMinor;
                lowerConf = 0.96;
                lowerSnippet = lines[idx];
                lowerRule = 'cn_vat_decoupled_upper_lower';
                break;
              }
            }
            if (lowerMinor != null) {
              break;
            }
            if (idx == i) {
              final parsed = Money.tryParse(yenMatches.last.group(1)!, currencyCode: 'CNY');
              if (parsed != null && parsed.isPositive) {
                lowerMinor = parsed.amountMinor;
                lowerConf = 0.92;
                lowerSnippet = lines[idx];
                lowerRule = 'cn_vat_decoupled_same_line';
                break;
              }
            }
          }
        }
        break;
      }
    }

    // P5: Decoupled subtotal + tax sum check (e.g. `¥360.18 ¥46.82` + `¥407.00`).
    if (lowerMinor == null && upperMinor == null) {
      final lines = text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList(growable: false);
      final allYenMinors = <int>[];
      final pairSums = <int>{};
      for (final line in lines) {
        final lineMinors = <int>[];
        for (final ym in _cnYenDecimalAmount.allMatches(line)) {
          final parsed = Money.tryParse(ym.group(1)!, currencyCode: 'CNY');
          if (parsed != null && parsed.isPositive) {
            lineMinors.add(parsed.amountMinor);
            allYenMinors.add(parsed.amountMinor);
          }
        }
        if (lineMinors.length == 2) {
          pairSums.add(lineMinors[0] + lineMinors[1]);
        }
      }
      for (final candidate in allYenMinors) {
        if (pairSums.contains(candidate)) {
          lowerMinor = candidate;
          lowerConf = 0.90;
          lowerSnippet = 'subtotal+tax=$candidate';
          lowerRule = 'cn_vat_subtotal_plus_tax';
          break;
        }
      }
    }

    if (lowerMinor != null && upperMinor != null) {
      if (lowerMinor == upperMinor) {
        return ParsedField<Money>(
          value: Money(amountMinor: lowerMinor, currencyCode: 'CNY'),
          confidence: 0.99,
          matchedSnippet: lowerSnippet,
          ruleId: 'cn_vat_total_verified',
        );
      }
      _addWarning(warnings, 'chinese_uppercase_mismatch');
      return ParsedField<Money>(
        value: Money(amountMinor: lowerMinor, currencyCode: 'CNY'),
        confidence: 0.60,
        matchedSnippet: lowerSnippet,
        ruleId: 'cn_vat_total_mismatch',
      );
    }

    if (lowerMinor != null) {
      return ParsedField<Money>(
        value: Money(amountMinor: lowerMinor, currencyCode: 'CNY'),
        confidence: lowerConf,
        matchedSnippet: lowerSnippet,
        ruleId: lowerRule,
      );
    }

    if (upperMinor != null) {
      return ParsedField<Money>(
        value: Money(amountMinor: upperMinor, currencyCode: 'CNY'),
        confidence: 0.88,
        matchedSnippet: upperSnippet,
        ruleId: 'cn_vat_total_p3_uppercase',
      );
    }

    return const ParsedField.empty();
  }

  ParsedField<DateTime> _extractCnVatDate(String text) {
    final m = _cnIssueDate.firstMatch(text);
    if (m != null) {
      final date = _tryBuildUtcDate(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
      if (date != null) {
        return ParsedField<DateTime>(
          value: date,
          confidence: 0.97,
          matchedSnippet: m.group(0),
          ruleId: 'cn_vat_issue_date',
        );
      }
    }

    // Decoupled block-ordered fallback: standalone `2026年10月27日`.
    final standaloneCn = _cnDatePattern.firstMatch(text);
    if (standaloneCn != null) {
      final date = _tryBuildUtcDate(
        int.parse(standaloneCn.group(1)!),
        int.parse(standaloneCn.group(2)!),
        int.parse(standaloneCn.group(3)!),
      );
      if (date != null) {
        return ParsedField<DateTime>(
          value: date,
          confidence: 0.90,
          matchedSnippet: standaloneCn.group(0),
          ruleId: 'cn_vat_standalone_cn_date',
        );
      }
    }

    // Secondary decoupled fallback: standalone ISO date outside 备注 lines.
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('备注')) {
        continue;
      }
      final iso = _isoDatePattern.firstMatch(line);
      if (iso != null) {
        final date = _tryBuildUtcDate(
          int.parse(iso.group(1)!),
          int.parse(iso.group(2)!),
          int.parse(iso.group(3)!),
        );
        if (date != null) {
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.80,
            matchedSnippet: iso.group(0),
            ruleId: 'cn_vat_standalone_iso_date',
          );
        }
      }
    }

    return const ParsedField.empty();
  }

  ParsedField<String> _extractCnVatSeller(String text) {
    final sellerAnchor = _cnSellerAnchor.firstMatch(text);
    if (sellerAnchor != null) {
      final afterSeller = text.substring(sellerAnchor.end);
      for (final nameMatch in _cnNameField.allMatches(afterSeller)) {
        final cleaned = _cleanCnMerchant(nameMatch.group(1)!);
        if (_isValidCnMerchantName(cleaned)) {
          return ParsedField<String>(
            value: cleaned,
            confidence: 0.92,
            matchedSnippet: nameMatch.group(0),
            ruleId: 'cn_vat_seller_after_anchor',
          );
        }
      }
    }

    // Dual-column fallback: if two valid '名称:' entries exist without clear seller header,
    // index 0 is the buyer (user's company) and index 1 is the seller!
    final validNames = <(String, String)>[];
    for (final m in _cnNameField.allMatches(text)) {
      final cleaned = _cleanCnMerchant(m.group(1)!);
      if (_isValidCnMerchantName(cleaned)) {
        validNames.add((cleaned, m.group(0)!));
      }
    }
    if (validNames.length >= 2) {
      return ParsedField<String>(
        value: validNames[1].$1,
        confidence: 0.86,
        matchedSnippet: validNames[1].$2,
        ruleId: 'cn_vat_seller_second_name',
      );
    }

    // Decoupled block-ordered 全电发票 fallback:
    // Buyer Name + 18-char Tax ID appears first, Seller Name + 18-char Tax ID appears second.
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList(growable: false);

    final taxIdIndices = <int>[];
    for (var i = 0; i < lines.length; i++) {
      final m = _cnTaxId18Line.firstMatch(lines[i]);
      if (m != null) {
        final token = m.group(1)!;
        final digitCount = RegExp(r'\d').allMatches(token).length;
        if (digitCount >= 10) {
          taxIdIndices.add(i);
        }
      }
    }

    if (taxIdIndices.length >= 2) {
      final secondTaxIdx = taxIdIndices[1];
      // Case A: Interleaved [BuyerName, BuyerTaxId, SellerName, SellerTaxId]
      final interleavedCandidate = _findPrecedingCnMerchant(
        lines,
        beforeIndex: secondTaxIdx,
        stopIndex: taxIdIndices[0],
      );
      if (interleavedCandidate != null) {
        return ParsedField<String>(
          value: interleavedCandidate,
          confidence: 0.90,
          matchedSnippet: '$interleavedCandidate / ${lines[secondTaxIdx]}',
          ruleId: 'cn_vat_seller_second_tax_id_pair',
        );
      }

      // Case B: Stacked [BuyerName, SellerName, BuyerTaxId, SellerTaxId]
      final firstTaxIdx = taxIdIndices[0];
      if (secondTaxIdx == firstTaxIdx + 1) {
        final stackedCandidate = _findPrecedingCnMerchant(
          lines,
          beforeIndex: firstTaxIdx,
          stopIndex: -1,
        );
        if (stackedCandidate != null) {
          return ParsedField<String>(
            value: stackedCandidate,
            confidence: 0.84,
            matchedSnippet: '$stackedCandidate / ${lines[secondTaxIdx]}',
            ruleId: 'cn_vat_seller_stacked_tax_id_pair',
          );
        }
      }
    } else if (taxIdIndices.length == 1) {
      // Personal-buyer e-invoice: buyer has no tax ID, only seller has 18-char tax ID.
      final onlyTaxIdx = taxIdIndices.single;
      final sellerCandidate = _findPrecedingCnMerchant(
        lines,
        beforeIndex: onlyTaxIdx,
        stopIndex: -1,
      );
      if (sellerCandidate != null) {
        return ParsedField<String>(
          value: sellerCandidate,
          confidence: 0.78,
          matchedSnippet: '$sellerCandidate / ${lines[onlyTaxIdx]}',
          ruleId: 'cn_vat_seller_single_tax_id_pair',
        );
      }
    }

    return const ParsedField.empty();
  }

  String? _findPrecedingCnMerchant(
    List<String> lines, {
    required int beforeIndex,
    required int stopIndex,
  }) {
    final lowerBound = math.max(stopIndex + 1, beforeIndex - 2);
    for (var idx = beforeIndex - 1; idx >= lowerBound; idx--) {
      final cleaned = _cleanCnMerchant(lines[idx]);
      if (_isValidCnMerchantName(cleaned)) {
        return cleaned;
      }
    }
    return null;
  }

  String _cleanCnMerchant(String raw) {
    return raw
        .replaceAll(_cnGluedSuffix, '')
        .replaceAll(RegExp(r'^[:：\s]+|[:：\s]+$'), '')
        .trim();
  }

  bool _isValidCnMerchantName(String candidate) {
    if (candidate.length < 2) {
      return false;
    }
    if (_cnNonMerchantLabel.hasMatch(candidate)) {
      return false;
    }
    if (candidate.startsWith('*') || candidate.startsWith('¥')) {
      return false;
    }
    if (_cnDatePattern.hasMatch(candidate) || _isoDatePattern.hasMatch(candidate)) {
      return false;
    }
    if (RegExp(r'^[0-9A-Za-z\s\-/.:%¥]+$').hasMatch(candidate)) {
      return false;
    }
    // Require at least 2 CJK or Latin letters (eliminates single punctuation/label fragments).
    final letterCount =
        _cjkChar.allMatches(candidate).length + _latinLetter.allMatches(candidate).length;
    return letterCount >= 2;
  }

  ParsedField<String> _extractCnInvoiceCode(String text) {
    final m = _cnInvoiceCode.firstMatch(text);
    if (m != null) {
      return ParsedField<String>(
        value: m.group(1),
        confidence: 0.96,
        matchedSnippet: m.group(0),
        ruleId: 'cn_vat_invoice_code',
      );
    }
    return const ParsedField.empty();
  }

  ParsedField<String> _extractCnInvoiceNumber(String text) {
    final m20 = _cnInvoiceNo20.firstMatch(text);
    if (m20 != null) {
      return ParsedField<String>(
        value: m20.group(1),
        confidence: 0.98,
        matchedSnippet: m20.group(0),
        ruleId: 'cn_einvoice_no_20',
      );
    }

    final m8 = _cnInvoiceNo8.firstMatch(text);
    if (m8 != null) {
      return ParsedField<String>(
        value: m8.group(1),
        confidence: 0.96,
        matchedSnippet: m8.group(0),
        ruleId: 'cn_legacy_invoice_no_8',
      );
    }

    // Standalone 20-digit fallback excluding tax IDs / bank accounts.
    final hasInvoiceHeader = text.contains('发票号码') || text.contains('电子发票');
    for (final match in _cnStandalone20.allMatches(text)) {
      final prefixStart = math.max(0, match.start - 25);
      final prefix = text.substring(prefixStart, match.start);
      if (!_cnTaxIdGuard.hasMatch(prefix)) {
        return ParsedField<String>(
          value: match.group(1),
          confidence: hasInvoiceHeader ? 0.88 : 0.72,
          matchedSnippet: match.group(0),
          ruleId: 'cn_einvoice_standalone_20',
        );
      }
    }

    return const ParsedField.empty();
  }

  // ---------------------------------------------------------------------------
  // Didi / Ride-Hailing Itinerary Extractors
  // ---------------------------------------------------------------------------

  ParsedField<Money> _extractDidiAmount(String text) {
    final p1 = _didiTotalP1.firstMatch(text);
    if (p1 != null) {
      final money = Money.tryParse(p1.group(1)!, currencyCode: 'CNY');
      if (money != null && money.isPositive) {
        return ParsedField<Money>(
          value: money,
          confidence: 0.96,
          matchedSnippet: p1.group(0),
          ruleId: 'didi_total_p1',
        );
      }
    }

    // P2 fallback: exact integer sum of individual trip row amounts when total line is cropped.
    final lineAmounts = <Money>[];
    final lines = text.split('\n');
    for (final line in lines) {
      final m = _didiTripLineAmount.firstMatch(line.trim());
      if (m != null) {
        final item = Money.tryParse(m.group(1)!, currencyCode: 'CNY');
        if (item != null && item.isPositive) {
          lineAmounts.add(item);
        }
      }
    }

    if (lineAmounts.isNotEmpty) {
      final sum = Money.sum(lineAmounts, currencyCode: 'CNY');
      return ParsedField<Money>(
        value: sum,
        confidence: 0.84,
        matchedSnippet: '${lineAmounts.length} trips summed',
        ruleId: 'didi_line_sum_p2',
      );
    }

    return const ParsedField.empty();
  }

  ParsedField<DateTime> _extractDidiDate(String text) {
    final rangeMatch = _didiDateRange.firstMatch(text);
    if (rangeMatch != null) {
      final endDate = _tryBuildUtcDate(
        int.parse(rangeMatch.group(4)!),
        int.parse(rangeMatch.group(5)!),
        int.parse(rangeMatch.group(6)!),
      );
      if (endDate != null) {
        return ParsedField<DateTime>(
          value: endDate,
          confidence: 0.92,
          matchedSnippet: rangeMatch.group(0),
          ruleId: 'didi_range_end_date',
        );
      }
    }

    final applyMatch = _didiApplyDate.firstMatch(text);
    if (applyMatch != null) {
      final applyDate = _tryBuildUtcDate(
        int.parse(applyMatch.group(1)!),
        int.parse(applyMatch.group(2)!),
        int.parse(applyMatch.group(3)!),
      );
      if (applyDate != null) {
        return ParsedField<DateTime>(
          value: applyDate,
          confidence: 0.92,
          matchedSnippet: applyMatch.group(0),
          ruleId: 'didi_apply_date',
        );
      }
    }

    return const ParsedField.empty();
  }

  ParsedField<String> _extractDidiMerchant(String text) {
    for (final provider in _rideHailingMerchants) {
      if (text.contains(provider)) {
        return ParsedField<String>(
          value: provider,
          confidence: 0.95,
          matchedSnippet: provider,
          ruleId: 'didi_known_provider',
        );
      }
    }
    if (text.contains('网约车')) {
      return const ParsedField<String>(
        value: '网约车',
        confidence: 0.70,
        matchedSnippet: '网约车',
        ruleId: 'didi_generic_provider',
      );
    }
    return const ParsedField.empty();
  }

  ParsedField<String> _extractDidiInvoiceNumber(String text) {
    final m = RegExp(r'(?:行程单号|发票号码)\s*:\s*([A-Z0-9\-]{6,28})').firstMatch(text);
    if (m != null) {
      return ParsedField<String>(
        value: m.group(1),
        confidence: 0.88,
        matchedSnippet: m.group(0),
        ruleId: 'didi_itinerary_no',
      );
    }
    return const ParsedField.empty();
  }

  // ---------------------------------------------------------------------------
  // English / International Receipt Extractors
  // ---------------------------------------------------------------------------

  String _detectEnglishCurrency(String text, {required String defaultCurrency}) {
    // 1. Check explicit ISO 4217 code near total lines first, then entire text.
    final isoRegex = RegExp(
      r'\b(USD|EUR|GBP|JPY|KRW|SGD|AUD|CAD|HKD|CHF|TWD|MYR|THB|VND|KWD|CNY)\b',
    );
    final lines = text.split('\n');
    for (final line in lines) {
      if (_enTotalP1.hasMatch(line) || _enTotalP2.hasMatch(line)) {
        final iso = isoRegex.firstMatch(line);
        if (iso != null) {
          return iso.group(1)!;
        }
        final sym = _detectCurrencyFromSymbols(line, fullText: text, defaultCurrency: null);
        if (sym != null) {
          return sym;
        }
      }
    }

    final globalIso = isoRegex.firstMatch(text);
    if (globalIso != null) {
      return globalIso.group(1)!;
    }

    final globalSym = _detectCurrencyFromSymbols(
      text,
      fullText: text,
      defaultCurrency: defaultCurrency,
    );
    return globalSym ?? defaultCurrency;
  }

  String? _detectCurrencyFromSymbols(
    String segment, {
    required String fullText,
    required String? defaultCurrency,
  }) {
    // Longest-first multi-char symbols.
    if (segment.contains(r'HK$')) return 'HKD';
    if (segment.contains(r'NT$')) return 'TWD';
    if (segment.contains(r'S$')) return 'SGD';
    if (segment.contains(r'A$')) return 'AUD';
    if (segment.contains(r'C$')) return 'CAD';
    if (RegExp(r'\bCHF\b').hasMatch(segment)) return 'CHF';
    if (RegExp(r'\bRM\s*\d').hasMatch(segment)) return 'MYR';
    if (RegExp(r'\bKD\s*\d').hasMatch(segment)) return 'KWD';

    // Single-char symbols.
    if (segment.contains('£')) return 'GBP';
    if (segment.contains('€')) return 'EUR';
    if (segment.contains('₩')) return 'KRW';
    if (segment.contains('฿')) return 'THB';
    if (segment.contains('₫')) return 'VND';
    if (segment.contains(r'$')) return 'USD';
    if (segment.contains('¥')) {
      if (_japaneseSignal.hasMatch(fullText)) {
        return 'JPY';
      }
      // If all ¥ amounts lack a decimal point on a non-CN-VAT receipt, treat as JPY.
      final yenAmounts = RegExp(r'¥\s*([0-9][0-9.,]*)').allMatches(fullText).toList();
      if (yenAmounts.isNotEmpty && yenAmounts.every((m) => !m.group(1)!.contains('.'))) {
        return 'JPY';
      }
      return defaultCurrency ?? 'CNY';
    }
    return null;
  }

  bool _isExcludedEnglishAmountLine(String line) {
    if (_enHardExcludeLine.hasMatch(line)) {
      return true;
    }
    if (_enTaxOnlyLine.hasMatch(line) &&
        !_enTotalP1.hasMatch(line) &&
        !RegExp(r'\bTOTAL\s*(?:\(|INCL|WITH)', caseSensitive: false).hasMatch(line)) {
      return true;
    }
    return false;
  }

  ParsedField<Money> _extractEnglishAmount(String text, String detectedCurrency) {
    final lines = text.split('\n');

    // P1: Strong total keywords (GRAND TOTAL, TOTAL DUE, AMOUNT DUE, etc.)
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty || _isExcludedEnglishAmountLine(line)) {
        continue;
      }
      final m = _enTotalP1.firstMatch(line);
      if (m != null) {
        final lineCurrency =
            _detectCurrencyFromSymbols(line, fullText: text, defaultCurrency: null) ??
            detectedCurrency;
        final money = _parseAmountToken(m.group(1)!, lineCurrency);
        if (money != null && money.isPositive) {
          return ParsedField<Money>(
            value: money,
            confidence: 0.94,
            matchedSnippet: line,
            ruleId: 'en_total_p1',
          );
        }
      }
    }

    // P2: Standalone TOTAL on same line or immediately next line.
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || _isExcludedEnglishAmountLine(line)) {
        continue;
      }
      final m = _enTotalP2.firstMatch(line);
      if (m != null) {
        final lineCurrency =
            _detectCurrencyFromSymbols(line, fullText: text, defaultCurrency: null) ??
            detectedCurrency;
        final money = _parseAmountToken(m.group(1)!, lineCurrency);
        if (money != null && money.isPositive) {
          return ParsedField<Money>(
            value: money,
            confidence: 0.88,
            matchedSnippet: line,
            ruleId: 'en_total_p2',
          );
        }
      }

      if (_enBareTotalLabel.hasMatch(line) && i + 1 < lines.length) {
        final nextLine = lines[i + 1].trim();
        final nextMatch = _enStandaloneAmountLine.firstMatch(nextLine);
        if (nextMatch != null) {
          final lineCurrency =
              _detectCurrencyFromSymbols(nextLine, fullText: text, defaultCurrency: null) ??
              detectedCurrency;
          final money = _parseAmountToken(nextMatch.group(1)!, lineCurrency);
          if (money != null && money.isPositive) {
            return ParsedField<Money>(
              value: money,
              confidence: 0.86,
              matchedSnippet: '$line $nextLine',
              ruleId: 'en_total_p2_next_line',
            );
          }
        }
      }
    }

    return const ParsedField.empty();
  }

  /// Pure-integer currency token parser handling US, EU comma-decimal (`1.234,50`),
  /// and zero-minor (`3,500`) formats without using `double`.
  Money? _parseAmountToken(String rawToken, String currencyCode) {
    var token = rawToken.trim();
    if (token.isEmpty) {
      return null;
    }

    final info = CurrencyRegistry.tryOf(currencyCode);
    if (info == null) {
      return null;
    }

    if (info.minorUnits == 0) {
      if (_dotThousandsInteger.hasMatch(token)) {
        token = token.replaceAll('.', '');
      }
      return Money.tryParse(
        token,
        currencyCode: info.code,
        allowTruncatingZeroFraction: true,
      );
    }

    if (_euDotThousandsCommaDecimal.hasMatch(token)) {
      // '1.234,50' -> '1234.50'
      token = token.replaceAll('.', '').replaceAll(',', '.');
    } else if (_euCommaDecimal.hasMatch(token)) {
      // '80,76' -> '80.76'
      token = token.replaceAll(',', '.');
    }

    return Money.tryParse(token, currencyCode: info.code);
  }

  ParsedField<DateTime> _extractEnglishDate(
    String text, {
    required String currencyCode,
    required List<String> warnings,
  }) {
    // P1: ISO YYYY-MM-DD / YYYY/MM/DD / YYYY.MM.DD
    final iso = _isoDatePattern.firstMatch(text);
    if (iso != null) {
      final date = _tryBuildUtcDate(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
      if (date != null) {
        return ParsedField<DateTime>(
          value: date,
          confidence: 0.95,
          matchedSnippet: iso.group(0),
          ruleId: 'en_date_iso',
        );
      }
    }

    // P2: Named English month (Dec 24, 2026 or 24 Dec 2026)
    final monFirst = _enMonthFirstDate.firstMatch(text);
    if (monFirst != null) {
      final month = _monthMap[monFirst.group(1)!.substring(0, 3).toLowerCase()];
      if (month != null) {
        final date = _tryBuildUtcDate(
          int.parse(monFirst.group(3)!),
          month,
          int.parse(monFirst.group(2)!),
        );
        if (date != null) {
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.94,
            matchedSnippet: monFirst.group(0),
            ruleId: 'en_date_month_first',
          );
        }
      }
    }

    final dayFirst = _enDayFirstDate.firstMatch(text);
    if (dayFirst != null) {
      final month = _monthMap[dayFirst.group(2)!.substring(0, 3).toLowerCase()];
      if (month != null) {
        final date = _tryBuildUtcDate(
          int.parse(dayFirst.group(3)!),
          month,
          int.parse(dayFirst.group(1)!),
        );
        if (date != null) {
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.94,
            matchedSnippet: dayFirst.group(0),
            ruleId: 'en_date_day_first',
          );
        }
      }
    }

    // P3: Slash/dash numeric MM/DD/YYYY or DD/MM/YYYY
    final slash = _slashDatePattern.firstMatch(text);
    if (slash != null) {
      final a = int.parse(slash.group(1)!);
      final b = int.parse(slash.group(2)!);
      final year = int.parse(slash.group(3)!);

      if (a > 12 && b >= 1 && b <= 12) {
        final date = _tryBuildUtcDate(year, b, a);
        if (date != null) {
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.90,
            matchedSnippet: slash.group(0),
            ruleId: 'en_date_ddmm_unambiguous',
          );
        }
      } else if (b > 12 && a >= 1 && a <= 12) {
        final date = _tryBuildUtcDate(year, a, b);
        if (date != null) {
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.90,
            matchedSnippet: slash.group(0),
            ruleId: 'en_date_mmdd_unambiguous',
          );
        }
      } else if (a >= 1 && a <= 12 && b >= 1 && b <= 12) {
        if (a == b) {
          final date = _tryBuildUtcDate(year, a, b);
          if (date != null) {
            return ParsedField<DateTime>(
              value: date,
              confidence: 0.90,
              matchedSnippet: slash.group(0),
              ruleId: 'en_date_symmetric',
            );
          }
        }
        final preferDdMm = _ddMmCurrencies.contains(currencyCode.toUpperCase());
        final month = preferDdMm ? b : a;
        final day = preferDdMm ? a : b;
        final date = _tryBuildUtcDate(year, month, day);
        if (date != null) {
          _addWarning(warnings, 'ambiguous_date_order');
          return ParsedField<DateTime>(
            value: date,
            confidence: 0.65,
            matchedSnippet: slash.group(0),
            ruleId: preferDdMm ? 'en_date_ambiguous_ddmm' : 'en_date_ambiguous_mmdd',
          );
        }
      }
    }

    return const ParsedField.empty();
  }

  ParsedField<String> _extractEnglishMerchant(
    String text, {
    double defaultConfidence = 0.78,
  }) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList(growable: false);

    final inspectCount = math.min(lines.length, 4);
    for (var i = 0; i < inspectCount; i++) {
      final line = lines[i];
      if (_enMerchantSkipLine.hasMatch(line)) {
        continue;
      }
      if (line.contains('@') || RegExp(r'^\+?\d[\d\s\-()]{6,}$').hasMatch(line)) {
        continue;
      }
      final letterCount = _latinLetter.allMatches(line).length + _cjkChar.allMatches(line).length;
      if (letterCount >= 2) {
        return ParsedField<String>(
          value: line,
          confidence: defaultConfidence,
          matchedSnippet: line,
          ruleId: 'en_header_merchant',
        );
      }
    }
    return const ParsedField.empty();
  }

  ParsedField<String> _extractEnglishInvoiceNumber(String text) {
    for (final line in text.split('\n')) {
      final match = _enInvoiceRef.firstMatch(line);
      if (match != null) {
        final candidate = match.group(1)!.trim();
        // Require at least one digit to prevent capturing plain words like 'NUMBER' or 'COPY'.
        if (RegExp(r'\d').hasMatch(candidate)) {
          return ParsedField<String>(
            value: candidate,
            confidence: 0.85,
            matchedSnippet: match.group(0),
            ruleId: 'en_invoice_ref',
          );
        }
      }
    }
    return const ParsedField.empty();
  }

  // ---------------------------------------------------------------------------
  // Generic Fallback Extractors
  // ---------------------------------------------------------------------------

  ParsedField<Money> _extractGenericAmount(
    String text,
    String currencyCode,
    List<String> warnings,
  ) {
    final candidates = <Money>[];
    String? firstSnippet;
    for (final match in _genericTotalPattern.allMatches(text)) {
      final parsed = _parseAmountToken(match.group(1)!, currencyCode);
      if (parsed != null && parsed.isPositive) {
        firstSnippet ??= match.group(0);
        if (!candidates.contains(parsed)) {
          candidates.add(parsed);
        }
      }
    }

    if (candidates.isEmpty) {
      return const ParsedField.empty();
    }
    if (candidates.length > 1) {
      _addWarning(warnings, 'multiple_candidate_amounts');
      return ParsedField<Money>(
        value: candidates.last,
        confidence: 0.65,
        matchedSnippet: firstSnippet,
        ruleId: 'generic_amount_multiple',
      );
    }
    return ParsedField<Money>(
      value: candidates.single,
      confidence: 0.70,
      matchedSnippet: firstSnippet,
      ruleId: 'generic_amount_single',
    );
  }

  ParsedField<DateTime> _extractGenericDate(
    String text, {
    required String currencyCode,
    required List<String> warnings,
  }) {
    final cn = _cnDatePattern.firstMatch(text);
    if (cn != null) {
      final date = _tryBuildUtcDate(
        int.parse(cn.group(1)!),
        int.parse(cn.group(2)!),
        int.parse(cn.group(3)!),
      );
      if (date != null) {
        return ParsedField<DateTime>(
          value: date,
          confidence: 0.85,
          matchedSnippet: cn.group(0),
          ruleId: 'generic_cn_date',
        );
      }
    }
    return _extractEnglishDate(text, currencyCode: currencyCode, warnings: warnings);
  }

  // ---------------------------------------------------------------------------
  // Shared Date Validation & Category Inference
  // ---------------------------------------------------------------------------

  ParsedField<DateTime> _validateDate(
    ParsedField<DateTime> field, {
    required DateTime? clockNowUtc,
    required List<String> warnings,
  }) {
    final date = field.value;
    if (date == null || clockNowUtc == null) {
      return field;
    }

    final todayUtc = toUtcCalendarDate(clockNowUtc);
    if (date.isAfter(todayUtc.add(const Duration(days: 7)))) {
      _addWarning(warnings, 'date_in_future');
      return field.copyWith(confidence: math.min(field.confidence, 0.55));
    }
    final tenYearsAgo = DateTime.utc(todayUtc.year - 10, todayUtc.month, todayUtc.day);
    if (date.isBefore(tenYearsAgo)) {
      _addWarning(warnings, 'date_too_old');
      return field.copyWith(confidence: math.min(field.confidence, 0.60));
    }
    return field;
  }

  DateTime? _tryBuildUtcDate(int year, int month, int day) {
    if (year < 1990 || year > 2100 || month < 1 || month > 12 || day < 1) {
      return null;
    }
    final candidate = DateTime.utc(year, month, day);
    if (candidate.year != year || candidate.month != month || candidate.day != day) {
      return null;
    }
    return candidate;
  }

  ParsedField<ExpenseCategory> _inferCategory(String merchant, String fullText) {
    final lowerMerchant = merchant.toLowerCase();
    final lowerText = fullText.toLowerCase();

    final scores = <ExpenseCategory, int>{
      ExpenseCategory.transport: 0,
      ExpenseCategory.lodging: 0,
      ExpenseCategory.meal: 0,
      ExpenseCategory.telecom: 0,
      ExpenseCategory.office: 0,
    };

    for (final entry in _categoryKeywords.entries) {
      var score = 0;
      for (final keyword in entry.value) {
        if (lowerMerchant.contains(keyword)) {
          score += 2;
        }
        if (lowerText.contains(keyword)) {
          score += 1;
        }
      }
      scores[entry.key] = score;
    }

    // Explicit China VAT tax category headers (*住宿服务*, *餐饮服务*, *运输服务*, etc.) get priority.
    if (lowerText.contains('*住宿服务*')) {
      scores[ExpenseCategory.lodging] = (scores[ExpenseCategory.lodging] ?? 0) + 4;
    }
    if (lowerText.contains('*餐饮服务*')) {
      scores[ExpenseCategory.meal] = (scores[ExpenseCategory.meal] ?? 0) + 4;
    }
    if (lowerText.contains('*运输服务*') ||
        lowerText.contains('*客运服务*') ||
        lowerText.contains('*汽油*') ||
        lowerText.contains('*柴油*') ||
        lowerText.contains('*成品油*') ||
        lowerText.contains('*燃油*')) {
      scores[ExpenseCategory.transport] = (scores[ExpenseCategory.transport] ?? 0) + 4;
    }
    if (lowerText.contains('*电信服务*') || lowerText.contains('*通信服务*')) {
      scores[ExpenseCategory.telecom] = (scores[ExpenseCategory.telecom] ?? 0) + 4;
    }

    ExpenseCategory? winner;
    var bestScore = 0;
    for (final entry in scores.entries) {
      if (entry.value > bestScore) {
        bestScore = entry.value;
        winner = entry.key;
      }
    }

    if (winner != null && bestScore > 0) {
      return ParsedField<ExpenseCategory>(
        value: winner,
        confidence: 0.86,
        ruleId: 'category_keyword_score',
      );
    }

    return const ParsedField<ExpenseCategory>(
      value: ExpenseCategory.other,
      confidence: 0.40,
      ruleId: 'category_default_other',
    );
  }

  void _addWarning(List<String> warnings, String code) {
    if (!warnings.contains(code)) {
      warnings.add(code);
    }
  }

  static const Map<ExpenseCategory, List<String>> _categoryKeywords = {
    ExpenseCategory.transport: [
      '运输',
      '客运',
      '出行',
      '滴滴',
      '高德打车',
      '曹操出行',
      't3出行',
      '打车',
      '出租车',
      '航空',
      '机票',
      '铁路',
      '高铁',
      '火车',
      '停车',
      '高速',
      '通行费',
      '地铁',
      '天府通',
      '加油站',
      '汽油',
      '柴油',
      '成品油',
      '燃油',
      '中石化',
      '中石油',
      'uber',
      'lyft',
      'delta',
      'airlines',
      'airline',
      'taxi',
      'shinkansen',
      'rail',
      'parking',
      'transit',
      'travel',
    ],
    ExpenseCategory.lodging: [
      '住宿',
      '酒店',
      '宾馆',
      '旅馆',
      '民宿',
      '全季',
      '亚朵',
      '汉庭',
      '如家',
      '华住',
      'hotel',
      'marriott',
      'hilton',
      'hyatt',
      'airbnb',
      'resort',
      'room charge',
      'lodging',
      'hostel',
    ],
    ExpenseCategory.meal: [
      '餐饮',
      '餐费',
      '餐厅',
      '饭店',
      '咖啡',
      '星巴克',
      '瑞幸',
      '外卖',
      'cafe',
      'coffee',
      'restaurant',
      'bistro',
      'bakery',
      'latte',
      'sandwich',
      'diner',
      'kitchen',
      'pret a manger',
      'starbucks',
    ],
    ExpenseCategory.telecom: [
      '电信',
      '通信',
      '通讯',
      '中国移动',
      '中国联通',
      '宽带',
      '话费',
      'vodafone',
      'verizon',
      't-mobile',
      'telecom',
      'broadband',
    ],
    ExpenseCategory.office: [
      '办公',
      '文具',
      '耗材',
      '快递',
      '顺丰',
      '软件',
      '云服务',
      'aws',
      'openai',
      'github',
      'staples',
      'fedex',
      'dhl',
      'office',
    ],
  };
}
