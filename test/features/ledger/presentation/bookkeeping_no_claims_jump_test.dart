import 'dart:async';
import 'dart:typed_data';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/router/app_shell_scaffold.dart';
import 'package:coinpouch/app/router/workspace_hub_screen.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/dashboard/presentation/dashboard_providers.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/presentation/ledger_screen.dart';
import 'package:coinpouch/features/ledger/presentation/quick_entry_sheet.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:coinpouch/features/settlements/presentation/quick_settlement_sheet.dart';
import 'package:coinpouch/features/subscriptions/presentation/subscription_ui_helpers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

final class _MemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);
}

final class _FakeBiometricAdapter implements BiometricAuthAdapter {
  @override
  Future<bool> isDeviceSupported() async => false;

  @override
  Future<bool> canCheckBiometrics() async => false;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => const [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async => false;
}

final class _FakeVaultPort implements AttachmentVaultPort {
  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async => VaultStoredFile(
    localRelPath: 'vault/dummy.jpg',
    sha256Hash: '0' * 64,
    fileSizeBytes: 128,
    mimeType: 'image/jpeg',
  );

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async => localRelPath;

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async =>
      Uint8List(0);

  @override
  Future<void> deleteFile(String localRelPath) async {}
}

final class _FakeNotificationScheduler implements NotificationSchedulerPort {
  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<bool> requestPermissions() async => true;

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

final class _FakeAppPermissionsChannel implements AppPermissionsChannel {
  @override
  Future<AppPermissionSnapshot?> checkPermissions() async =>
      const AppPermissionSnapshot(
        isLoaded: true,
        microphoneGranted: true,
        cameraGranted: true,
        notificationsGranted: true,
        exactAlarmGranted: true,
      );

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async => checkPermissions();

  @override
  Future<bool> openAppSettings() async => true;
}

final class _ScriptedSpeechInputChannel implements SpeechInputChannel {
  _ScriptedSpeechInputChannel(this._utterances);

  final List<String> _utterances;
  int _cursor = 0;
  String _currentUtterance = '';
  final StreamController<SpeechSessionEvent> _events =
      StreamController<SpeechSessionEvent>.broadcast();

  void dispose() {
    unawaited(_events.close());
  }

  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async => SpeechInputResult.ok(_currentUtterance);

  @override
  Future<SpeechAvailability> checkAvailability() async =>
      const SpeechAvailability(
        available: true,
        hasPermission: true,
        hasRecognitionService: true,
        isOfflineEngine: true,
      );

  @override
  Future<void> cancelListen() async {}

  @override
  Future<bool> openVoiceSettings() async => true;

  @override
  Stream<SpeechSessionEvent> watchEvents() => _events.stream;

  @override
  Future<SpeechInputStatus> startSession({String locale = 'zh-CN'}) async {
    _currentUtterance = _utterances[_cursor % _utterances.length];
    _cursor++;
    scheduleMicrotask(() {
      if (!_events.isClosed) {
        _events.add(
          SpeechSessionEvent(
            type: SpeechSessionEventType.finalResult,
            text: _currentUtterance,
            level: 0.5,
          ),
        );
      }
    });
    return SpeechInputStatus.ok;
  }

  @override
  Future<void> restartSession() async {}

  @override
  Future<String?> finishSession() async => _currentUtterance;
}

final class _DelayedWorkModeStorage implements WorkModeStorage {
  _DelayedWorkModeStorage(this.readCompleter);

  final Completer<WorkMode?> readCompleter;
  WorkMode? written;

  @override
  Future<WorkMode?> read() => readCompleter.future;

  @override
  Future<void> write(WorkMode mode) async {
    written = mode;
  }

  @override
  Future<void> clear() async {
    written = null;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final fixedClock = DateTime(2026, 12, 20, 10, 0);
  final fixedClockUtc = DateTime.utc(2026, 12, 20, 10, 0);

  group('WorkModeController race protection', () {
    test(
      'delayed storage hydration cannot hijack an active ledger session after user interaction',
      () async {
        final readCompleter = Completer<WorkMode?>();
        final storage = _DelayedWorkModeStorage(readCompleter);
        final container = ProviderContainer(
          overrides: [
            workModeStorageProvider.overrideWithValue(storage),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(workModeProvider), WorkMode.ledger);

        // User explicitly interacts / sets ledger mode while storage read is in flight.
        await container
            .read(workModeProvider.notifier)
            .setMode(WorkMode.ledger);

        // Stale storage read finally resolves with WorkMode.claims.
        readCompleter.complete(WorkMode.claims);
        await Future<void>.delayed(Duration.zero);

        expect(container.read(workModeProvider), WorkMode.ledger);
      },
    );

    test(
      'syncFromRoute does not overwrite a subsequent user mode toggle',
      () async {
        final container = ProviderContainer(
          overrides: [
            workModeStorageProvider.overrideWithValue(
              InMemoryWorkModeStorage(initialMode: WorkMode.ledger),
            ),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(workModeProvider.notifier);
        final capturedRevision = notifier.revision;

        // User explicitly toggles to ledger before delayed route sync runs.
        await notifier.setMode(WorkMode.ledger);

        await notifier.syncFromRoute(
          WorkMode.claims,
          expectedRevision: capturedRevision,
        );

        expect(container.read(workModeProvider), WorkMode.ledger);
      },
    );
  });

  group('10 consecutive bookkeeping entries never jump to Claims', () {
    testWidgets(
      'survives prior /claims?action=new, keyboard viewInsets changes, text/voice/calculator entries, and reimbursable toggle',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final lockService = AppLockService(
          secureStore: _MemorySecureStore(),
          biometricAdapter: _FakeBiometricAdapter(),
          pbkdf2Iterations: 1000,
        );
        final speechChannel = _ScriptedSpeechInputChannel(const <String>[
          '午饭拉面 38',
          '地铁充值 50',
          '便利店咖啡 18',
        ]);
        addTearDown(speechChannel.dispose);

        final router = createAppRouter(initialLocation: AppRoutePaths.workspace);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              dashboardClockProvider.overrideWithValue(() => fixedClock),
              subscriptionsClockProvider.overrideWithValue(() => fixedClockUtc),
              attachmentVaultProvider.overrideWithValue(_FakeVaultPort()),
              notificationSchedulerProvider.overrideWithValue(
                _FakeNotificationScheduler(),
              ),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(initialMode: WorkMode.ledger),
              ),
              onboardingStorageProvider.overrideWithValue(
                InMemoryOnboardingStorage(initialCompleted: true),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
              appPermissionsChannelProvider.overrideWithValue(
                _FakeAppPermissionsChannel(),
              ),
              speechInputChannelProvider.overrideWithValue(speechChannel),
            ],
            child: MaterialApp.router(
              theme: CoinPouchTheme.light,
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkspaceHubScreen)),
        );

        void assertStillInLedgerBookkeeping(String stepLabel) {
          final shellWidget = tester.widget<AppShellScaffold>(
            find.byType(AppShellScaffold),
          );
          expect(
            shellWidget.navigationShell.currentIndex,
            0,
            reason: '$stepLabel: expected Branch 0 (Workspace Hub)',
          );
          expect(
            container.read(workModeProvider),
            WorkMode.ledger,
            reason: '$stepLabel: expected WorkMode.ledger',
          );
          final indexedStack = tester.widget<IndexedStack>(
            find.descendant(
              of: find.byType(WorkspaceHubScreen),
              matching: find.byType(IndexedStack),
            ),
          );
          expect(
            indexedStack.index,
            0,
            reason: '$stepLabel: LedgerScreen must remain active in IndexedStack',
          );
          expect(
            find.byType(LedgerScreen),
            findsOneWidget,
            reason: '$stepLabel: LedgerScreen must be mounted',
          );
          expect(
            find.byType(QuickSettlementSheet),
            findsNothing,
            reason: '$stepLabel: QuickSettlementSheet must never auto-open',
          );
          expect(
            router.state.uri.queryParameters['action'],
            isNull,
            reason: '$stepLabel: stale action query param must be cleared',
          );
        }

        // Precondition: visit /claims?action=new (simulating a user who used Claims
        // earlier), dismiss QuickSettlementSheet, then switch back to Ledger via
        // the top pill toggle.
        router.go(AppRoutePaths.claimsPath(action: 'new'));
        await tester.pumpAndSettle();
        expect(container.read(workModeProvider), WorkMode.claims);
        expect(find.byType(QuickSettlementSheet), findsOneWidget);

        // Dismiss QuickSettlementSheet via barrier/navigator pop.
        Navigator.of(
          tester.element(find.byType(QuickSettlementSheet)),
        ).pop();
        await tester.pumpAndSettle();
        expect(find.byType(QuickSettlementSheet), findsNothing);

        // Switch back to Ledger via WorkspaceHubScreen's AnimatedPillToggle.
        final switcherFinder = find.byKey(
          const ValueKey('workspace_mode_switcher'),
        );
        expect(switcherFinder, findsOneWidget);
        final ledgerPill = find.descendant(
          of: switcherFinder,
          matching: find.byIcon(Icons.account_balance_wallet_rounded),
        );
        await tester.tap(ledgerPill);
        await tester.pumpAndSettle();
        assertStillInLedgerBookkeeping('after returning from /claims?action=new');

        // Entries 1–3: 「随心记」 text entry + keyboard viewInsets open/close.
        const textEntries = <String>[
          '早餐豆浆 12',
          '打车上班 26',
          '超市水果 45',
        ];
        for (var i = 0; i < textEntries.length; i++) {
          // Simulate soft keyboard appearing (changes MediaQuery.viewInsets ->
          // triggers didChangeDependencies on hidden ClaimsListScreen).
          tester.view.viewInsets = const FakeViewPadding(bottom: 900.0);
          await tester.pump();

          final fieldFinder = find.byKey(
            const ValueKey('free_record_text_field'),
          );
          await tester.enterText(fieldFinder, textEntries[i]);
          await tester.pump();

          await tester.tap(
            find.byKey(const ValueKey('free_record_submit_button')),
          );
          await tester.pumpAndSettle();

          // Simulate soft keyboard dismissing.
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pumpAndSettle();

          assertStillInLedgerBookkeeping('entry #${i + 1} (free record text)');
        }

        // Entries 4–6: Voice entry via scripted SpeechInputChannel.
        for (var i = 0; i < 3; i++) {
          await tester.tap(
            find.byKey(const ValueKey('free_record_voice_button')),
          );
          // Pump frames without pumpAndSettle because voice dialog has a pulse
          // animation.
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final doneButton = find.byKey(
            const Key('voice_listening_done_button'),
          );
          expect(doneButton, findsOneWidget);
          await tester.tap(doneButton);
          await tester.pumpAndSettle();

          assertStillInLedgerBookkeeping('entry #${i + 4} (voice input)');
        }

        // Entries 7–10: Quick Entry calculator sheet via center (+) button,
        // including toggling isReimbursable on/off WITHOUT promoting to a claim.
        const calcAmounts = <List<String>>[
          <String>['1', '5'],
          <String>['3', '2'],
          <String>['8', '8'],
          <String>['6', '4'],
        ];
        for (var i = 0; i < calcAmounts.length; i++) {
          await tester.tap(
            find.byKey(const ValueKey('shell_center_calculator_button')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);

          // Entry 8: toggle reimbursable ON and keep ON without picking a project.
          // Entry 9: toggle reimbursable ON then OFF.
          final reimbursableToggle = find.byKey(
            const ValueKey('quick_entry_reimbursable_toggle'),
          );
          if (i == 1) {
            await tester.tap(reimbursableToggle);
            await tester.pumpAndSettle();
          } else if (i == 2) {
            await tester.tap(reimbursableToggle);
            await tester.pumpAndSettle();
            await tester.tap(reimbursableToggle);
            await tester.pumpAndSettle();
          }

          // Simulate keyboard inset pulse while sheet is open.
          tester.view.viewInsets = const FakeViewPadding(bottom: 720.0);
          await tester.pump();
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pump();

          for (final digit in calcAmounts[i]) {
            await tester.tap(find.byKey(ValueKey('calc_key_$digit')));
            await tester.pump();
          }

          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          expect(find.byType(QuickEntryCalculatorSheet), findsNothing);
          assertStillInLedgerBookkeeping('entry #${i + 7} (quick calculator)');
        }

        // Confirm all 10 transactions persisted in the local database.
        final allTxs = await tester.runAsync(
          () => db.select(db.ledgerTransactions).get(),
        );
        expect(allTxs, isNotNull);
        expect(allTxs!.length, 10);

        // Clean teardown.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(db.close);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
