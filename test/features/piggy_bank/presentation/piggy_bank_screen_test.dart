import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/piggy_bank/piggy_bank.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final DateTime _fixedNowUtc = DateTime.utc(2026, 12, 28, 10, 0);

Widget _wrapPiggyApp({
  required AppDatabase db,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
      ledgerClockProvider.overrideWithValue(() => _fixedNowUtc),
      ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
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
      home: const PiggyBankScreen(),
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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('PiggyBankScreen', () {
    testWidgets(
      'creates jar, deposits money, blocks insufficient spend, spends with alsoLogExpense, and shows jar activity',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();

        try {
          await tester.pumpWidget(
            _wrapPiggyApp(db: db, locale: const Locale('en')),
          );
          await tester.pumpAndSettle();

          // Wrapped in DynamicGlassBackdrop with hero card & empty state.
          expect(find.byType(DynamicGlassBackdrop), findsOneWidget);
          expect(find.byKey(const Key('piggy_hero_card')), findsOneWidget);
          expect(
            find.byKey(const Key('piggy_total_saved_amount')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('piggy_empty_state')), findsOneWidget);
          expect(find.text('No savings jars yet'), findsOneWidget);

          // 1. Create a new jar via top-right '+' button.
          await tester.tap(find.byKey(const Key('piggy_new_jar_button')));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('piggy_jar_name_field')),
            'Travel Fund',
          );
          await tester.enterText(
            find.byKey(const Key('piggy_jar_target_field')),
            '1000',
          );
          await tester.tap(find.byKey(const Key('piggy_jar_save_button')));
          await tester.pumpAndSettle();

          // Jar appears on screen.
          expect(find.text('Travel Fund'), findsOneWidget);
          expect(find.text('1 jars'), findsOneWidget);
          expect(find.textContaining('0% of goal'), findsOneWidget);

          final jars = await tester.runAsync(
            () => db.piggyBankDao.getAllJars(),
          );
          expect(jars, hasLength(1));
          final jarId = jars!.first.id;

          // 2. Deposit ¥350.50 into the jar.
          await tester.tap(find.byKey(Key('piggy_deposit_$jarId')));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('piggy_deposit_amount_field')),
            '350.50',
          );
          await tester.enterText(
            find.byKey(const Key('piggy_deposit_note_field')),
            'Monthly save',
          );
          await tester.tap(find.byKey(const Key('piggy_deposit_submit_button')));
          await tester.pumpAndSettle();

          // Balance & total saved roll up to ¥350.50 and progress becomes 35%.
          expect(find.text('¥350.50'), findsAtLeastNWidgets(2));
          expect(find.textContaining('35% of goal'), findsOneWidget);

          // 3. Attempt spend > balance (¥999) -> inline insufficient balance guard!
          await tester.tap(find.byKey(Key('piggy_spend_$jarId')));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('piggy_spend_amount_field')),
            '999',
          );
          final spendSubmitBtn = find.byKey(
            const Key('piggy_spend_submit_button'),
          );
          await tester.ensureVisible(spendSubmitBtn);
          await tester.pumpAndSettle();
          await tester.tap(spendSubmitBtn);
          await tester.pumpAndSettle();

          expect(find.text('Insufficient jar balance'), findsOneWidget);

          // 4. Spend ¥50.50 with alsoLogExpense enabled (default true).
          final logExpenseSwitch = tester.widget<SwitchListTile>(
            find.byKey(const Key('piggy_also_log_expense_switch')),
          );
          expect(logExpenseSwitch.value, isTrue);

          await tester.enterText(
            find.byKey(const Key('piggy_spend_amount_field')),
            '50.50',
          );
          await tester.enterText(
            find.byKey(const Key('piggy_spend_note_field')),
            'Airport coffee',
          );
          await tester.ensureVisible(spendSubmitBtn);
          await tester.pumpAndSettle();
          await tester.tap(spendSubmitBtn);
          await tester.pumpAndSettle();

          // Balance deducts to ¥300.00 (30% of ¥1,000 goal).
          expect(find.text('¥300.00'), findsAtLeastNWidgets(2));
          expect(find.textContaining('30% of goal'), findsOneWidget);

          // Linked expense transaction persisted to ledger_transactions.
          final ledgerTxs = await tester.runAsync(
            () => db.ledgerDao.getAllTransactions(),
          );
          expect(ledgerTxs, hasLength(1));
          expect(ledgerTxs!.first.amountMinor, 5050);
          expect(ledgerTxs.first.merchant, 'Airport coffee');

          // 5. Tap jar card -> opens frosted Detail & Activity Sheet with history.
          await tester.tap(find.byKey(Key('piggy_jar_card_$jarId')));
          await tester.pumpAndSettle();

          expect(find.text('Jar Activity'), findsOneWidget);
          expect(find.text('Monthly save'), findsOneWidget);
          expect(find.text('Airport coffee'), findsOneWidget);
          expect(find.text('+¥350.50'), findsOneWidget);
          expect(find.text('-¥50.50'), findsOneWidget);

          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'renders cleanly in Light and Dark themes at 360dp + 2.0x text scale with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final themeMode in const <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final db = AppDatabase.inMemory();
          try {
            final container = ProviderContainer(
              overrides: <Override>[
                appDatabaseProvider.overrideWithValue(db),
                ledgerClockProvider.overrideWithValue(() => _fixedNowUtc),
                ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
              ],
            );
            addTearDown(container.dispose);

            await tester.runAsync(() async {
              final service = container.read(piggyBankServiceProvider);
              final jar = await service.createJar(
                name: '心愿旅行基金',
                targetAmountMinor: 500000,
                currency: 'CNY',
              );
              await service.depositToJar(
                jarId: jar.id,
                amountMinor: 125000,
                currency: 'CNY',
                occurredAtUtc: _fixedNowUtc,
                title: '自动攒',
              );
            });

            await tester.pumpWidget(
              _wrapPiggyApp(
                db: db,
                themeMode: themeMode,
                locale: themeMode == ThemeMode.light
                    ? const Locale('zh')
                    : const Locale('en'),
                textScale: 2.0,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Open Deposit sheet at 360dp + 2.0x and verify zero overflow.
            final jars = await tester.runAsync(
              () => db.piggyBankDao.getAllJars(),
            );
            final jarId = jars!.first.id;
            final depositBtn = find.byKey(Key('piggy_deposit_$jarId'));
            await tester.scrollUntilVisible(
              depositBtn,
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.tap(depositBtn);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            Navigator.of(tester.element(find.byType(PiggyBankScreen))).pop();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          } finally {
            await _tearDownDriftWidgetTree(tester, db);
          }
        }
      },
    );
  });
}
