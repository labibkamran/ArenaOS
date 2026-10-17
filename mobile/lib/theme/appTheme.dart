// Steel Dashboard design tokens and Material theme; the accent is always the tenant's brand colour
import 'package:flutter/material.dart';

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double radius = 20;
  static const double radiusSm = 12;
  static const double minTouch = 48;
}

class AppColors {
  static const Color canvas = Color(0xFFE9EEF4);
  static const Color steel = Color(0xFF4A5D7E);
  static const Color card = Color(0xFFFFFFFF);
  static const Color cardMuted = Color(0xFFF4F6F9);
  static const Color ink = Color(0xFF111827);
  static const Color night = Color(0xFF0F172A);
  static const Color onGlass = Color(0xFFFFFFFF);
  static const Color onGlassMuted = Color(0xD9FFFFFF);
  static const Color onGlassError = Color(0xFFFECACA);
  static const Color muted = Color(0xFF5B6475);
  static const Color inkSoft = Color(0xCC111827);
  static const Color divider = Color(0xFFDDE3EA);
  static const Color fallbackBrand = Color(0xFF1E5AA8);
  static const Color danger = Color(0xFFB4161B);
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);

  static Color parseHex(String? hex) {
    if (hex == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      return fallbackBrand;
    }
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  }
}

class AppGlass {
  static BoxDecoration card({double radius = AppSpacing.radius}) => BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0, 0.4, 1],
          colors: [Color(0xC7FFFFFF), Color(0x9EFFFFFF), Color(0xB3FFFFFF)],
        ),
        border: Border.all(color: const Color(0xCCFFFFFF), width: 1.2),
        boxShadow: const [
          BoxShadow(color: Color(0x1F0F172A), blurRadius: 30, offset: Offset(0, 12)),
          BoxShadow(color: Color(0x14FFFFFF), blurRadius: 1, spreadRadius: -1, offset: Offset(0, -1)),
        ],
      );

  static ThemeData content(ThemeData base) => base.copyWith(
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.night, textStyle: const TextStyle(fontWeight: FontWeight.w700))),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.night,
            backgroundColor: const Color(0x80FFFFFF),
            side: const BorderSide(color: Color(0xCCFFFFFF)),
            minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
}

class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x14111827), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0A111827), blurRadius: 4, offset: Offset(0, 1)),
  ];
}

ThemeData darkGlassTheme(ThemeData base) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.onGlass,
      displayColor: AppColors.onGlass,
    ),
    iconTheme: const IconThemeData(color: AppColors.onGlassMuted),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.onGlass,
      selectionColor: Color(0x55FFFFFF),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.10),
      prefixIconColor: AppColors.onGlassMuted,
      suffixIconColor: AppColors.onGlassMuted,
      labelStyle: const TextStyle(color: AppColors.onGlassMuted),
      floatingLabelStyle: const TextStyle(
        color: AppColors.onGlass,
        fontWeight: FontWeight.w600,
      ),
      errorStyle: const TextStyle(
        color: AppColors.onGlassError,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      border: border(Colors.white.withValues(alpha: 0.28)),
      enabledBorder: border(Colors.white.withValues(alpha: 0.28)),
      disabledBorder: border(Colors.white.withValues(alpha: 0.16)),
      focusedBorder: border(AppColors.onGlass, 2),
      errorBorder: border(AppColors.onGlassError, 1.5),
      focusedErrorBorder: border(AppColors.onGlassError, 2),
    ),
  );
}

TextTheme _textTheme(TextTheme base) => base
    .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink)
    .copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: AppColors.ink,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 15, color: AppColors.ink),
      bodySmall: base.bodySmall?.copyWith(fontSize: 14, color: AppColors.muted),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

ThemeData buildAppTheme(Color brand) {
  final scheme = ColorScheme.fromSeed(seedColor: brand).copyWith(
    primary: brand,
    onPrimary: Colors.white,
    surface: AppColors.card,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceTint: Colors.transparent,
    outline: AppColors.divider,
    outlineVariant: AppColors.divider,
    error: AppColors.danger,
    onError: Colors.white,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.canvas,
    textTheme: _textTheme(base.textTheme),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.steel,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xC7FFFFFF),
      elevation: 0,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        side: const BorderSide(color: Colors.white, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x33111827),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radius)),
      textStyle: const TextStyle(color: AppColors.ink, fontSize: 15, fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: brand.withValues(alpha: 0.14),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? brand
              : AppColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? brand
              : AppColors.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        minimumSize: const Size(AppSpacing.minTouch, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brand,
        minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
        side: const BorderSide(color: AppColors.divider),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brand,
        minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.cardMuted,
      selectedColor: brand.withValues(alpha: 0.14),
      side: const BorderSide(color: AppColors.divider),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      labelStyle: const TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        borderSide: BorderSide(color: brand, width: 2),
      ),
      labelStyle: const TextStyle(color: AppColors.muted),
      helperStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: brand,
      foregroundColor: Colors.white,
    ),
  );
}
