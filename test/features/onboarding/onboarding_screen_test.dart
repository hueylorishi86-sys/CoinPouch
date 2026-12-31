import 'dart:io';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('OnboardingStorage unit tests', () {
    test('FileOnboardingStorage persists onboarding_v1.done and supports reset', () async {
      final tempDir = Directory.systemTemp.createTempSync('coinpouch_onboarding_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final storage = FileOnboardingStorage(
        directoryProvider: () async => tempDir,
      );

      expect(await storage.isCompleted(), isFalse);
      await storage.markCompleted();
      expect(await storage.isCompleted(), isTrue);
      expect(
        File('${tempDir.path}/${FileOnboardingStorage.markerFileName}').existsSync(),
        isTrue,
      );

      await storage.reset();
      expect(await storage.isCompleted(), isFalse);
    });

    test('InMemoryOnboardingStorage tracks completion deterministically', () async {
      final storage = InMemoryOnboardingStorage();
      expect(storage.completedSync, isFalse);
      expect(await storage.isCompleted(), isFalse);

      await storage.markCompleted();
      expect(storage.completedSync, isTrue);
      expect(await storage.isCompleted(), isTrue);

      await storage.reset();
      expect(storage.completedSync, isFalse);
      expect(await storage.isCompleted(), isFalse);
    });
  });

  group('OnboardingScreen widget tests', () {
    Widget buildHarness({
      Key? scopeKey,
      required OnboardingStorage storage,
      Locale locale = const Locale('en'),
      ThemeMode themeMode = ThemeMode.light,
      bool isReplay = false,
      double textScale = 1.0,
      VoidCallback? onFinished,
    }) {
      return ProviderScope(
        key: scopeKey,
        retry: (_, _) => null,
        overrides: [
          onboardingStorageProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: CoinPouchTheme.light,
          darkTheme: CoinPouchTheme.dark,
          themeMode: themeMode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: OnboardingScreen(
            isReplay: isReplay,
            onFinished: onFinished,
          ),
        ),
      );
    }

    testWidgets('walks through all 4 slides with Next/Back and persists completion (EN)', (
      tester,
    ) async {
      final storage = InMemoryOnboardingStorage();
      var finishedCalls = 0;

      await tester.pumpWidget(
        buildHarness(
          storage: storage,
          onFinished: () => finishedCalls++,
        ),
      );
      await tester.pumpAndSettle();

      // Slide 1
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('Protect Every Cent · 100% Local Encrypted'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_back_button')), findsNothing);
      expect(find.byKey(const ValueKey('onboarding_skip_button')), findsOneWidget);

      // Next -> Slide 2
      await tester.tap(find.byKey(const ValueKey('onboarding_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('3-Second Capture · Offline EN/ZH OCR'), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding_back_button')), findsOneWidget);

      // Back -> Slide 1, then Next -> Slide 2 -> Slide 3
      await tester.tap(find.byKey(const ValueKey('onboarding_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 4'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding_next_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 4'), findsOneWidget);
      expect(find.text('One-Tap Reimbursement Pack (PDF + Excel)'), findsOneWidget);

      // Next -> Slide 4
      await tester.tap(find.byKey(const ValueKey('onboarding_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.text('Subscription Renewal & Trial Radar'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);

      // Complete
      await tester.tap(find.byKey(const ValueKey('onboarding_complete_button')));
      await tester.pumpAndSettle();

      expect(storage.completedSync, isTrue);
      expect(finishedCalls, 1);
    });

    testWidgets('Skip button immediately persists completion and invokes callback', (
      tester,
    ) async {
      final storage = InMemoryOnboardingStorage();
      var finishedCalls = 0;

      await tester.pumpWidget(
        buildHarness(
          storage: storage,
          locale: const Locale('zh'),
          onFinished: () => finishedCalls++,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('第 1 / 4 步'), findsOneWidget);
      expect(find.text('守住每一笔钱 · 100% 本地加密'), findsOneWidget);
      expect(find.text('跳过'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding_skip_button')));
      await tester.pumpAndSettle();

      expect(storage.completedSync, isTrue);
      expect(finishedCalls, 1);
    });

    testWidgets('replay mode shows Back to Settings CTA and leaves storage unchanged', (
      tester,
    ) async {
      final storage = InMemoryOnboardingStorage(initialCompleted: false);
      var finishedCalls = 0;

      await tester.pumpWidget(
        buildHarness(
          storage: storage,
          locale: const Locale('zh'),
          isReplay: true,
          onFinished: () => finishedCalls++,
        ),
      );
      await tester.pumpAndSettle();

      // Advance to slide 4 via horizontal swipes
      for (var i = 0; i < 3; i++) {
        await tester.drag(
          find.byKey(const ValueKey('onboarding_page_view')),
          const Offset(-400, 0),
        );
        await tester.pumpAndSettle();
      }

      expect(find.text('第 4 / 4 步'), findsOneWidget);
      expect(find.text('固定订阅防扣款雷达'), findsOneWidget);
      expect(find.text('返回设置'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding_complete_button')));
      await tester.pumpAndSettle();

      expect(finishedCalls, 1);
      expect(storage.completedSync, isFalse);
    });

    testWidgets(
      'renders all 4 slides across EN + ZH locales and Light + Dark themes at 360dp width & 2.0x text scale with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final locale in const [Locale('en'), Locale('zh')]) {
          for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
            await tester.pumpWidget(
              buildHarness(
                scopeKey: ValueKey('harness_${locale.languageCode}_${mode.name}'),
                storage: InMemoryOnboardingStorage(),
                locale: locale,
                themeMode: mode,
                textScale: 2.0,
                onFinished: () {},
              ),
            );
            await tester.pumpAndSettle();

            for (var page = 0; page < OnboardingScreen.slideCount; page++) {
              expect(
                find.byKey(ValueKey('onboarding_slide_$page')),
                findsOneWidget,
              );
              expect(
                tester.takeException(),
                isNull,
                reason: 'Overflow on slide $page ($locale, $mode, 2.0x)',
              );
              if (page < OnboardingScreen.slideCount - 1) {
                await tester.tap(
                  find.byKey(const ValueKey('onboarding_next_button')),
                );
                await tester.pumpAndSettle();
              }
            }
          }
        }
      },
    );
  });
}
