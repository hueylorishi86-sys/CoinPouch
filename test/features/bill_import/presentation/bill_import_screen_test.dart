import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:coinpouch/app/app.dart';
import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/share_intent_channel.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/bill_import/bill_import.dart';
import 'package:coinpouch/features/dashboard/presentation/quick_capture_sheet.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/presentation/ledger_screen.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:coinpouch/features/settings/presentation/settings_screen.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:coinpouch/features/subscriptions/data/subscription_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

// -----------------------------------------------------------------------------
// Fixtures & Test Doubles
// -----------------------------------------------------------------------------

final DateTime _fixedNowUtc = DateTime.utc(2026, 12, 28, 10, 0);

Uint8List _wechatCsvBytes() {
  const csv = '\uFEFF微信支付账单明细,,,,,,,,,\n'
      '微信昵称：[测试用户],,,,,,,,,\n'
      '起始时间：[2026-10-01 00:00:00] 终止时间：[2026-12-28 23:59:59],,,,,,,,,\n'
      '----------------------微信支付账单明细列表--------------------,,,,,,,,,\n'
      '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\n'
      '2026-12-20 09:15:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.50,零钱,支付成功,420000231001\t,M1001\t,/\n'
      '2026-12-19 18:30:00,商户消费,盒马鲜生,生鲜蔬果,支出,¥50.00,招商银行储蓄卡(1234),已退款(￥12.50),420000231002\t,M1002\t,/\n'
      '2026-12-18 11:00:00,零钱提现,零钱提现,/,/,¥200.00,零钱,已到账,420000231003\t,M1003\t,/\n'
      '2026-12-20 09:15:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.50,零钱,支付成功,420000231001\t,M1001\t,/\n'
      '2026-10-15 08:00:00,商户消费,哔哩哔哩大会员,大会员连续包月,支出,¥25.00,零钱,支付成功,420000231010\t,M1010\t,自动续费\n'
      '2026-11-15 08:00:00,商户消费,哔哩哔哩大会员,大会员连续包月,支出,¥25.00,零钱,支付成功,420000231011\t,M1011\t,自动续费\n'
      '2026-12-15 08:00:00,商户消费,哔哩哔哩大会员,大会员连续包月,支出,¥25.00,零钱,支付成功,420000231012\t,M1012\t,自动续费\n';
  return Uint8List.fromList(utf8.encode(csv));
}

Uint8List _unrecognizedCustomCsvBytes() {
  const csv = 'ColA,ColB,ColC\n'
      '2026-12-22,-42.50,Blue Bottle Coffee\n'
      '2026-12-23,500.00,Quarterly Bonus\n';
  return Uint8List.fromList(utf8.encode(csv));
}

Uint8List _zipArchiveBytes() {
  return Uint8List.fromList(<int>[
    0x50,
    0x4B,
    0x03,
    0x04,
    0x14,
    0x00,
    0x01,
    0x00,
    0x08,
    0x00,
  ]);
}

final class _FakeBillFilePicker implements BillFilePickerPort {
  _FakeBillFilePicker(this.queue);

  final List<PickedBillFile?> queue;
  int _cursor = 0;

  @override
  Future<PickedBillFile?> pickBillFile() async {
    if (_cursor >= queue.length) {
      return null;
    }
    return queue[_cursor++];
  }
}

final class _NoopNotificationScheduler implements NotificationSchedulerPort {
  const _NoopNotificationScheduler();

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {}
}

final class _InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

final class _UnsupportedBiometricAdapter implements BiometricAuthAdapter {
  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async => false;

  @override
  Future<bool> canCheckBiometrics() async => false;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => const [];

  @override
  Future<bool> isDeviceSupported() async => false;
}

final class _FakeShareIntentChannel extends ShareIntentChannel {
  final StreamController<List<SharedAttachmentFile>> _controller =
      StreamController<List<SharedAttachmentFile>>.broadcast();

  void emit(List<SharedAttachmentFile> files) => _controller.add(files);

  @override
  Future<List<SharedAttachmentFile>> getInitialSharedFiles() async => const [];

  @override
  Stream<List<SharedAttachmentFile>> watchSharedFiles() => _controller.stream;

  Future<void> dispose() => _controller.close();
}

Widget _wrapBillImportApp({
  required AppDatabase db,
  required Widget home,
  BillFilePickerPort? filePicker,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('zh'),
  double textScale = 1.0,
  List<Override> extraOverrides = const <Override>[],
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
      ledgerClockProvider.overrideWithValue(() => _fixedNowUtc),
      ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
      notificationSchedulerProvider.overrideWithValue(
        const _NoopNotificationScheduler(),
      ),
      if (filePicker != null)
        billFilePickerProvider.overrideWithValue(filePicker),
      ...extraOverrides,
    ],
    child: MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: home,
    ),
  );
}

Future<void> _tearDownDriftWidgetTree(
  WidgetTester tester,
  AppDatabase db,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  await tester.runAsync(db.close);
}

void _expectNoOverflowOrException(WidgetTester tester) {
  final error = tester.takeException();
  if (error != null) {
    debugPrint(error is FlutterError ? error.toStringDeep() : '$error');
  }
  expect(error, isNull);
}

// -----------------------------------------------------------------------------
// IMP-24 Widget Tests
// -----------------------------------------------------------------------------

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('IMP-24 BillImportScreen & Entry-Point Widget Tests', () {
    testWidgets(
      'WeChat CSV E2E: guide accordion -> preview tabs + inline category edit -> commit -> latent sub 1-tap add -> batch history 1-tap undo',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final navigated = <String>[];
        final picker = _FakeBillFilePicker(<PickedBillFile?>[
          PickedBillFile(
            filename: '微信支付账单(20261001-20261228).csv',
            bytes: _wechatCsvBytes(),
          ),
        ]);

        try {
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              filePicker: picker,
              locale: const Locale('zh'),
              home: BillImportScreen(
                onNavigate: (loc, {bool push = true}) => navigated.add(loc),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Step 1: offline hero + guide accordion + empty batch history
          expect(
            find.byKey(const ValueKey('bill_import_hero_card')),
            findsOneWidget,
          );
          expect(find.text('100% 本地离线解析，账单文件绝不上传云端'), findsOneWidget);
          expect(find.text('选择账单文件 (.csv / .xlsx / .pdf)'), findsOneWidget);

          // Expand export guide accordion
          await tester.tap(
            find.byKey(const ValueKey('bill_import_guide_toggle')),
          );
          await tester.pumpAndSettle();
          expect(find.text('微信支付'), findsOneWidget);
          expect(find.text('支付宝'), findsOneWidget);
          expect(find.text('银行卡与信用卡流水'), findsOneWidget);

          // Pick WeChat CSV -> transitions to Step 2 preview
          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_file_cta')),
          );
          await tester.pumpAndSettle();

          // Step 2 summary strip + 4 tabs (All / Ready / Skipped / Duplicates)
          expect(
            find.byKey(const ValueKey('bill_import_preview_summary')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('bill_import_tab_all')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('bill_import_tab_ready')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('bill_import_tab_skipped')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('bill_import_tab_duplicate')),
            findsOneWidget,
          );

          // Ready tab shows 5 rows (Luckin + Hema partial refund + 3 Bilibili)
          expect(find.text('待导入 (5)'), findsAtLeastNWidgets(1));
          expect(find.text('瑞幸咖啡'), findsOneWidget);
          expect(find.text('盒马鲜生'), findsOneWidget);
          expect(find.text('已自动扣减部分退款'), findsOneWidget);
          expect(find.text('-¥37.50'), findsOneWidget);

          // Switch to Skipped tab -> verify neutral transfer badge
          await tester.tap(
            find.byKey(const ValueKey('bill_import_tab_skipped')),
          );
          await tester.pumpAndSettle();
          expect(find.text('零钱提现'), findsOneWidget);
          expect(find.text('中性交易 / 不计收支'), findsOneWidget);

          // Switch to Duplicates tab -> verify in-file duplicate badge
          final dupTab = find.byKey(const ValueKey('bill_import_tab_duplicate'));
          await tester.ensureVisible(dupTab);
          await tester.pumpAndSettle();
          await tester.tap(dupTab);
          await tester.pumpAndSettle();
          expect(find.text('文件内重复记录'), findsOneWidget);

          // Return to Ready tab & override category of Luckin Coffee (row_0) to Shopping
          final readyTab = find.byKey(const ValueKey('bill_import_tab_ready'));
          await tester.ensureVisible(readyTab);
          await tester.pumpAndSettle();
          await tester.tap(readyTab);
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('bill_import_cat_pill_row_0')),
          );
          await tester.pumpAndSettle();
          expect(find.text('调整分类'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('bill_cat_option_shopping')),
          );
          await tester.pumpAndSettle();

          // Commit import (5 ready entries)
          expect(find.text('一键导入 5 笔'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('bill_import_commit_cta')));
          await tester.pumpAndSettle();

          // Step 3: Success summary + Latent subscription discovery!
          expect(
            find.byKey(const ValueKey('bill_import_result_card')),
            findsOneWidget,
          );
          expect(find.text('账单导入完成'), findsOneWidget);
          expect(find.text('已导入 5 笔 · 跳过 1 笔 · 去重 1 笔'), findsOneWidget);

          // Verify category override persisted to DB
          final allTxRows = await tester.runAsync(
            () => db.ledgerDao.getAllTransactions(),
          );
          expect(allTxRows, hasLength(5));
          final luckinRow = allTxRows!.firstWhere(
            (r) => r.merchant == '瑞幸咖啡',
          );
          expect(luckinRow.category, LedgerCategory.shopping);

          // Verify latent subscription detected and add in 1 tap!
          expect(
            find.byKey(const ValueKey('bill_import_latent_subs_section')),
            findsOneWidget,
          );
          expect(find.text('发现 1 个疑似自动续费'), findsOneWidget);
          final addRadarBtn = find.text('加入订阅雷达');
          await tester.scrollUntilVisible(
            addRadarBtn,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(addRadarBtn);
          await tester.pumpAndSettle();
          expect(find.text('已加入'), findsOneWidget);

          // Verify real Subscription persisted in SQLCipher DB
          final savedSubs = await tester.runAsync(() async {
            final container = ProviderScope.containerOf(
              tester.element(find.byType(BillImportScreen)),
            );
            return container
                .read(subscriptionRepositoryProvider)
                .getAllSubscriptions();
          });
          expect(savedSubs, hasLength(1));

          // Verify View in Ledger CTA navigates to /ledger
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('bill_import_view_ledger_cta')),
            -200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(
            find.byKey(const ValueKey('bill_import_view_ledger_cta')),
          );
          await tester.pumpAndSettle();
          expect(navigated, contains(AppRoutePaths.ledger));

          // Return to Step 1 -> verify batch history renders & 1-tap undo works!
          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_another_action')),
          );
          await tester.pumpAndSettle();

          final batches = await tester.runAsync(
            () => db.ledgerDao.getAllImportBatches(),
          );
          expect(batches, hasLength(1));
          final batchId = batches!.first.id;

          final undoBtn = find.byKey(
            ValueKey('bill_import_undo_batch_$batchId'),
          );
          await tester.scrollUntilVisible(
            undoBtn,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(undoBtn);
          await tester.pumpAndSettle();
          await tester.tap(undoBtn);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bill_import_undo_dialog')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey('bill_import_undo_confirm_btn')),
          );
          await tester.pumpAndSettle();

          expect(find.text('已撤回 5 笔导入流水'), findsOneWidget);
          final remainingTxs = await tester.runAsync(
            () => db.ledgerDao.getAllTransactions(),
          );
          expect(remainingTxs, isEmpty);
          final remainingBatches = await tester.runAsync(
            () => db.ledgerDao.getAllImportBatches(),
          );
          expect(remainingBatches, isEmpty);

          _expectNoOverflowOrException(tester);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'displays friendly inline error card for unextracted .zip archive',
      (tester) async {
        final db = AppDatabase.inMemory();
        final picker = _FakeBillFilePicker(<PickedBillFile?>[
          PickedBillFile(
            filename: 'wechat_bill_2026.zip',
            bytes: _zipArchiveBytes(),
          ),
        ]);

        try {
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              filePicker: picker,
              locale: const Locale('zh'),
              home: const BillImportScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_file_cta')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bill_import_error_card')),
            findsOneWidget,
          );
          expect(
            find.textContaining('请先解压 .zip 压缩包'),
            findsOneWidget,
          );
          _expectNoOverflowOrException(tester);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'unrecognized CSV headers open ManualColumnMappingSheet and re-parse on apply',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final picker = _FakeBillFilePicker(<PickedBillFile?>[
          PickedBillFile(
            filename: 'custom_bank_export.csv',
            bytes: _unrecognizedCustomCsvBytes(),
          ),
        ]);

        try {
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              filePicker: picker,
              locale: const Locale('en'),
              home: const BillImportScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_file_cta')),
          );
          await tester.pumpAndSettle();

          // ManualColumnMappingSheet is shown with sample preview rows
          expect(
            find.byKey(const ValueKey('bill_import_manual_mapping_sheet')),
            findsOneWidget,
          );
          expect(find.text('Map Columns Manually'), findsOneWidget);
          expect(find.text('Blue Bottle Coffee'), findsOneWidget);

          // Apply default Col 1 (Date) / Col 2 (Amount) / Col 3 (Merchant)
          final applyBtn = find.byKey(
            const ValueKey('bill_import_manual_apply_cta'),
          );
          final verticalScroll = find
              .descendant(
                of: find.byKey(
                  const ValueKey('bill_import_manual_mapping_sheet'),
                ),
                matching: find.byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          await tester.scrollUntilVisible(
            applyBtn,
            300,
            scrollable: verticalScroll,
          );
          await tester.ensureVisible(applyBtn);
          await tester.pumpAndSettle();
          await tester.tap(applyBtn);
          await tester.pumpAndSettle();

          // Transitions directly to standard Step 2 preview with 2 parsed rows
          expect(
            find.byKey(const ValueKey('bill_import_preview_summary')),
            findsOneWidget,
          );
          expect(find.text('Blue Bottle Coffee'), findsOneWidget);
          expect(find.text('Quarterly Bonus'), findsOneWidget);
          expect(find.text('Import 2 Entries'), findsOneWidget);
          _expectNoOverflowOrException(tester);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'auto-loads SharedBillFilePayload on first frame and wires all 4 entry points + Share routing',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync(
          'coinpouch_bill_share_test_',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        final sharedPath = p.join(tempDir.path, 'shared_wechat.csv');
        File(sharedPath).writeAsBytesSync(_wechatCsvBytes());

        final db = AppDatabase.inMemory();
        try {
          // 1. Direct initialSharedFile auto-parse
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              locale: const Locale('en'),
              home: BillImportScreen(
                initialSharedFile: SharedBillFilePayload(
                  file: SharedAttachmentFile(
                    path: sharedPath,
                    mimeType: 'text/csv',
                    originalName: 'shared_wechat.csv',
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bill_import_preview_summary')),
            findsOneWidget,
          );
          expect(find.text('WeChat Pay'), findsAtLeastNWidgets(1));
          expect(find.text('Import 5 Entries'), findsOneWidget);

          // 2. Entry point: QuickCaptureSheet tile -> /bill-import
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          String? pickedLocation;
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              locale: const Locale('zh'),
              home: Scaffold(
                body: QuickCaptureSheet(
                  onSelectLocation: (loc) => pickedLocation = loc,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('quick_capture_bill_import')),
          );
          await tester.pumpAndSettle();
          expect(pickedLocation, AppRoutePaths.billImport);

          // 3. Entry point: LedgerScreen top bar/month row button -> /bill-import
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          String? ledgerNavTarget;
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              locale: const Locale('zh'),
              home: LedgerScreen(
                onNavigate: (loc, {bool push = true, Object? extra}) =>
                    ledgerNavTarget = loc,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('ledger_import_bills_button')),
          );
          await tester.pumpAndSettle();
          expect(ledgerNavTarget, AppRoutePaths.billImport);

          // 4. Entry point: SettingsScreen tile -> opens BillImportScreen
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          final lockService = AppLockService(
            secureStore: _InMemorySecureStore(),
            biometricAdapter: _UnsupportedBiometricAdapter(),
            pbkdf2Iterations: 1000,
          );
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                appLockServiceProvider.overrideWithValue(lockService),
                workModeStorageProvider.overrideWithValue(
                  InMemoryWorkModeStorage(),
                ),
              ],
              home: const SettingsScreen(),
            ),
          );
          await tester.pumpAndSettle();
          final settingsBillTile = find.byKey(
            const ValueKey('settings_bill_import_tile'),
          );
          await tester.scrollUntilVisible(
            settingsBillTile,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(settingsBillTile);
          await tester.pumpAndSettle();
          expect(settingsBillTile, findsOneWidget);
          expect(find.text('账单导入与批次管理'), findsOneWidget);
          await tester.tap(settingsBillTile);
          await tester.pumpAndSettle();
          expect(find.byType(BillImportScreen), findsOneWidget);

          // 5. Android Share Intent routing in CoinPouchApp (.csv -> /bill-import)
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          final shareFake = _FakeShareIntentChannel();
          addTearDown(shareFake.dispose);
          final router = createAppRouter(
            initialLocation: AppRoutePaths.dashboard,
          );
          addTearDown(router.dispose);

          await tester.pumpWidget(
            ProviderScope(
              retry: (_, _) => null,
              overrides: <Override>[
                appDatabaseProvider.overrideWithValue(db),
                ledgerClockProvider.overrideWithValue(() => _fixedNowUtc),
                ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
                notificationSchedulerProvider.overrideWithValue(
                  const _NoopNotificationScheduler(),
                ),
                appLockServiceProvider.overrideWithValue(lockService),
                onboardingStorageProvider.overrideWithValue(
                  InMemoryOnboardingStorage(initialCompleted: true),
                ),
                workModeStorageProvider.overrideWithValue(
                  InMemoryWorkModeStorage(),
                ),
                shareIntentChannelProvider.overrideWithValue(shareFake),
                appRouterProvider.overrideWithValue(router),
              ],
              child: const CoinPouchApp(
                enableAppLock: false,
                enableStartupReconciliation: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          shareFake.emit(<SharedAttachmentFile>[
            SharedAttachmentFile(
              path: sharedPath,
              mimeType: 'text/csv',
              originalName: 'shared_wechat.csv',
            ),
          ]);
          await tester.pump();
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
          expect(find.byType(BillImportScreen), findsOneWidget);
          expect(
            find.byKey(const ValueKey('bill_import_preview_summary')),
            findsOneWidget,
          );
          _expectNoOverflowOrException(tester);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'renders cleanly with zero overflow in Light & Dark themes at 360dp + 2.0x text scale across all 3 steps',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final themeMode in const <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final db = AppDatabase.inMemory();
          final picker = _FakeBillFilePicker(<PickedBillFile?>[
            PickedBillFile(
              filename: 'wechat_360dp.csv',
              bytes: _wechatCsvBytes(),
            ),
          ]);

          try {
            await tester.pumpWidget(
              _wrapBillImportApp(
                db: db,
                filePicker: picker,
                themeMode: themeMode,
                locale: themeMode == ThemeMode.light
                    ? const Locale('zh')
                    : const Locale('en'),
                textScale: 2.0,
                home: const BillImportScreen(),
              ),
            );
            await tester.pumpAndSettle();
            _expectNoOverflowOrException(tester);

            // Expand export guide at 360dp + 2.0x text scale
            final guideToggle = find.byKey(
              const ValueKey('bill_import_guide_toggle'),
            );
            await tester.scrollUntilVisible(
              guideToggle,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.ensureVisible(guideToggle);
            await tester.pumpAndSettle();
            await tester.tap(guideToggle);
            await tester.pumpAndSettle();
            _expectNoOverflowOrException(tester);

            // Scroll back to pick file CTA -> Step 2 preview at 360dp + 2.0x
            final pickCta = find.byKey(
              const ValueKey('bill_import_pick_file_cta'),
            );
            await tester.scrollUntilVisible(
              pickCta,
              -200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.ensureVisible(pickCta);
            await tester.pumpAndSettle();
            await tester.tap(pickCta);
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('bill_import_preview_summary')),
              findsOneWidget,
            );
            _expectNoOverflowOrException(tester);

            // Commit -> Step 3 summary + latent subscription card at 360dp + 2.0x
            await tester.tap(
              find.byKey(const ValueKey('bill_import_commit_cta')),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('bill_import_result_card')),
              findsOneWidget,
            );
            _expectNoOverflowOrException(tester);
          } finally {
            await _tearDownDriftWidgetTree(tester, db);
          }
        }
      },
    );

    testWidgets(
      'shows live PDF page progress while extracting and transitions to preview with PDF badge',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final gate = Completer<List<PdfBillPage>>();
        void Function(int, int)? emitProgress;

        final picker = _FakeBillFilePicker(<PickedBillFile?>[
          PickedBillFile(
            filename: '中国工商银行借记账户历史明细.pdf',
            bytes: Uint8List.fromList(utf8.encode('%PDF-1.7\nfake')),
          ),
        ]);
        final extractor = _ControllablePdfExtractor(
          onExtract: (onProgress) {
            emitProgress = onProgress;
            return gate.future;
          },
        );

        try {
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              filePicker: picker,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                pdfBillTextExtractorProvider.overrideWithValue(extractor),
              ],
              home: const BillImportScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_file_cta')),
          );
          await tester.pump();
          await tester.pump();

          expect(emitProgress, isNotNull);
          emitProgress!(2, 4);
          await tester.pump();

          expect(find.text('正在离线识别第 2 / 4 页…'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('bill_import_pdf_progress_bar')),
            findsOneWidget,
          );

          gate.complete(const <PdfBillPage>[
            PdfBillPage(
              pageNumber: 1,
              rawText: '''
中国工商银行借记账户历史明细（电子版）
交易日期 | 账号 | 储种 | 序号 | 币种 | 钞汇 | 摘要 | 地区 | 收入/支出金额 | 余额 | 对方户名 | 对方账号 | 渠道
2026-11-21 11:12:06 | 4402253001121403158 | 活期 | 00001 | 人民币 | 钞 | 消费 | 4402 | -56.70 | 7.56 | Steam | 2088****7517 | 快捷支付
''',
            ),
          ]);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bill_import_preview_summary')),
            findsOneWidget,
          );
          expect(find.text('工商银行'), findsAtLeastNWidgets(1));
          expect(find.text('PDF'), findsAtLeastNWidgets(1));
          expect(find.text('Steam'), findsOneWidget);
          expect(find.text('-¥56.70'), findsOneWidget);
          _expectNoOverflowOrException(tester);
        } finally {
          if (!gate.isCompleted) {
            gate.complete(const <PdfBillPage>[]);
          }
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'shows Piggy Bank detection banner, row badge, and Step 3 piggy pill for Alipay Xiaohebao rows',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        const alipayPiggyCsv =
            '\uFEFF支付宝交易记录明细查询,,,,,,,,,\n'
            '------------------------------------------------------------------------------------\n'
            '交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注\n'
            '2026-12-21 08:00:00,投资理财,支付宝小荷包,/,小荷包-自动攒(私房钱),不计收支,200.00,招商银行储蓄卡,交易成功,202612210001\t,M01\t,\n'
            '2026-12-22 12:30:00,餐饮美食,瑞幸咖啡,/,拿铁,不计收支,18.00,支付宝小荷包(私房钱),交易成功,202612220002\t,M02\t,\n';

        final db = AppDatabase.inMemory();
        final picker = _FakeBillFilePicker(<PickedBillFile?>[
          PickedBillFile(
            filename: 'alipay_piggy_202612.csv',
            bytes: Uint8List.fromList(utf8.encode(alipayPiggyCsv)),
          ),
        ]);

        try {
          await tester.pumpWidget(
            _wrapBillImportApp(
              db: db,
              filePicker: picker,
              locale: const Locale('zh'),
              home: const BillImportScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('bill_import_pick_file_cta')),
          );
          await tester.pumpAndSettle();

          // Step 2 Preview shows Piggy Bank detection banner + per-row badge.
          expect(
            find.byKey(const ValueKey('bill_import_piggy_banner')),
            findsOneWidget,
          );
          expect(
            find.text('自动识别存钱罐记录 2 笔（存入 1 · 消费/转出 1）'),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('bill_import_piggy_badge_row_0')),
            findsOneWidget,
          );
          expect(find.textContaining('存钱罐'), findsAtLeastNWidgets(2));

          // Commit -> Step 3 Summary displays synced piggy-bank entries pill.
          await tester.tap(
            find.byKey(const ValueKey('bill_import_commit_cta')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bill_import_result_piggy_pill')),
            findsOneWidget,
          );
          expect(find.text('存钱罐 · 2 笔'), findsOneWidget);
          _expectNoOverflowOrException(tester);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );
  });
}

final class _ControllablePdfExtractor implements PdfBillTextExtractor {
  const _ControllablePdfExtractor({required this.onExtract});

  final Future<List<PdfBillPage>> Function(
    void Function(int currentPage, int totalPages)? onProgress,
  )
  onExtract;

  @override
  Future<List<PdfBillPage>> extractPages(
    Uint8List pdfBytes, {
    void Function(int currentPage, int totalPages)? onProgress,
  }) => onExtract(onProgress);
}
