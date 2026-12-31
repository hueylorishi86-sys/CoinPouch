import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _buildHost({
  required void Function(BuildContext context) onPrimaryTap,
  void Function(BuildContext context)? onSecondaryTap,
  bool accessibleNavigation = false,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(accessibleNavigation: accessibleNavigation),
      child: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: <Widget>[
              FilledButton(
                onPressed: () => onPrimaryTap(context),
                child: const Text('Trigger Primary'),
              ),
              if (onSecondaryTap != null)
                FilledButton(
                  onPressed: () => onSecondaryTap(context),
                  child: const Text('Trigger Secondary'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('showCoinPouchSnackBar', () {
    testWidgets('auto-dismisses SnackBar without action after 3 seconds', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildHost(
          onPrimaryTap: (context) {
            showCoinPouchSnackBar(context, message: 'Saved successfully');
          },
        ),
      );

      await tester.tap(find.text('Trigger Primary'));
      await tester.pumpAndSettle();
      expect(find.text('Saved successfully'), findsOneWidget);

      // Still visible just before the 3s timeout.
      await tester.pump(const Duration(milliseconds: 2900));
      expect(find.text('Saved successfully'), findsOneWidget);

      // Dismisses cleanly once the 3s timeout elapses.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Saved successfully'), findsNothing);
    });

    testWidgets(
      'auto-dismisses SnackBar with action ("撤销") after 4 seconds (accessibleNavigation: false)',
      (tester) async {
        var undoCalled = false;
        await tester.pumpWidget(
          _buildHost(
            accessibleNavigation: false,
            onPrimaryTap: (context) {
              showCoinPouchSnackBar(
                context,
                message: '报销状态已更新',
                action: SnackBarAction(
                  label: '撤销',
                  onPressed: () => undoCalled = true,
                ),
              );
            },
          ),
        );

        await tester.tap(find.text('Trigger Primary'));
        await tester.pumpAndSettle();
        expect(find.text('报销状态已更新'), findsOneWidget);
        expect(find.text('撤销'), findsOneWidget);

        // Verify persist is explicitly false so Flutter 3.50 / material_ui 1.14
        // does not pin action-bearing SnackBars forever.
        final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snackBar.persist, isFalse);
        expect(snackBar.behavior, SnackBarBehavior.floating);
        expect(snackBar.dismissDirection, DismissDirection.horizontal);
        expect(snackBar.duration, kCoinPouchSnackBarActionDuration);

        // Still visible just before 4s.
        await tester.pump(const Duration(milliseconds: 3900));
        expect(find.text('报销状态已更新'), findsOneWidget);

        // Auto-dismisses once 4s elapses.
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('报销状态已更新'), findsNothing);
        expect(undoCalled, isFalse);
      },
    );

    testWidgets(
      'auto-dismisses SnackBar with action ("撤销") after 4 seconds (accessibleNavigation: true)',
      (tester) async {
        await tester.pumpWidget(
          _buildHost(
            accessibleNavigation: true,
            onPrimaryTap: (context) {
              showCoinPouchSnackBar(
                context,
                message: '报销状态已更新',
                action: SnackBarAction(
                  label: '撤销',
                  onPressed: () {},
                ),
              );
            },
          ),
        );

        await tester.tap(find.text('Trigger Primary'));
        await tester.pumpAndSettle();
        expect(find.text('报销状态已更新'), findsOneWidget);
        expect(find.text('撤销'), findsOneWidget);

        // Still visible just before 4s.
        await tester.pump(const Duration(milliseconds: 3900));
        expect(find.text('报销状态已更新'), findsOneWidget);

        // Auto-dismisses cleanly even under accessibleNavigation: true.
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('报销状态已更新'), findsNothing);
      },
    );

    testWidgets(
      'calling showCoinPouchSnackBar twice replaces previous SnackBar without stacking',
      (tester) async {
        await tester.pumpWidget(
          _buildHost(
            onPrimaryTap: (context) {
              showCoinPouchSnackBar(
                context,
                message: 'First status',
                action: SnackBarAction(label: '撤销', onPressed: () {}),
              );
            },
            onSecondaryTap: (context) {
              showCoinPouchSnackBar(context, message: 'Second status');
            },
          ),
        );

        await tester.tap(find.text('Trigger Primary'));
        await tester.pumpAndSettle();
        expect(find.text('First status'), findsOneWidget);

        // Immediately trigger a second SnackBar; it replaces the first without
        // waiting out the first SnackBar's 4-second display duration.
        await tester.tap(find.text('Trigger Secondary'));
        await tester.pumpAndSettle();
        expect(find.text('First status'), findsNothing);
        expect(find.text('Second status'), findsOneWidget);

        // And the replacement itself still auto-dismisses after 3s.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Second status'), findsNothing);
      },
    );

    testWidgets(
      'showCoinPouchSnackBarWithMessenger handles null safely and renders on captured messenger',
      (tester) async {
        expect(
          showCoinPouchSnackBarWithMessenger(null, message: 'No messenger'),
          isNull,
        );

        await tester.pumpWidget(
          _buildHost(
            onPrimaryTap: (context) {
              final messenger = ScaffoldMessenger.maybeOf(context);
              showCoinPouchSnackBarWithMessenger(
                messenger,
                message: 'Captured messenger toast',
              );
            },
          ),
        );

        await tester.tap(find.text('Trigger Primary'));
        await tester.pumpAndSettle();
        expect(find.text('Captured messenger toast'), findsOneWidget);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Captured messenger toast'), findsNothing);
      },
    );
  });
}
