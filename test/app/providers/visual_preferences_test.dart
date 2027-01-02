import 'dart:convert';
import 'dart:io';

import 'package:coinpouch/app/providers/visual_preferences_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  group('FileVisualPreferencesStorage', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('coinpouch_vis_prefs_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('returns defaults when preferences file does not exist yet', () async {
      final storage = FileVisualPreferencesStorage(
        directoryProvider: () async => tempDir,
      );

      final loaded = await storage.read();
      expect(loaded, isNotNull);
      expect(loaded!.isLoaded, isTrue);
      expect(loaded.glassEffectEnabled, isTrue);
      expect(loaded.autoDegradedForFps, isFalse);
      expect(loaded.bookingSuccessFeedbackEnabled, isTrue);
    });

    test('round-trips visual preferences to JSON file in temp dir', () async {
      final storage = FileVisualPreferencesStorage(
        directoryProvider: () async => tempDir,
      );

      const expected = VisualPreferencesState(
        isLoaded: true,
        glassEffectEnabled: false,
        autoDegradedForFps: true,
        manualGlassOverride: false,
        bookingSuccessFeedbackEnabled: false,
      );
      await storage.write(expected);

      final loaded = await storage.read();
      expect(loaded, equals(expected));

      final rawFile = File(
        p.join(tempDir.path, FileVisualPreferencesStorage.fileName),
      );
      final rawJson = jsonDecode(await rawFile.readAsString()) as Map<String, dynamic>;
      expect(
        rawJson['fpsMetricVersion'],
        equals(VisualPreferencesState.currentFpsMetricVersion),
      );
      expect(rawJson['manualGlassOverride'], isFalse);
    });

    test(
      'auto-recovers v1 false-positive autoDegradedForFps JSON to glass ON',
      () async {
        final legacyFile = File(
          p.join(tempDir.path, FileVisualPreferencesStorage.fileName),
        );
        await legacyFile.writeAsString(
          jsonEncode(<String, Object?>{
            'glassEffectEnabled': false,
            'autoDegradedForFps': true,
            'bookingSuccessFeedbackEnabled': false,
          }),
        );

        final storage = FileVisualPreferencesStorage(
          directoryProvider: () async => tempDir,
        );
        final loaded = await storage.read();
        expect(loaded, isNotNull);
        expect(loaded!.isLoaded, isTrue);
        expect(loaded.glassEffectEnabled, isTrue);
        expect(loaded.autoDegradedForFps, isFalse);
        expect(loaded.manualGlassOverride, isFalse);
        expect(loaded.bookingSuccessFeedbackEnabled, isFalse);
      },
    );

    test(
      'preserves intentional v1 manual glass OFF when autoDegradedForFps is false',
      () async {
        final legacyFile = File(
          p.join(tempDir.path, FileVisualPreferencesStorage.fileName),
        );
        await legacyFile.writeAsString(
          jsonEncode(<String, Object?>{
            'glassEffectEnabled': false,
            'autoDegradedForFps': false,
            'bookingSuccessFeedbackEnabled': true,
          }),
        );

        final storage = FileVisualPreferencesStorage(
          directoryProvider: () async => tempDir,
        );
        final loaded = await storage.read();
        expect(loaded, isNotNull);
        expect(loaded!.isLoaded, isTrue);
        expect(loaded.glassEffectEnabled, isFalse);
        expect(loaded.autoDegradedForFps, isFalse);
        expect(loaded.manualGlassOverride, isFalse);
        expect(loaded.bookingSuccessFeedbackEnabled, isTrue);
      },
    );

    test(
      'returns null on MissingPluginException so headless tests stay clean',
      () async {
        final storage = FileVisualPreferencesStorage(
          directoryProvider: () async =>
              throw MissingPluginException('No path_provider in test'),
        );

        expect(await storage.read(), isNull);
        await expectLater(
          storage.write(const VisualPreferencesState(isLoaded: true)),
          completes,
        );
      },
    );
  });

  group('FpsDegradeEvaluator', () {
    test('effectiveFrameWorkDuration returns max(buildDuration, rasterDuration)', () {
      expect(
        FpsDegradeEvaluator.effectiveFrameWorkDuration(
          const Duration(milliseconds: 12),
          const Duration(milliseconds: 5),
        ),
        equals(const Duration(milliseconds: 12)),
      );
      expect(
        FpsDegradeEvaluator.effectiveFrameWorkDuration(
          const Duration(milliseconds: 4),
          const Duration(milliseconds: 9),
        ),
        equals(const Duration(milliseconds: 9)),
      );
      expect(
        FpsDegradeEvaluator.effectiveFrameWorkDuration(
          const Duration(milliseconds: 7),
          const Duration(milliseconds: 7),
        ),
        equals(const Duration(milliseconds: 7)),
      );
    });

    test('triggers degrade when full window averages > 20ms (< 50fps)', () {
      final evaluator = FpsDegradeEvaluator(
        windowSize: 45,
        frameBudgetMs: 20.0,
      );

      for (var i = 0; i < 44; i++) {
        expect(evaluator.recordFrame(const Duration(milliseconds: 22)), isFalse);
      }
      expect(evaluator.isWindowFull, isFalse);

      // 45th frame fills the window with 22ms average (< 50fps).
      expect(evaluator.recordFrame(const Duration(milliseconds: 22)), isTrue);
      expect(evaluator.isWindowFull, isTrue);
      expect(evaluator.averageFrameMs, closeTo(22.0, 0.01));
    });

    test('does not degrade when full window is >= 55fps (<= 18.18ms)', () {
      final evaluator = FpsDegradeEvaluator(
        windowSize: 45,
        frameBudgetMs: 20.0,
      );

      for (var i = 0; i < 60; i++) {
        expect(evaluator.recordFrame(const Duration(milliseconds: 17)), isFalse);
      }
      expect(evaluator.isWindowFull, isTrue);
      expect(evaluator.shouldDegrade, isFalse);
    });

    test('ignores idle/outlier gaps > 500ms', () {
      final evaluator = FpsDegradeEvaluator(
        windowSize: 10,
        frameBudgetMs: 20.0,
      );

      for (var i = 0; i < 10; i++) {
        evaluator.recordFrame(const Duration(milliseconds: 16));
      }
      expect(evaluator.shouldDegrade, isFalse);

      // Huge idle pauses (> 500ms) must not corrupt the sliding window.
      expect(evaluator.recordFrame(const Duration(milliseconds: 650)), isFalse);
      expect(evaluator.recordFrame(const Duration(seconds: 5)), isFalse);
      expect(evaluator.averageFrameMs, closeTo(16.0, 0.01));
      expect(evaluator.shouldDegrade, isFalse);
    });
  });

  group('VisualPreferencesController', () {
    test('toggles glass ON/OFF and clears autoDegradedForFps when turned ON', () async {
      final storage = InMemoryVisualPreferencesStorage();
      final container = ProviderContainer(
        overrides: [
          visualPreferencesStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(visualPreferencesProvider.notifier);
      await notifier.ensureLoaded();

      expect(container.read(visualPreferencesProvider).glassEffectEnabled, isTrue);

      await notifier.markAutoDegradedForLowFps();
      var state = container.read(visualPreferencesProvider);
      expect(state.glassEffectEnabled, isFalse);
      expect(state.autoDegradedForFps, isTrue);

      // Manually turning glass back ON must clear autoDegradedForFps and set manualGlassOverride.
      await notifier.setGlassEffectEnabled(true);
      state = container.read(visualPreferencesProvider);
      expect(state.glassEffectEnabled, isTrue);
      expect(state.autoDegradedForFps, isFalse);
      expect(state.manualGlassOverride, isTrue);

      // Manually turning glass OFF clears both autoDegradedForFps and manualGlassOverride.
      await notifier.setGlassEffectEnabled(false);
      state = container.read(visualPreferencesProvider);
      expect(state.glassEffectEnabled, isFalse);
      expect(state.autoDegradedForFps, isFalse);
      expect(state.manualGlassOverride, isFalse);
    });

    test(
      'setGlassEffectEnabled(true) sets manualGlassOverride, persists across restart, and blocks markAutoDegradedForLowFps',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'coinpouch_manual_override_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final container1 = ProviderContainer(
          overrides: [
            visualPreferencesStorageProvider.overrideWithValue(
              FileVisualPreferencesStorage(
                directoryProvider: () async => tempDir,
              ),
            ),
          ],
        );
        final notifier1 = container1.read(visualPreferencesProvider.notifier);
        await notifier1.ensureLoaded();
        await notifier1.setGlassEffectEnabled(true);
        expect(
          container1.read(visualPreferencesProvider).manualGlassOverride,
          isTrue,
        );
        container1.dispose();

        // Simulate app restart and verify manualGlassOverride persisted and blocks auto-degrade.
        final container2 = ProviderContainer(
          overrides: [
            visualPreferencesStorageProvider.overrideWithValue(
              FileVisualPreferencesStorage(
                directoryProvider: () async => tempDir,
              ),
            ),
          ],
        );
        addTearDown(container2.dispose);
        final notifier2 = container2.read(visualPreferencesProvider.notifier);
        await notifier2.ensureLoaded();

        final restored = container2.read(visualPreferencesProvider);
        expect(restored.glassEffectEnabled, isTrue);
        expect(restored.autoDegradedForFps, isFalse);
        expect(restored.manualGlassOverride, isTrue);

        await notifier2.markAutoDegradedForLowFps();
        final afterDegradeAttempt = container2.read(visualPreferencesProvider);
        expect(afterDegradeAttempt.glassEffectEnabled, isTrue);
        expect(afterDegradeAttempt.autoDegradedForFps, isFalse);
        expect(afterDegradeAttempt.manualGlassOverride, isTrue);
      },
    );

    test('markAutoDegradedForLowFps persists choice across reload', () async {
      final storage = InMemoryVisualPreferencesStorage();

      final container1 = ProviderContainer(
        overrides: [
          visualPreferencesStorageProvider.overrideWithValue(storage),
        ],
      );
      await container1
          .read(visualPreferencesProvider.notifier)
          .markAutoDegradedForLowFps();
      container1.dispose();

      final container2 = ProviderContainer(
        overrides: [
          visualPreferencesStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container2.dispose);
      await container2.read(visualPreferencesProvider.notifier).ensureLoaded();

      final restored = container2.read(visualPreferencesProvider);
      expect(restored.isLoaded, isTrue);
      expect(restored.glassEffectEnabled, isFalse);
      expect(restored.autoDegradedForFps, isTrue);
    });

    test('toggles booking success feedback and persists', () async {
      final storage = InMemoryVisualPreferencesStorage();
      final container = ProviderContainer(
        overrides: [
          visualPreferencesStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(visualPreferencesProvider.notifier);
      await notifier.ensureLoaded();
      expect(
        container.read(visualPreferencesProvider).bookingSuccessFeedbackEnabled,
        isTrue,
      );

      await notifier.setBookingSuccessFeedbackEnabled(false);
      expect(
        container.read(visualPreferencesProvider).bookingSuccessFeedbackEnabled,
        isFalse,
      );
      final persisted = await storage.read();
      expect(persisted!.bookingSuccessFeedbackEnabled, isFalse);
    });
  });

  group('CoinPouchGlassScope', () {
    testWidgets('defaults to true when absent from widget tree', (
      tester,
    ) async {
      bool? glassEnabled;
      bool? bookingFeedbackEnabled;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            glassEnabled = CoinPouchGlassScope.glassEnabledOf(context);
            bookingFeedbackEnabled =
                CoinPouchGlassScope.bookingFeedbackEnabledOf(context);
            return const SizedBox.shrink();
          },
        ),
      );

      expect(glassEnabled, isTrue);
      expect(bookingFeedbackEnabled, isTrue);
    });

    testWidgets('propagates overridden values to descendants', (tester) async {
      bool? glassEnabled;
      bool? bookingFeedbackEnabled;

      await tester.pumpWidget(
        CoinPouchGlassScope(
          glassEffectEnabled: false,
          bookingSuccessFeedbackEnabled: false,
          child: Builder(
            builder: (context) {
              glassEnabled = CoinPouchGlassScope.glassEnabledOf(context);
              bookingFeedbackEnabled =
                  CoinPouchGlassScope.bookingFeedbackEnabledOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(glassEnabled, isFalse);
      expect(bookingFeedbackEnabled, isFalse);
    });
  });
}
