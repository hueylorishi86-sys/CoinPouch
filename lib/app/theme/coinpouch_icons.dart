import 'dart:math' as math;

import 'package:coinpouch/core/domain/enums.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Unified Lucide icon catalog for CoinPouch (single icon family across all
/// navigation chrome, settings rows, subscriptions, piggy bank, shield, and
/// payment account tags).
abstract final class CoinPouchIcons {
  // Navigation bar
  static const IconData navOverview = LucideIcons.layoutDashboard;
  static const IconData navClaims = LucideIcons.receiptText;
  static const IconData navSubscriptions = LucideIcons.repeat;
  static const IconData navSettings = LucideIcons.user;

  // Settings
  static const IconData settings = LucideIcons.settings;
  static const IconData settingsGlassEffect = LucideIcons.sparkles;
  static const IconData settingsBookingFeedback = LucideIcons.circleCheck;
  static const IconData settingsTheme = LucideIcons.palette;
  static const IconData settingsLightMode = LucideIcons.sun;
  static const IconData settingsDarkMode = LucideIcons.moon;
  static const IconData settingsLanguage = LucideIcons.globe;
  static const IconData settingsCurrency = LucideIcons.circleDollarSign;
  static const IconData settingsDefaultAccount = LucideIcons.wallet;
  static const IconData settingsVoice = LucideIcons.mic;
  static const IconData settingsSettlements = LucideIcons.handCoins;
  static const IconData settingsSecurity = LucideIcons.lock;
  static const IconData settingsBiometric = LucideIcons.keyRound;
  static const IconData settingsBackup = LucideIcons.download;
  static const IconData settingsRestore = LucideIcons.upload;
  static const IconData settingsExport = LucideIcons.fileText;
  static const IconData settingsNotifications = LucideIcons.bell;
  static const IconData settingsPermissions = LucideIcons.slidersHorizontal;
  static const IconData settingsInfo = LucideIcons.info;

  // Subscriptions
  static const IconData subscription = LucideIcons.repeat;
  static const IconData subscriptionCalendar = LucideIcons.calendarClock;
  static const IconData subscriptionAlert = LucideIcons.bell;

  // Piggy bank & savings
  static const IconData piggyBank = LucideIcons.piggyBank;
  static const IconData coins = LucideIcons.coins;
  static const IconData trendUp = LucideIcons.trendingUp;
  static const IconData trendDown = LucideIcons.trendingDown;

  // Shield / guard
  static const IconData shield = LucideIcons.shield;
  static const IconData shieldCheck = LucideIcons.shieldCheck;
  static const IconData shieldAlert = LucideIcons.shieldAlert;

  // Payment accounts
  static const IconData paymentWechat = LucideIcons.messageCircle;
  static const IconData paymentAlipay = LucideIcons.smartphone;
  static const IconData paymentBankCard = LucideIcons.landmark;
  static const IconData paymentCreditCard = LucideIcons.creditCard;
  static const IconData paymentCash = LucideIcons.banknote;
  static const IconData paymentOther = LucideIcons.wallet;

  // Common actions
  static const IconData add = LucideIcons.plus;
  static const IconData remove = LucideIcons.minus;
  static const IconData check = LucideIcons.check;
  static const IconData close = LucideIcons.x;
  static const IconData search = LucideIcons.search;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData chevronLeft = LucideIcons.chevronLeft;
  static const IconData edit = LucideIcons.pencil;
  static const IconData delete = LucideIcons.trash2;
  static const IconData camera = LucideIcons.camera;
  static const IconData scan = LucideIcons.scanLine;
  static const IconData transfer = LucideIcons.arrowLeftRight;
  static const IconData chartPie = LucideIcons.chartPie;
  static const IconData chartBar = LucideIcons.chartColumn;
  static const IconData warning = LucideIcons.triangleAlert;

  /// Maps a [PaymentAccount] to its canonical Lucide [IconData].
  static IconData paymentAccount(PaymentAccount account) => switch (account) {
    PaymentAccount.wechat => paymentWechat,
    PaymentAccount.alipay => paymentAlipay,
    PaymentAccount.bankCard => paymentBankCard,
    PaymentAccount.creditCard => paymentCreditCard,
    PaymentAccount.cash => paymentCash,
    PaymentAccount.other => paymentOther,
  };
}

/// Minimalist outlined WeChat double speech-bubble vector glyph rendered on a
/// normalized `24x24` coordinate space with a 100% transparent interior.
class WeChatBrandGlyph extends StatelessWidget {
  const WeChatBrandGlyph({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _WeChatBrandGlyphPainter(color: color),
      ),
    );
  }
}

class _WeChatBrandGlyphPainter extends CustomPainter {
  const _WeChatBrandGlyphPainter({required this.color});

  final Color color;

  static Path _buildBackBubblePath() {
    const cx = 9.6;
    const cy = 9.8;
    const rx = 7.4;
    const ry = 6.0;
    const startDeg = 142.0;
    const sweepDeg = 332.0;
    const startRad = startDeg * math.pi / 180.0;
    const sweepRad = sweepDeg * math.pi / 180.0;

    return Path()
      ..arcTo(
        Rect.fromCenter(center: const Offset(cx, cy), width: rx * 2, height: ry * 2),
        startRad,
        sweepRad,
        true,
      )
      ..lineTo(3.1, 17.3)
      ..close();
  }

  static Path _buildFrontBubblePath() {
    const cx = 15.5;
    const cy = 14.3;
    const rx = 6.1;
    const ry = 5.0;
    const startDeg = 66.0;
    const sweepDeg = 332.0;
    const startRad = startDeg * math.pi / 180.0;
    const sweepRad = sweepDeg * math.pi / 180.0;

    return Path()
      ..arcTo(
        Rect.fromCenter(center: const Offset(cx, cy), width: rx * 2, height: ry * 2),
        startRad,
        sweepRad,
        true,
      )
      ..lineTo(20.7, 20.6)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dim = size.shortestSide;
    if (dim <= 0) return;

    final scale = dim / 24.0;
    final dx = (size.width - dim) / 2.0;
    final dy = (size.height - dim) / 2.0;

    final strokePx = math.max(1.25, dim * 0.083);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokePx / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final backBubble = _buildBackBubblePath();
    final frontBubble = _buildFrontBubblePath();
    final clipOutsideFront = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(-4, -4, 32, 32))
      ..addPath(frontBubble, Offset.zero);

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    // Draw back/left bubble clipped cleanly outside front bubble interior so
    // the background remains 100% transparent with no opaque cover fill.
    canvas.save();
    canvas.clipPath(clipOutsideFront);
    canvas.drawPath(backBubble, paint);
    canvas.drawCircle(const Offset(7.0, 8.6), 1.05, paint);
    canvas.drawCircle(const Offset(12.1, 8.6), 1.05, paint);
    canvas.restore();

    // Draw front/right bubble and its two outlined circular eyes.
    canvas.drawPath(frontBubble, paint);
    canvas.drawCircle(const Offset(13.5, 13.3), 0.9, paint);
    canvas.drawCircle(const Offset(17.5, 13.3), 0.9, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WeChatBrandGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Minimalist outlined Alipay stylized 「支」 vector glyph rendered on a
/// normalized `24x24` coordinate space.
class AlipayBrandGlyph extends StatelessWidget {
  const AlipayBrandGlyph({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _AlipayBrandGlyphPainter(color: color),
      ),
    );
  }
}

class _AlipayBrandGlyphPainter extends CustomPainter {
  const _AlipayBrandGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = size.shortestSide;
    if (dim <= 0) return;

    final scale = dim / 24.0;
    final dx = (size.width - dim) / 2.0;
    final dy = (size.height - dim) / 2.0;

    final strokePx = math.max(1.25, dim * 0.083);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokePx / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    // Top vertical stem extending above upper horizontal bar down to middle bar.
    canvas.drawLine(const Offset(12.0, 4.2), const Offset(12.0, 10.4), paint);

    // Upper horizontal crossbar.
    canvas.drawLine(const Offset(5.2, 7.4), const Offset(18.8, 7.4), paint);

    // Middle horizontal bar.
    canvas.drawLine(const Offset(6.6, 10.4), const Offset(17.4, 10.4), paint);

    // Right curving descending stroke -> sweeping bottom-left oval loop ->
    // diagonal crossing into bottom-right tail.
    final sweepPath = Path()
      ..moveTo(15.7, 10.4)
      ..cubicTo(14.5, 15.0, 11.4, 19.6, 7.6, 19.6)
      ..cubicTo(4.7, 19.6, 3.6, 17.6, 4.2, 15.4)
      ..cubicTo(4.8, 13.3, 7.2, 12.5, 10.1, 13.5)
      ..cubicTo(13.3, 14.6, 16.6, 17.0, 20.2, 19.0);
    canvas.drawPath(sweepPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AlipayBrandGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Brand-recognizable payment account icon:
/// - [PaymentAccount.wechat]: transparent-background [WeChatBrandGlyph] by
///   default (`showBadge: false`), tinted to [iconColor] or ambient [IconTheme]
///   so it matches sibling Lucide icons 1:1; when `showBadge: true`, wraps in a
///   soft translucent tinted rounded container.
/// - [PaymentAccount.alipay]: transparent-background [AlipayBrandGlyph] by
///   default (`showBadge: false`), tinted to [iconColor] or ambient [IconTheme];
///   when `showBadge: true`, wraps in a soft translucent tinted container.
/// - Others: uniform Lucide [Icon] via [CoinPouchIcons.paymentAccount].
class PaymentAccountBrandIcon extends StatelessWidget {
  const PaymentAccountBrandIcon({
    super.key,
    required this.account,
    this.size = 20,
    this.iconColor,
    this.showBadge = false,
  });

  static const Color wechatBrandColor = Color(0xFF07C160);
  static const Color alipayBrandColor = Color(0xFF1677FF);

  final PaymentAccount account;
  final double size;
  final Color? iconColor;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    final inheritedColor = IconTheme.of(context).color;
    return switch (account) {
      PaymentAccount.wechat =>
        showBadge
            ? Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: wechatBrandColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(size * 0.26),
                ),
                alignment: Alignment.center,
                child: WeChatBrandGlyph(
                  size: size * 0.72,
                  color: iconColor ?? wechatBrandColor,
                ),
              )
            : WeChatBrandGlyph(
                size: size,
                color: iconColor ?? inheritedColor ?? wechatBrandColor,
              ),
      PaymentAccount.alipay =>
        showBadge
            ? Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: alipayBrandColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(size * 0.26),
                ),
                alignment: Alignment.center,
                child: AlipayBrandGlyph(
                  size: size * 0.72,
                  color: iconColor ?? alipayBrandColor,
                ),
              )
            : AlipayBrandGlyph(
                size: size,
                color: iconColor ?? inheritedColor ?? alipayBrandColor,
              ),
      _ => Icon(
        CoinPouchIcons.paymentAccount(account),
        size: size,
        color: iconColor,
      ),
    };
  }
}
