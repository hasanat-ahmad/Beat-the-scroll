import 'package:flutter/material.dart';

/// Shared values for the whole app. Every screen reads colours, spacing and
/// type from here (through `Theme.of(context)`), never from literals.
///
/// Direction: ink and highlighter. Ink navy carries the interface; highlighter
/// yellow is reserved for progress and earned points.
abstract final class AppColors {
  static const ink = Color(0xFF1E2B4A);
  static const paper = Color(0xFFF4F6F9);
  static const sheet = Color(0xFFFFFFFF);
  static const graphite = Color(0xFF23272F);
  static const pencil = Color(0xFF5E6675);
  static const rule = Color(0xFFD9DEE6);
  static const highlighter = Color(0xFFF5C842);
  static const onHighlighter = Color(0xFF3A2E05);
  static const error = Color(0xFFB42318);

  static const inkDark = Color(0xFFA9BCEB);
  static const paperDark = Color(0xFF12161F);
  static const sheetDark = Color(0xFF1A202C);
  static const graphiteDark = Color(0xFFE7EAF0);
  static const pencilDark = Color(0xFFA0A8B8);
  static const ruleDark = Color(0xFF2E3647);
  static const errorDark = Color(0xFFF97066);
}

/// Spacing scale on a base of 4.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

abstract final class Radii {
  static const control = 12.0;
  static const bar = 4.0;
}

/// Digits that keep their width, so a ticking timer does not jitter.
const tabularFigures = [FontFeature.tabularFigures()];

ThemeData buildLightTheme() => _build(
      const ColorScheme(
        brightness: Brightness.light,
        primary: AppColors.ink,
        onPrimary: AppColors.sheet,
        secondary: AppColors.ink,
        onSecondary: AppColors.sheet,
        tertiary: AppColors.highlighter,
        onTertiary: AppColors.onHighlighter,
        error: AppColors.error,
        onError: AppColors.sheet,
        surface: AppColors.paper,
        onSurface: AppColors.graphite,
        onSurfaceVariant: AppColors.pencil,
        surfaceContainerLowest: AppColors.sheet,
        surfaceContainer: AppColors.sheet,
        surfaceContainerHigh: AppColors.sheet,
        outline: AppColors.pencil,
        outlineVariant: AppColors.rule,
      ),
    );

ThemeData buildDarkTheme() => _build(
      const ColorScheme(
        brightness: Brightness.dark,
        primary: AppColors.inkDark,
        onPrimary: AppColors.paperDark,
        secondary: AppColors.inkDark,
        onSecondary: AppColors.paperDark,
        tertiary: AppColors.highlighter,
        onTertiary: AppColors.onHighlighter,
        error: AppColors.errorDark,
        onError: AppColors.paperDark,
        surface: AppColors.paperDark,
        onSurface: AppColors.graphiteDark,
        onSurfaceVariant: AppColors.pencilDark,
        surfaceContainerLowest: AppColors.sheetDark,
        surfaceContainer: AppColors.sheetDark,
        surfaceContainerHigh: AppColors.sheetDark,
        outline: AppColors.pencilDark,
        outlineVariant: AppColors.ruleDark,
      ),
    );

ThemeData _build(ColorScheme scheme) {
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final text = base.textTheme.copyWith(
    // The focus timer's digits.
    displayLarge: base.textTheme.displayLarge?.copyWith(
      fontSize: 88,
      fontWeight: FontWeight.w300,
      letterSpacing: -2,
      height: 1,
      fontFeatures: tabularFigures,
    ),
    // Big numbers on the dashboard.
    displaySmall: base.textTheme.displaySmall?.copyWith(
      fontSize: 40,
      fontWeight: FontWeight.w600,
      letterSpacing: -1,
      height: 1.05,
      fontFeatures: tabularFigures,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
  ).apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );

  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.control),
  );
  const controlPadding = EdgeInsets.symmetric(
    horizontal: Space.lg,
    vertical: Space.md,
  );

  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: Space.lg,
      titleTextStyle: text.headlineSmall,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.tertiary,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.onTertiary
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: controlShape,
        padding: controlPadding,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: controlShape,
        padding: controlPadding,
        textStyle: text.labelLarge,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
        side: BorderSide(color: scheme.outlineVariant),
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLowest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.tertiary,
      linearTrackColor: scheme.outlineVariant,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 14,
      borderRadius: BorderRadius.circular(Radii.bar),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.control * 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: controlShape,
    ),
  );
}
