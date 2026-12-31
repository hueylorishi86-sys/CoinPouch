/// Domain + data barrel for CoinPouch's offline 1-tap bill statement import
/// pipeline (`docs/BILL_IMPORT_SPEC.md`).
library;

// Data
export 'data/bill_import_providers.dart';
export 'data/bill_import_service_impl.dart';
export 'data/mlkit_pdf_bill_extractor.dart';

// Domain
export 'domain/alipay_bill_parser.dart';
export 'domain/bank_statement_parser.dart';
export 'domain/bill_category_classifier.dart';
export 'domain/bill_deduplicator.dart';
export 'domain/bill_encoding_decoder.dart';
export 'domain/bill_import_models.dart';
export 'domain/bill_parser_registry.dart';
export 'domain/csv_table_reader.dart';
export 'domain/latent_subscription_detector.dart';
export 'domain/pdf_bank_statement_parser.dart';
export 'domain/wechat_bill_parser.dart';
export 'domain/xlsx_table_reader.dart';

// Presentation
export 'presentation/bill_category_picker_sheet.dart';
export 'presentation/bill_import_screen.dart';
export 'presentation/bill_import_ui_helpers.dart';
export 'presentation/manual_column_mapping_sheet.dart';
