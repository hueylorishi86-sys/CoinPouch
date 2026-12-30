import 'package:material_ui/material_ui.dart';

/// Visual styling descriptor for a Piggy Bank jar icon option.
@immutable
final class PiggyJarIconOption {
  const PiggyJarIconOption({
    required this.key,
    required this.icon,
  });

  final String key;
  final IconData icon;
}

/// Visual styling descriptor for a Piggy Bank jar accent color option,
/// WCAG-verified for both Light and Dark themes.
@immutable
final class PiggyJarColorOption {
  const PiggyJarColorOption({
    required this.key,
    required this.lightAccent,
    required this.lightContainer,
    required this.darkAccent,
    required this.darkContainer,
  });

  final String key;
  final Color lightAccent;
  final Color lightContainer;
  final Color darkAccent;
  final Color darkContainer;

  Color accentFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkAccent : lightAccent;

  Color containerFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkContainer : lightContainer;
}

/// Curated Material Rounded icon options for savings jars.
const List<PiggyJarIconOption> kPiggyJarIconOptions = <PiggyJarIconOption>[
  PiggyJarIconOption(key: 'piggy', icon: Icons.savings_rounded),
  PiggyJarIconOption(key: 'flight', icon: Icons.flight_takeoff_rounded),
  PiggyJarIconOption(key: 'shield', icon: Icons.health_and_safety_rounded),
  PiggyJarIconOption(key: 'home', icon: Icons.home_rounded),
  PiggyJarIconOption(key: 'gift', icon: Icons.card_giftcard_rounded),
  PiggyJarIconOption(key: 'laptop', icon: Icons.laptop_mac_rounded),
  PiggyJarIconOption(key: 'star', icon: Icons.auto_awesome_rounded),
  PiggyJarIconOption(key: 'wallet', icon: Icons.account_balance_wallet_rounded),
];

/// Curated Liquid Glass accent palettes for savings jars.
const List<PiggyJarColorOption> kPiggyJarColorOptions = <PiggyJarColorOption>[
  PiggyJarColorOption(
    key: 'emerald',
    lightAccent: Color(0xFF059669),
    lightContainer: Color(0xFFD1FAE5),
    darkAccent: Color(0xFF34D399),
    darkContainer: Color(0xFF064E3B),
  ),
  PiggyJarColorOption(
    key: 'sky',
    lightAccent: Color(0xFF0284C7),
    lightContainer: Color(0xFFE0F2FE),
    darkAccent: Color(0xFF38BDF8),
    darkContainer: Color(0xFF0C4A6E),
  ),
  PiggyJarColorOption(
    key: 'indigo',
    lightAccent: Color(0xFF4F46E5),
    lightContainer: Color(0xFFE0E7FF),
    darkAccent: Color(0xFF818CF8),
    darkContainer: Color(0xFF312E81),
  ),
  PiggyJarColorOption(
    key: 'amber',
    lightAccent: Color(0xFFD97706),
    lightContainer: Color(0xFFFEF3C7),
    darkAccent: Color(0xFFFBBF24),
    darkContainer: Color(0xFF78350F),
  ),
  PiggyJarColorOption(
    key: 'rose',
    lightAccent: Color(0xFFE11D48),
    lightContainer: Color(0xFFFFE4E6),
    darkAccent: Color(0xFFFB7185),
    darkContainer: Color(0xFF881337),
  ),
  PiggyJarColorOption(
    key: 'violet',
    lightAccent: Color(0xFF7C3AED),
    lightContainer: Color(0xFFEDE9FE),
    darkAccent: Color(0xFFA78BFA),
    darkContainer: Color(0xFF4C1D95),
  ),
];

/// Resolves [iconKey] to its Material Rounded [IconData] with a safe default.
IconData resolvePiggyJarIcon(String iconKey) {
  for (final option in kPiggyJarIconOptions) {
    if (option.key == iconKey) {
      return option.icon;
    }
  }
  return Icons.savings_rounded;
}

/// Resolves [colorKey] to its [PiggyJarColorOption] with a safe default.
PiggyJarColorOption resolvePiggyJarColor(String colorKey) {
  for (final option in kPiggyJarColorOptions) {
    if (option.key == colorKey) {
      return option;
    }
  }
  return kPiggyJarColorOptions.first;
}
