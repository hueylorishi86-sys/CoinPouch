import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/providers/visual_preferences_provider.dart';
import 'package:coinpouch/app/router/app_shell_scaffold.dart';
import 'package:coinpouch/app/theme/coinpouch_icons.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:coinpouch/features/settings/presentation/settings_screen.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapTestApp({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
  bool glassEffectEnabled = true,
  bool bookingSuccessFeedbackEnabled = true,
  Locale locale = const Locale('zh'),
  Size size = const Size(390, 844),
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? CoinPouchTheme.light,
    builder: (context, home) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(
          size: size,
          disableAnimations: disableAnimations,
        ),
        child: CoinPouchGlassScope(
          glassEffectEnabled: glassEffectEnabled,
          bookingSuccessFeedbackEnabled: bookingSuccessFeedbackEnabled,
          child: home ?? const SizedBox.shrink(),
        ),
      );
    },
    home: Scaffold(
      body: Center(child: child),
    ),
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Task 3 UI Trio — TactilePressScale spring motion', () {
    testWidgets(
      'uses 0.97 default pressedScale, animates press/release with spring, and settles cleanly',
      (tester) async {
        const widget = TactilePressScale(
          child: SizedBox(
            key: ValueKey('tactile_target'),
            width: 120,
            height: 48,
            child: Center(child: Text('Press')),
          ),
        );
        expect(widget.pressedScale, 0.97);

        await tester.pumpWidget(_wrapTestApp(child: widget));
        await tester.pumpAndSettle();

        final center = tester.getCenter(find.byKey(const ValueKey('tactile_target')));
        final gesture = await tester.startGesture(center);
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Press'), findsOneWidget);
      },
    );

    testWidgets(
      'honors disableAnimations: true without visual lag or pending timers',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            disableAnimations: true,
            child: const TactilePressScale(
              child: SizedBox(
                key: ValueKey('tactile_reduced_motion'),
                width: 120,
                height: 48,
                child: Center(child: Text('Reduced')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final center = tester.getCenter(
          find.byKey(const ValueKey('tactile_reduced_motion')),
        );
        final gesture = await tester.startGesture(center);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Reduced'), findsOneWidget);
      },
    );
  });

  group('Task 3 UI Trio — SettingsScreen visual preference switches', () {
    Future<void> disposeDb(WidgetTester tester, AppDatabase db) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      await tester.runAsync(db.close);
    }

    testWidgets(
      'toggles and persists liquid glass and booking feedback switches via InMemoryVisualPreferencesStorage',
      (tester) async {
        final db = AppDatabase.inMemory();
        final visualStorage = InMemoryVisualPreferencesStorage();
        final overrides = <Override>[
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 20)),
          workModeStorageProvider.overrideWithValue(InMemoryWorkModeStorage()),
          backupReminderStorageProvider.overrideWithValue(
            InMemoryBackupReminderStorage(initialRecord: null),
          ),
          visualPreferencesStorageProvider.overrideWithValue(visualStorage),
        ];

        await tester.pumpWidget(
          ProviderScope(
            retry: (retryCount, error) => null,
            overrides: overrides,
            child: MaterialApp(
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: CoinPouchTheme.light,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final glassFinder = find.byKey(
          const ValueKey('settings_glass_effect_switch'),
        );
        final feedbackFinder = find.byKey(
          const ValueKey('settings_booking_feedback_switch'),
        );

        await tester.scrollUntilVisible(
          glassFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(glassFinder, findsOneWidget);
        expect(tester.widget<SwitchListTile>(glassFinder).value, isTrue);

        await tester.tap(glassFinder);
        await tester.pumpAndSettle();

        expect(tester.widget<SwitchListTile>(glassFinder).value, isFalse);
        final afterGlass = await visualStorage.read();
        expect(afterGlass?.glassEffectEnabled, isFalse);

        await tester.scrollUntilVisible(
          feedbackFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(feedbackFinder, findsOneWidget);
        expect(tester.widget<SwitchListTile>(feedbackFinder).value, isTrue);

        await tester.tap(feedbackFinder);
        await tester.pumpAndSettle();

        expect(tester.widget<SwitchListTile>(feedbackFinder).value, isFalse);
        final afterFeedback = await visualStorage.read();
        expect(afterFeedback?.bookingSuccessFeedbackEnabled, isFalse);

        await disposeDb(tester, db);
      },
    );

    testWidgets(
      'displays auto-degraded subtitle when autoDegradedForFps is true',
      (tester) async {
        final db = AppDatabase.inMemory();
        final visualStorage = InMemoryVisualPreferencesStorage(
          const VisualPreferencesState(
            isLoaded: true,
            glassEffectEnabled: false,
            autoDegradedForFps: true,
            bookingSuccessFeedbackEnabled: true,
          ),
        );
        final overrides = <Override>[
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 20)),
          workModeStorageProvider.overrideWithValue(InMemoryWorkModeStorage()),
          backupReminderStorageProvider.overrideWithValue(
            InMemoryBackupReminderStorage(initialRecord: null),
          ),
          visualPreferencesStorageProvider.overrideWithValue(visualStorage),
        ];

        await tester.pumpWidget(
          ProviderScope(
            retry: (retryCount, error) => null,
            overrides: overrides,
            child: MaterialApp(
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: CoinPouchTheme.light,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final glassFinder = find.byKey(
          const ValueKey('settings_glass_effect_switch'),
        );
        await tester.scrollUntilVisible(
          glassFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(glassFinder);
        final expectedAutoDegraded =
            AppLocalizations.of(ctx)!.settingsGlassEffectAutoDegraded;
        expect(find.text(expectedAutoDegraded), findsOneWidget);
        expect(tester.widget<SwitchListTile>(glassFinder).value, isFalse);

        await disposeDb(tester, db);
      },
    );
  });

  group('Task 3 UI Trio — GlassSurface & ElevatedSurfaceCard(useLiquidGlass: true)', () {
    for (final entry in <(String, ThemeData)>[
      ('Light', CoinPouchTheme.light),
      ('Dark', CoinPouchTheme.dark),
    ]) {
      for (final glassEnabled in <bool>[true, false]) {
        testWidgets(
          'renders cleanly in ${entry.$1} theme with glassEffectEnabled=$glassEnabled',
          (tester) async {
            await tester.pumpWidget(
              _wrapTestApp(
                theme: entry.$2,
                glassEffectEnabled: glassEnabled,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    GlassSurface(
                      variant: GlassSurfaceVariant.navBar,
                      padding: EdgeInsets.all(12),
                      child: Text('Glass Nav'),
                    ),
                    SizedBox(height: 12),
                    ElevatedSurfaceCard(
                      useLiquidGlass: true,
                      padding: EdgeInsets.all(16),
                      child: Text('Featured Liquid Card'),
                    ),
                    SizedBox(height: 12),
                    ElevatedSurfaceCard(
                      useLiquidGlass: false,
                      enableRefraction: false,
                      padding: EdgeInsets.all(16),
                      child: Text('Lightweight List Row'),
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Glass Nav'), findsOneWidget);
            expect(find.text('Featured Liquid Card'), findsOneWidget);
            expect(find.text('Lightweight List Row'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('Task 3 UI Trio — PaymentAccountBrandIcon', () {
    testWidgets(
      'renders all 6 payment accounts with transparent default glyphs tinted to iconColor and 4 Lucide icons',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final account in PaymentAccount.values)
                  PaymentAccountBrandIcon(
                    key: ValueKey('brand_icon_${account.dbValue}'),
                    account: account,
                    size: 24,
                    iconColor: Colors.blueGrey,
                  ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // WeChat defaults to showBadge: false (transparent, no Container) + WeChatBrandGlyph tinted to iconColor
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('brand_icon_wechat')),
            matching: find.byType(Container),
          ),
          findsNothing,
        );
        final wechatGlyph = tester.widget<WeChatBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('brand_icon_wechat')),
            matching: find.byType(WeChatBrandGlyph),
          ),
        );
        expect(wechatGlyph.color, Colors.blueGrey);
        expect(wechatGlyph.size, 24);

        // Alipay defaults to showBadge: false (transparent, no Container) + AlipayBrandGlyph tinted to iconColor
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('brand_icon_alipay')),
            matching: find.byType(Container),
          ),
          findsNothing,
        );
        final alipayGlyph = tester.widget<AlipayBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('brand_icon_alipay')),
            matching: find.byType(AlipayBrandGlyph),
          ),
        );
        expect(alipayGlyph.color, Colors.blueGrey);
        expect(alipayGlyph.size, 24);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('brand_icon_alipay')),
            matching: find.text('支'),
          ),
          findsNothing,
        );

        // Remaining 4 accounts render Lucide Icons via CoinPouchIcons.paymentAccount
        for (final account in const <PaymentAccount>[
          PaymentAccount.bankCard,
          PaymentAccount.creditCard,
          PaymentAccount.cash,
          PaymentAccount.other,
        ]) {
          final icon = tester.widget<Icon>(
            find.descendant(
              of: find.byKey(ValueKey('brand_icon_${account.dbValue}')),
              matching: find.byType(Icon),
            ),
          );
          expect(icon.icon, CoinPouchIcons.paymentAccount(account));
          expect(icon.color, Colors.blueGrey);
        }
      },
    );
  });

  group('Task 3 UI Trio — AppShellScaffold Lucide nav icons', () {
    for (final entry in <(String, ThemeData)>[
      ('Light', CoinPouchTheme.light),
      ('Dark', CoinPouchTheme.dark),
    ]) {
      testWidgets(
        'renders unified Lucide nav dock icons cleanly in ${entry.$1} theme',
        (tester) async {
          final router = GoRouter(
            initialLocation: '/tab0',
            routes: <RouteBase>[
              StatefulShellRoute.indexedStack(
                builder: (context, state, navigationShell) => AppShellScaffold(
                  navigationShell: navigationShell,
                  onCenterAddPressed: (_) {},
                ),
                branches: <StatefulShellBranch>[
                  StatefulShellBranch(
                    routes: <RouteBase>[
                      GoRoute(
                        path: '/tab0',
                        builder: (context, state) => const Center(child: Text('Tab 0')),
                      ),
                    ],
                  ),
                  StatefulShellBranch(
                    routes: <RouteBase>[
                      GoRoute(
                        path: '/tab1',
                        builder: (context, state) => const Center(child: Text('Tab 1')),
                      ),
                    ],
                  ),
                  StatefulShellBranch(
                    routes: <RouteBase>[
                      GoRoute(
                        path: '/tab2',
                        builder: (context, state) => const Center(child: Text('Tab 2')),
                      ),
                    ],
                  ),
                  StatefulShellBranch(
                    routes: <RouteBase>[
                      GoRoute(
                        path: '/tab3',
                        builder: (context, state) => const Center(child: Text('Tab 3')),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                workModeStorageProvider.overrideWithValue(
                  InMemoryWorkModeStorage(),
                ),
              ],
              child: MaterialApp.router(
                routerConfig: router,
                locale: const Locale('zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                theme: entry.$2,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('app_shell_glass_nav_dock')),
            findsOneWidget,
          );
          expect(find.byIcon(CoinPouchIcons.settingsDefaultAccount), findsOneWidget);
          expect(find.byIcon(CoinPouchIcons.navSubscriptions), findsOneWidget);
          expect(find.byIcon(CoinPouchIcons.navOverview), findsOneWidget);
          expect(find.byIcon(CoinPouchIcons.navSettings), findsOneWidget);
          expect(find.byIcon(CoinPouchIcons.add), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
