import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// "Ink & Indigo" design system: restrained palette, soft depth, one radius
/// scale, one motion scale. Everything in the app derives from here.
class AppTheme {
  AppTheme._();

  // ---- Brand ---------------------------------------------------------------
  static const Color indigo = Color(0xFF4F46E5);
  static const Color teal = Color(0xFF0EA5A4);

  // ---- Semantic (same meaning everywhere) -----------------------------------
  static const Color success = Color(0xFF10B981);
  static const Color danger = Color(0xFFF43F5E);
  static const Color warning = Color(0xFFF59E0B);

  /// Ten harmonious subject colours (first eight keep their old hue family so
  /// existing subjects look familiar).
  static const List<Color> subjectPalette = [
    Color(0xFF4F46E5), // indigo
    Color(0xFF0EA5A4), // teal
    Color(0xFFF2784B), // orange
    Color(0xFF16A34A), // green
    Color(0xFFDB2777), // pink
    Color(0xFF2563EB), // blue
    Color(0xFFD08A12), // amber
    Color(0xFF7C3AED), // violet
    Color(0xFFE11D48), // rose
    Color(0xFF65A30D), // lime
  ];

  static Color subjectColor(int index) => subjectPalette[index % subjectPalette.length];

  static const Color breakColor = Color(0xFFF2784B);

  // ---- Themes --------------------------------------------------------------
  static ThemeData light() => _build(
        ColorScheme.fromSeed(seedColor: indigo, brightness: Brightness.light).copyWith(
          primary: indigo,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFE0E7FF),
          onPrimaryContainer: const Color(0xFF1E1B6E),
          secondary: teal,
          tertiary: const Color(0xFFD97706),
          error: danger,
          surface: Colors.white,
          onSurface: const Color(0xFF0F1020),
          onSurfaceVariant: const Color(0xFF6B6F85),
          outline: const Color(0xFF8A8EA3),
          outlineVariant: const Color(0xFFE5E7EF),
          surfaceContainerHighest: const Color(0xFFEDEEF5),
        ),
        background: const Color(0xFFF6F7FB),
      );

  static ThemeData dark() => _build(
        ColorScheme.fromSeed(seedColor: indigo, brightness: Brightness.dark).copyWith(
          primary: const Color(0xFF818CF8),
          onPrimary: const Color(0xFF14153A),
          primaryContainer: const Color(0xFF2A2D5E),
          onPrimaryContainer: const Color(0xFFE0E7FF),
          secondary: const Color(0xFF2DD4BF),
          tertiary: const Color(0xFFFBBF24),
          error: const Color(0xFFFB7185),
          surface: const Color(0xFF14151C),
          onSurface: const Color(0xFFF2F3F8),
          onSurfaceVariant: const Color(0xFF9A9DB2),
          outline: const Color(0xFF7C8096),
          outlineVariant: const Color(0xFF2A2C38),
          surfaceContainerHighest: const Color(0xFF1F212B),
        ),
        background: const Color(0xFF0C0D12),
      );

  static ThemeData _build(ColorScheme scheme, {required Color background}) {
    final isDark = scheme.brightness == Brightness.dark;
    final shadow = Colors.black.withValues(alpha: isDark ? 0.0 : 0.07);
    RoundedRectangleBorder round(double r) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));

    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: scheme.brightness);
    // Numbers (percentages, times) use tabular figures so they don't jiggle.
    const tab = [FontFeature.tabularFigures()];
    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontFeatures: tab),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.35),
    );

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: text,
      // InkSparkle needs a shader that only ships for Android; elsewhere use the classic ripple.
      splashFactory: defaultTargetPlatform == TargetPlatform.android ? InkSparkle.splashFactory : InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            fontSize: 21, fontWeight: FontWeight.w800, color: scheme.onSurface, letterSpacing: -0.4),
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 0 : 1.5,
        shadowColor: shadow,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: round(16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: shadow,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: round(16),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontSize: 12,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: s.contains(WidgetState.selected) ? scheme.onSurface : scheme.onSurfaceVariant,
            )),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: isDark ? 0 : 3,
        highlightElevation: 1,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: round(18),
        extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.1),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: round(14),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: round(14),
          side: BorderSide(color: scheme.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            shape: round(12), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.7 : 0.6),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: ChipThemeData(
        shape: round(10),
        side: BorderSide(color: scheme.outlineVariant),
        selectedColor: scheme.primaryContainer,
        backgroundColor: scheme.surface,
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface, fontSize: 13),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
      ),
      dialogTheme: DialogThemeData(
        shape: round(24),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: round(14),
        backgroundColor: isDark ? const Color(0xFF2A2C38) : const Color(0xFF1B1D2A),
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        actionTextColor: const Color(0xFFA5B4FC),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearTrackColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}

class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class AppRadius {
  AppRadius._();
  static const chip = 10.0;
  static const card = 16.0;
  static const sheet = 24.0;
}

class AppMotion {
  AppMotion._();
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 350);
  static const curve = Curves.easeOutCubic;
}
