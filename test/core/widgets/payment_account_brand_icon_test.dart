import 'package:coinpouch/app/theme/coinpouch_icons.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/enums.dart';
import 'package:coinpouch/core/widgets/category_squircle.dart';
import 'package:coinpouch/core/widgets/status_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapTestApp({required Widget child}) {
  return MaterialApp(
    theme: CoinPouchTheme.light,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('PaymentAccountBrandIcon custom vector glyphs', () {
    testWidgets(
      'defaults to showBadge: false (transparent background) and tints WeChatBrandGlyph & AlipayBrandGlyph with iconColor or IconTheme',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                PaymentAccountBrandIcon(
                  key: ValueKey('wechat_default'),
                  account: PaymentAccount.wechat,
                  size: 20,
                ),
                PaymentAccountBrandIcon(
                  key: ValueKey('wechat_tinted'),
                  account: PaymentAccount.wechat,
                  size: 17,
                  iconColor: Colors.teal,
                ),
                IconTheme(
                  data: IconThemeData(color: Colors.deepOrange),
                  child: PaymentAccountBrandIcon(
                    key: ValueKey('wechat_inherited'),
                    account: PaymentAccount.wechat,
                    size: 18,
                  ),
                ),
                PaymentAccountBrandIcon(
                  key: ValueKey('alipay_default'),
                  account: PaymentAccount.alipay,
                  size: 20,
                ),
                PaymentAccountBrandIcon(
                  key: ValueKey('alipay_tinted'),
                  account: PaymentAccount.alipay,
                  size: 17,
                  iconColor: Colors.indigo,
                ),
                IconTheme(
                  data: IconThemeData(color: Colors.purple),
                  child: PaymentAccountBrandIcon(
                    key: ValueKey('alipay_inherited'),
                    account: PaymentAccount.alipay,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        for (final key in const <String>[
          'wechat_default',
          'wechat_tinted',
          'wechat_inherited',
          'alipay_default',
          'alipay_tinted',
          'alipay_inherited',
        ]) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(Container),
            ),
            findsNothing,
          );
        }

        final wechatTinted = tester.widget<WeChatBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('wechat_tinted')),
            matching: find.byType(WeChatBrandGlyph),
          ),
        );
        expect(wechatTinted.color, Colors.teal);
        expect(wechatTinted.size, 17);

        final wechatInherited = tester.widget<WeChatBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('wechat_inherited')),
            matching: find.byType(WeChatBrandGlyph),
          ),
        );
        expect(wechatInherited.color, Colors.deepOrange);
        expect(wechatInherited.size, 18);

        final alipayTinted = tester.widget<AlipayBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('alipay_tinted')),
            matching: find.byType(AlipayBrandGlyph),
          ),
        );
        expect(alipayTinted.color, Colors.indigo);
        expect(alipayTinted.size, 17);

        final alipayInherited = tester.widget<AlipayBrandGlyph>(
          find.descendant(
            of: find.byKey(const ValueKey('alipay_inherited')),
            matching: find.byType(AlipayBrandGlyph),
          ),
        );
        expect(alipayInherited.color, Colors.purple);
        expect(alipayInherited.size, 18);

        expect(find.text('支'), findsNothing);
        expect(find.byIcon(LucideIcons.messageCircle), findsNothing);
      },
    );

    testWidgets(
      'renders harmonious soft translucent tint with showBadge: true (no solid neon squares)',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                PaymentAccountBrandIcon(
                  key: ValueKey('wechat_badged'),
                  account: PaymentAccount.wechat,
                  size: 32,
                  showBadge: true,
                ),
                SizedBox(width: 12),
                PaymentAccountBrandIcon(
                  key: ValueKey('alipay_badged'),
                  account: PaymentAccount.alipay,
                  size: 32,
                  showBadge: true,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final wechatFinder = find.byKey(const ValueKey('wechat_badged'));
        final wechatContainer = tester.widget<Container>(
          find.descendant(of: wechatFinder, matching: find.byType(Container)),
        );
        final wechatDecoration = wechatContainer.decoration! as BoxDecoration;
        expect(
          wechatDecoration.color,
          PaymentAccountBrandIcon.wechatBrandColor.withValues(alpha: 0.14),
        );
        expect(
          wechatDecoration.color,
          isNot(PaymentAccountBrandIcon.wechatBrandColor),
        );
        expect(
          wechatDecoration.borderRadius,
          BorderRadius.circular(32 * 0.26),
        );

        final wechatGlyph = tester.widget<WeChatBrandGlyph>(
          find.descendant(
            of: wechatFinder,
            matching: find.byType(WeChatBrandGlyph),
          ),
        );
        expect(wechatGlyph.color, PaymentAccountBrandIcon.wechatBrandColor);
        expect(wechatGlyph.size, closeTo(32 * 0.72, 0.001));
        expect(
          find.descendant(
            of: wechatFinder,
            matching: find.byIcon(LucideIcons.messageCircle),
          ),
          findsNothing,
        );

        final alipayFinder = find.byKey(const ValueKey('alipay_badged'));
        final alipayContainer = tester.widget<Container>(
          find.descendant(of: alipayFinder, matching: find.byType(Container)),
        );
        final alipayDecoration = alipayContainer.decoration! as BoxDecoration;
        expect(
          alipayDecoration.color,
          PaymentAccountBrandIcon.alipayBrandColor.withValues(alpha: 0.14),
        );
        expect(
          alipayDecoration.color,
          isNot(PaymentAccountBrandIcon.alipayBrandColor),
        );
        expect(
          alipayDecoration.borderRadius,
          BorderRadius.circular(32 * 0.26),
        );

        final alipayGlyph = tester.widget<AlipayBrandGlyph>(
          find.descendant(
            of: alipayFinder,
            matching: find.byType(AlipayBrandGlyph),
          ),
        );
        expect(alipayGlyph.color, PaymentAccountBrandIcon.alipayBrandColor);
        expect(alipayGlyph.size, closeTo(32 * 0.72, 0.001));
        expect(
          find.descendant(of: alipayFinder, matching: find.text('支')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'CategorySquircle iconBuilder receives size.iconSize and resolvedToken.foreground',
      (tester) async {
        double? capturedTokenSize;
        Color? capturedTokenColor;
        double? capturedKeySize;
        Color? capturedKeyColor;

        await tester.pumpWidget(
          _wrapTestApp(
            child: Builder(
              builder: (context) {
                final categoryColors = Theme.of(context).categoryColors;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    CategorySquircle(
                      key: const ValueKey('squircle_token_wechat'),
                      token: categoryColors.salary,
                      size: CategorySquircleSize.standard,
                      iconBuilder: (iconSize, iconColor) {
                        capturedTokenSize = iconSize;
                        capturedTokenColor = iconColor;
                        return WeChatBrandGlyph(
                          size: iconSize,
                          color: iconColor,
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    CategorySquircle.byKey(
                      key: const ValueKey('squircle_key_alipay'),
                      categoryKey: 'transport',
                      size: CategorySquircleSize.compact,
                      iconBuilder: (iconSize, iconColor) {
                        capturedKeySize = iconSize;
                        capturedKeyColor = iconColor;
                        return AlipayBrandGlyph(
                          size: iconSize,
                          color: iconColor,
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        final ctx = tester.element(
          find.byKey(const ValueKey('squircle_token_wechat')),
        );
        final categoryColors = Theme.of(ctx).categoryColors;

        expect(capturedTokenSize, CategorySquircleSize.standard.iconSize);
        expect(capturedTokenColor, categoryColors.salary.foreground);
        expect(find.byType(WeChatBrandGlyph), findsOneWidget);

        expect(capturedKeySize, CategorySquircleSize.compact.iconSize);
        expect(capturedKeyColor, categoryColors.transport.foreground);
        expect(find.byType(AlipayBrandGlyph), findsOneWidget);
      },
    );

    testWidgets(
      'StatusBadge renders custom leading widget inheriting semantic foreground color via IconTheme',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            child: const StatusBadge(
              key: ValueKey('status_badge_wechat'),
              label: 'WeChat',
              icon: Icons.chat_bubble_rounded,
              leading: PaymentAccountBrandIcon(
                account: PaymentAccount.wechat,
                size: 13,
                showBadge: false,
              ),
              tone: StatusBadgeTone.info,
              compact: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final badgeCtx = tester.element(
          find.byKey(const ValueKey('status_badge_wechat')),
        );
        final expectedFg = Theme.of(badgeCtx).semanticColors.onInfoContainer;
        final glyph = tester.widget<WeChatBrandGlyph>(
          find.byType(WeChatBrandGlyph),
        );
        expect(glyph.color, expectedFg);
        expect(glyph.size, 13);
        expect(find.byIcon(Icons.chat_bubble_rounded), findsNothing);
      },
    );
  });
}
