import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models/models.dart';

/// White canvas, black ink, and a small set of solid pastel "tiles" used for
/// data (severity, category, stats). No gradients anywhere.
abstract final class AppColors {
  static const canvas = Color(0xFFFFFFFF);

  /// Very light page tone that white cards sit on (dashboard, detail).
  static const page = Color(0xFFF6F6F8);
  static const surface = Color(0xFFF3F3F6);
  static const surfaceHigh = Color(0xFFE8E8ED);
  static const line = Color(0xFFEDEDF1);
  static const ink = Color(0xFF0B0B0F);
  static const inkSoft = Color(0xFF3A3A44);
  static const muted = Color(0xFF6E6E7A);
  static const subtle = Color(0xFFA3A3AE);

  static const lavender = Tile(Color(0xFFEEEAFF), Color(0xFF5B3FD9));
  static const sky = Tile(Color(0xFFE2F0FF), Color(0xFF1A6FD1));
  static const mint = Tile(Color(0xFFDBF6E8), Color(0xFF0F8A4F));
  static const peach = Tile(Color(0xFFFFEADB), Color(0xFFD2581A));
  static const rose = Tile(Color(0xFFFFE3E8), Color(0xFFD1233F));
  static const lemon = Tile(Color(0xFFFFF3C4), Color(0xFF9A6E00));
  static const neutral = Tile(surface, inkSoft);

  static Tile severity(BugSeverity s) => switch (s) {
        BugSeverity.low => mint,
        BugSeverity.medium => lemon,
        BugSeverity.high => peach,
        BugSeverity.critical => rose,
      };

  static Tile category(BugCategory c) => switch (c) {
        BugCategory.crash => rose,
        BugCategory.ui => lavender,
        BugCategory.performance => sky,
        BugCategory.functionality => mint,
        BugCategory.other => neutral,
      };
}

/// A solid background + matching foreground colour pair.
class Tile {
  const Tile(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

/// Layered, low-contrast shadows: depth without borders.
abstract final class AppShadows {
  static const soft = [
    BoxShadow(color: Color(0x0A0B0B0F), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F0B0B0F), blurRadius: 24, offset: Offset(0, 8), spreadRadius: -6),
  ];

  static const lifted = [
    BoxShadow(color: Color(0x0F0B0B0F), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x1F0B0B0F), blurRadius: 40, offset: Offset(0, 18), spreadRadius: -12),
  ];
}

abstract final class AppTheme {
  static const fontFamily = 'PlusJakartaSans';
  static const radius = 24.0;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.ink,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.ink,
      onPrimary: Colors.white,
      secondary: AppColors.lavender.fg,
      surface: AppColors.canvas,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.line,
      outlineVariant: AppColors.line,
      error: AppColors.rose.fg,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: fontFamily);
    final t = base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink, fontFamily: fontFamily);

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: c, width: w),
        );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: InkSparkle.splashFactory,
      textTheme: t.copyWith(
        displaySmall: t.displaySmall?.copyWith(
          fontSize: 38,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.6,
          height: 1.04,
        ),
        headlineMedium: t.headlineMedium?.copyWith(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.1,
          height: 1.1,
        ),
        headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.7),
        titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
        bodyLarge: t.bodyLarge?.copyWith(color: AppColors.muted, height: 1.5, letterSpacing: -0.1),
        bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
        labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.1),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.ink,
        titleTextStyle: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // Grey at rest, white when focused (paired with the ink border).
        fillColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.focused) ? AppColors.canvas : AppColors.surface,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
        border: border(Colors.transparent),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(AppColors.ink, 1.6),
        errorBorder: border(AppColors.rose.fg.withValues(alpha: 0.6)),
        focusedErrorBorder: border(AppColors.rose.fg, 1.6),
        hintStyle: const TextStyle(color: AppColors.subtle, fontWeight: FontWeight.w500),
        prefixIconColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.focused) ? AppColors.ink : AppColors.subtle,
        ),
        errorStyle: TextStyle(color: AppColors.rose.fg, fontWeight: FontWeight.w600),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.ink,
        labelStyle: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        showCheckmark: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.canvas,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.ink,
        linearTrackColor: AppColors.surfaceHigh,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontFamily: fontFamily,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: t.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontFamily: fontFamily),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SoftSlideTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}

/// Fade + short horizontal slide, similar to Material "shared axis X".
class _SoftSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final outgoing = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(curved),
        child: FadeTransition(
          opacity: Tween<double>(begin: 1, end: 0.0).animate(outgoing),
          child: SlideTransition(
            position: Tween(begin: Offset.zero, end: const Offset(-0.08, 0)).animate(outgoing),
            child: child,
          ),
        ),
      ),
    );
  }
}
