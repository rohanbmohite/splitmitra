import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final Color positive;
  final Color negative;
  final Color warning;
  final Color cardGradientStart;
  final Color cardGradientEnd;
  final List<Color> chartPalette;

  const AppColors({
    required this.positive,
    required this.negative,
    required this.warning,
    required this.cardGradientStart,
    required this.cardGradientEnd,
    required this.chartPalette,
  });

  static const light = AppColors(
    positive: Color(0xFF12A150),
    negative: Color(0xFFE5484D),
    warning: Color(0xFFD97706),
    cardGradientStart: Color(0xFF4F46E5),
    cardGradientEnd: Color(0xFF7C3AED),
    chartPalette: [
      Color(0xFF4F46E5),
      Color(0xFF0D9488),
      Color(0xFFF59E0B),
      Color(0xFFE5484D),
      Color(0xFF3B82F6),
      Color(0xFF8B5CF6),
      Color(0xFF10B981),
      Color(0xFFEC4899),
    ],
  );

  static const dark = AppColors(
    positive: Color(0xFF3DD68C),
    negative: Color(0xFFFF6B70),
    warning: Color(0xFFF5A524),
    cardGradientStart: Color(0xFF5B54F0),
    cardGradientEnd: Color(0xFF8B5CF6),
    chartPalette: [
      Color(0xFF8B87FF),
      Color(0xFF2DD4BF),
      Color(0xFFFBBF24),
      Color(0xFFFF6B70),
      Color(0xFF60A5FA),
      Color(0xFFA78BFA),
      Color(0xFF34D399),
      Color(0xFFF472B6),
    ],
  );

  @override
  AppColors copyWith({
    Color? positive,
    Color? negative,
    Color? warning,
    Color? cardGradientStart,
    Color? cardGradientEnd,
    List<Color>? chartPalette,
  }) {
    return AppColors(
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      warning: warning ?? this.warning,
      cardGradientStart: cardGradientStart ?? this.cardGradientStart,
      cardGradientEnd: cardGradientEnd ?? this.cardGradientEnd,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      cardGradientStart: Color.lerp(
        cardGradientStart,
        other.cardGradientStart,
        t,
      )!,
      cardGradientEnd: Color.lerp(cardGradientEnd, other.cardGradientEnd, t)!,
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

/// Single source of truth for the app look. Light and dark share one builder
/// so every screen stays visually consistent.
class AppTheme {
  AppTheme._();

  static const Color _seed = Color(0xFF4F46E5);
  static const double _radius = 16;

  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final cs = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness)
        .copyWith(
          primary: isDark ? const Color(0xFF8B87FF) : _seed,
          onPrimary: isDark ? const Color(0xFF0E0B3D) : Colors.white,
          secondary: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
          surface: isDark ? const Color(0xFF15161D) : Colors.white,
          surfaceContainer: isDark
              ? const Color(0xFF1C1D26)
              : const Color(0xFFF1F2F8),
          surfaceContainerHighest: isDark
              ? const Color(0xFF262833)
              : const Color(0xFFE7E8F2),
          outlineVariant: isDark
              ? const Color(0xFF2C2E3A)
              : const Color(0xFFE4E6EF),
        );
    final scaffold = isDark ? const Color(0xFF0D0E13) : const Color(0xFFF6F7FB);
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radius),
    );
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    const buttonPadding = EdgeInsets.symmetric(vertical: 16, horizontal: 20);
    const buttonText = TextStyle(fontWeight: FontWeight.w600, fontSize: 15);
    const buttonSize = Size(64, 52);

    final textTheme = ThemeData(brightness: brightness, useMaterial3: true)
        .textTheme
        .copyWith(
          headlineLarge: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
          headlineMedium: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
          headlineSmall: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
          titleLarge: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
          titleMedium: const TextStyle(fontWeight: FontWeight.w600),
          labelLarge: const TextStyle(fontWeight: FontWeight.w600),
        )
        .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);

    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: cs,
      textTheme: textTheme,
      scaffoldBackgroundColor: scaffold,
      extensions: [isDark ? AppColors.dark : AppColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        foregroundColor: cs.onSurface,
        titleTextStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          minimumSize: buttonSize,
          padding: buttonPadding,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: rounded,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: rounded,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.primary,
          minimumSize: buttonSize,
          side: BorderSide(color: cs.outlineVariant, width: 1.5),
          padding: buttonPadding,
          shape: rounded,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cs.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 2,
        highlightElevation: 4,
        shape: rounded,
        extendedTextStyle: buttonText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? cs.surfaceContainer : cs.surface,
        prefixIconColor: cs.onSurfaceVariant,
        suffixIconColor: cs.onSurfaceVariant,
        border: field(cs.outlineVariant),
        enabledBorder: field(cs.outlineVariant),
        focusedBorder: field(cs.primary, 2),
        errorBorder: field(cs.error),
        focusedErrorBorder: field(cs.error, 2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cs.surfaceContainer,
        selectedColor: cs.primary.withValues(alpha: isDark ? 0.25 : 0.12),
        checkmarkColor: cs.primary,
        labelStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: cs.primary.withValues(alpha: 0.14),
          selectedForegroundColor: cs.primary,
          side: BorderSide(color: cs.outlineVariant),
          shape: rounded,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: cs.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        titleTextStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.onPrimary : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : null,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: cs.primary,
        linearTrackColor: cs.surfaceContainerHighest,
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? cs.surfaceContainerHighest
            : const Color(0xFF1E1F29),
        contentTextStyle: TextStyle(
          color: isDark ? cs.onSurface : Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
