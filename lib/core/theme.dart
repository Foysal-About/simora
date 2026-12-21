import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Spacing scale. Use these instead of magic numbers.
class Gap {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32;
  static const double radius = 12, radiusSm = 8, radiusLg = 16;
}

/// Brand tokens that are not part of Material's ColorScheme.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color sale; // prices, flash sale, discount badges
  final Color success;
  final Color warning;
  final Color info;
  final Color muted; // secondary text
  final Color subtle; // card / field background
  final Color border;
  final Color star;

  const AppColors({
    required this.sale,
    required this.success,
    required this.warning,
    required this.info,
    required this.muted,
    required this.subtle,
    required this.border,
    required this.star,
  });

  static const light = AppColors(
    sale: Color(0xFFE8491D),
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    info: Color(0xFF1D4ED8),
    muted: Color(0xFF71717A),
    subtle: Color(0xFFF4F4F5),
    border: Color(0xFFE4E4E7),
    star: Color(0xFFF59E0B),
  );

  static const dark = AppColors(
    sale: Color(0xFFFF6B3D),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    info: Color(0xFF60A5FA),
    muted: Color(0xFFA1A1AA),
    subtle: Color(0xFF1C1C1F),
    border: Color(0xFF2E2E33),
    star: Color(0xFFFBBF24),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => t < .5 ? this : (other as AppColors? ?? this);
}

extension ThemeX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final ext = isDark ? AppColors.dark : AppColors.light;
    final scheme = ColorScheme(
      brightness: b,
      primary: isDark ? const Color(0xFFFAFAFA) : const Color(0xFF18181B),
      onPrimary: isDark ? const Color(0xFF18181B) : Colors.white,
      secondary: ext.sale,
      onSecondary: Colors.white,
      error: const Color(0xFFDC2626),
      onError: Colors.white,
      surface: isDark ? const Color(0xFF0E0E10) : Colors.white,
      onSurface: isDark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B),
      surfaceContainerHighest: ext.subtle,
      surfaceContainerHigh: ext.subtle,
      surfaceContainer: ext.subtle,
      surfaceContainerLow: isDark ? const Color(0xFF151518) : const Color(0xFFFAFAFA),
      surfaceContainerLowest: isDark ? const Color(0xFF0E0E10) : Colors.white,
      outline: ext.border,
      outlineVariant: ext.border,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: b);
    final text = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radius));
    return base.copyWith(
      extensions: [ext],
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text.copyWith(
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 1.4),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: ext.muted),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: .5,
        centerTitle: false,
        titleTextStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 17),
      ),
      dividerTheme: DividerThemeData(color: ext.border, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: ext.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: rounded,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: rounded,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: ext.border),
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ext.subtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(color: ext.muted, fontSize: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(Gap.radius), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Gap.radius), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          borderSide: BorderSide(color: scheme.primary, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ext.subtle,
        selectedColor: scheme.primary,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
        labelStyle: text.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
        secondaryLabelStyle: text.bodyMedium?.copyWith(fontSize: 13, color: scheme.onPrimary),
        checkmarkColor: scheme.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusLg)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: ext.subtle,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? scheme.onSurface : ext.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? scheme.onSurface : ext.muted),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusSm)),
      ),
      listTileTheme: ListTileThemeData(iconColor: scheme.onSurface, contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg)),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
