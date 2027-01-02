// ignore: depend_on_referenced_packages
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_color_schemes.dart';
import 'app_tokens.dart';
import 'app_typography.dart';
import 'coinpouch_category_colors.dart';
import 'coinpouch_glass_tokens.dart';
import 'coinpouch_hero_tokens.dart';
import 'coinpouch_semantic_colors.dart';

export 'app_color_schemes.dart';
export 'app_tokens.dart';
export 'app_typography.dart';
export 'coinpouch_category_colors.dart';
export 'coinpouch_glass_tokens.dart';
export 'coinpouch_hero_tokens.dart';
export 'coinpouch_semantic_colors.dart';

/// Complete Material 3 Light & Dark [ThemeData] definitions for CoinPouch
/// (报账卫士), adhering strictly to `docs/UI_SPECS.md` & `docs/UI_V2_UPGRADE_SPEC.md`.
abstract final class CoinPouchTheme {
  static final ThemeData light = _buildTheme(
    colorScheme: CoinPouchColorSchemes.light,
    semanticColors: CoinPouchSemanticColors.light,
    heroTokens: CoinPouchHeroTokens.light,
    categoryColors: CoinPouchCategoryColors.light,
    glassTokens: CoinPouchGlassTokens.light,
    cardColor: CoinPouchColorSchemes.light.surfaceContainerLowest,
    sheetColor: CoinPouchGlassTokens.light.sheetFill,
    navBarColor: CoinPouchColorSchemes.light.surfaceContainerLowest,
    overlayStyle: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  static final ThemeData dark = _buildTheme(
    colorScheme: CoinPouchColorSchemes.dark,
    semanticColors: CoinPouchSemanticColors.dark,
    heroTokens: CoinPouchHeroTokens.dark,
    categoryColors: CoinPouchCategoryColors.dark,
    glassTokens: CoinPouchGlassTokens.dark,
    cardColor: CoinPouchColorSchemes.dark.surfaceContainer,
    sheetColor: CoinPouchGlassTokens.dark.sheetFill,
    navBarColor: CoinPouchColorSchemes.dark.surfaceContainerLow,
    overlayStyle: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required CoinPouchSemanticColors semanticColors,
    required CoinPouchHeroTokens heroTokens,
    required CoinPouchCategoryColors categoryColors,
    required CoinPouchGlassTokens glassTokens,
    required Color cardColor,
    required Color sheetColor,
    required Color navBarColor,
    required SystemUiOverlayStyle overlayStyle,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final textTheme = CoinPouchTypography.buildTextTheme(colorScheme);
    final outlineBorder = OutlineInputBorder(
      borderRadius: CoinPouchRadius.cardBorderRadius,
      borderSide: BorderSide(color: colorScheme.outline),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: CoinPouchRadius.cardBorderRadius,
      borderSide: BorderSide(color: colorScheme.primary, width: 2),
    );
    final errorBorder = OutlineInputBorder(
      borderRadius: CoinPouchRadius.cardBorderRadius,
      borderSide: BorderSide(color: colorScheme.error, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      fontFamily: CoinPouchTypography.primaryFontFamily,
      fontFamilyFallback: CoinPouchTypography.cjkFallback,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: <ThemeExtension<dynamic>>[
        semanticColors,
        heroTokens,
        categoryColors,
        glassTokens,
      ],

      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1.5,
        shadowColor: colorScheme.shadow.withValues(alpha: isDark ? 0.42 : 0.10),
        centerTitle: false,
        systemOverlayStyle: overlayStyle,
        titleTextStyle: textTheme.titleLarge,
      ),

      cardTheme: CardThemeData(
        color: glassTokens.cardGlassFill,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: CoinPouchRadius.elevatedCardBorderRadius,
          side: BorderSide(color: glassTokens.cardGlassBorderBottom),
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBarColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 70,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(
              color: colorScheme.onPrimaryContainer,
              size: CoinPouchIconSize.md,
            );
          }
          return IconThemeData(
            color: colorScheme.onSurfaceVariant,
            size: CoinPouchIconSize.md,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelMedium!.copyWith(
            color: isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: navBarColor,
        elevation: 0,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(
          color: colorScheme.onPrimaryContainer,
          size: CoinPouchIconSize.md,
        ),
        unselectedIconTheme: IconThemeData(
          color: colorScheme.onSurfaceVariant,
          size: CoinPouchIconSize.md,
        ),
        selectedLabelTextStyle: textTheme.labelMedium!.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium!.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 4,
        highlightElevation: 6,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CoinPouchRadius.lg)),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(CoinPouchSpacing.minTouchTarget, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: CoinPouchRadius.cardBorderRadius,
          ),
          textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(CoinPouchSpacing.minTouchTarget, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: BorderSide(color: colorScheme.outline),
          shape: const RoundedRectangleBorder(
            borderRadius: CoinPouchRadius.cardBorderRadius,
          ),
          textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(CoinPouchSpacing.minTouchTarget, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(CoinPouchRadius.sm)),
          ),
          textStyle: textTheme.titleSmall,
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            CoinPouchSpacing.minTouchTarget,
            CoinPouchSpacing.minTouchTarget,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: outlineBorder,
        enabledBorder: outlineBorder,
        focusedBorder: focusedBorder,
        errorBorder: errorBorder,
        focusedErrorBorder: errorBorder,
        labelStyle: textTheme.bodyMedium,
        floatingLabelStyle: textTheme.labelLarge?.copyWith(color: colorScheme.primary),
        hintStyle: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: colorScheme.error),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.primaryContainer,
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelLarge!,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: sheetColor,
        modalBackgroundColor: sheetColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        modalBarrierColor: colorScheme.scrim,
        showDragHandle: true,
        dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
        dragHandleSize: const Size(36, 4),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: CoinPouchRadius.sheetTopBorderRadius,
          side: BorderSide(color: glassTokens.specularRimAll),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: sheetColor,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        barrierColor: colorScheme.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.lg)),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),

      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        actionTextColor: colorScheme.inversePrimary,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: CoinPouchRadius.cardBorderRadius,
        ),
      ),
    );
  }
}
