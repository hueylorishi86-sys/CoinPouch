import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/features/onboarding/presentation/brand_splash_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrapSplash({
    required bool forceShowInTests,
    Duration displayDuration = const Duration(milliseconds: 1300),
    Duration fadeDuration = const Duration(milliseconds: 320),
  }) {
    return MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: CoinPouchTheme.light,
      home: BrandSplashOverlay(
        forceShowInTests: forceShowInTests,
        displayDuration: displayDuration,
        fadeDuration: fadeDuration,
        child: const Scaffold(
          body: Center(
            child: Text('MAIN_WORKSPACE_CONTENT'),
          ),
        ),
      ),
    );
  }

  group('BrandSplashOverlay widget tests', () {
    testWidgets(
      'auto-bypasses under TestWidgetsFlutterBinding by default so pumpAndSettle never stalls',
      (tester) async {
        await tester.pumpWidget(wrapSplash(forceShowInTests: false));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('brand_splash_overlay')), findsNothing);
        expect(
          find.byKey(const ValueKey('brand_splash_poster_image')),
          findsNothing,
        );
        expect(find.text('MAIN_WORKSPACE_CONTENT'), findsOneWidget);
      },
    );

    testWidgets(
      'renders splash_poster.jpg when forceShowInTests is true and fades out cleanly after displayDuration + fadeDuration',
      (tester) async {
        const displayDuration = Duration(milliseconds: 800);
        const fadeDuration = Duration(milliseconds: 300);

        await tester.pumpWidget(
          wrapSplash(
            forceShowInTests: true,
            displayDuration: displayDuration,
            fadeDuration: fadeDuration,
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('brand_splash_overlay')),
          findsOneWidget,
        );
        final imageFinder = find.byKey(
          const ValueKey('brand_splash_poster_image'),
        );
        expect(imageFinder, findsOneWidget);
        final imageWidget = tester.widget<Image>(imageFinder);
        final assetProvider = imageWidget.image as AssetImage;
        expect(assetProvider.assetName, 'assets/images/splash_poster.jpg');
        expect(imageWidget.fit, BoxFit.cover);

        // Still visible before displayDuration completes.
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.byKey(const ValueKey('brand_splash_overlay')),
          findsOneWidget,
        );

        // Cross displayDuration -> starts fade out.
        await tester.pump(const Duration(milliseconds: 350));
        // Finish fadeDuration -> removes itself cleanly from widget tree.
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('brand_splash_overlay')), findsNothing);
        expect(find.text('MAIN_WORKSPACE_CONTENT'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports instant tap-to-dismiss before displayDuration elapses',
      (tester) async {
        await tester.pumpWidget(
          wrapSplash(
            forceShowInTests: true,
            displayDuration: const Duration(milliseconds: 1300),
            fadeDuration: const Duration(milliseconds: 250),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('brand_splash_overlay')),
          findsOneWidget,
        );

        // Tap anywhere on the splash overlay to dismiss early.
        await tester.tap(find.byKey(const ValueKey('brand_splash_overlay')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('brand_splash_overlay')), findsNothing);
        expect(find.text('MAIN_WORKSPACE_CONTENT'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
