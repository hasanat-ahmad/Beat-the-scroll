import 'package:flutter/material.dart';

/// Shared values for the whole app. Screens read colours, spacing and type
/// through `Theme.of(context)`, never from literals.
///
/// Direction: kitchen timer. Ink on light grey paper, Work Sans, no
/// decoration. Orange is reserved for time: the wedge of time left on the
/// focus dial and the filled blocks of today's goal. Nothing else is orange.
abstract final class AppColors {
  static const paper = Color(0xFFF4F4F2);
  static const sheet = Color(0xFFFFFFFF);
  static const ink = Color(0xFF1A1A1A);

  /// Secondary text. 5:1 on paper.
  static const muted = Color(0xFF65655F);
  static const rule = Color(0xFFE2E2DE);
  static const outline = Color(0xFFCFCFCA);

  /// Empty goal blocks and unfilled tracks.
  static const track = Color(0xFFDADAD6);

  /// The one accent: time.
  static const time = Color(0xFFF05A1A);
  static const error = Color(0xFFB42318);
}

/// Spacing scale on a base of 4.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const page = 28.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

abstract final class Radii {
  static const control = 10.0;
  static const block = 2.0;
  static const dialog = 14.0;
}

/// Digits that keep their width, so a ticking timer does not jitter.
const tabularFigures = [FontFeature.tabularFigures()];

const _font = 'WorkSans';

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.ink,
    onPrimary: AppColors.paper,
    secondary: AppColors.ink,
    onSecondary: AppColors.paper,
    tertiary: AppColors.time,
    onTertiary: AppColors.sheet,
    error: AppColors.error,
    onError: AppColors.sheet,
    surface: AppColors.paper,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: AppColors.sheet,
    surfaceContainerLow: AppColors.sheet,
    surfaceContainer: AppColors.sheet,
    surfaceContainerHigh: AppColors.sheet,
    surfaceContainerHighest: Color(0xFFEAEAE6),
    outline: AppColors.outline,
    outlineVariant: AppColors.rule,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: _font);
  final t = base.textTheme;
  final text = t.copyWith(
    // Focus timer digits.
    displayLarge: t.displayLarge?.copyWith(
      fontSize: 56,
      fontWeight: FontWeight.w500,
      letterSpacing: -1,
      height: 1,
      fontFeatures: tabularFigures,
    ),
    // Today's minutes on the dashboard.
    displayMedium: t.displayMedium?.copyWith(
      fontSize: 64,
      fontWeight: FontWeight.w500,
      letterSpacing: -2,
      height: 1,
      fontFeatures: tabularFigures,
    ),
    // Screen titles.
    headlineMedium: t.headlineMedium?.copyWith(
      fontSize: 30,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
    ),
    // Stat numbers.
    headlineSmall: t.headlineSmall?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w500,
      fontFeatures: tabularFigures,
    ),
    titleLarge: t.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w600),
    titleMedium: t.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 15, height: 1.45),
    bodySmall: t.bodySmall?.copyWith(fontSize: 13, height: 1.45),
    labelLarge: t.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
  ).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);

  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.control),
  );
  const controlSize = Size(64, 54);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: Space.page,
      titleTextStyle: text.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.paper,
        disabledBackgroundColor: AppColors.track,
        disabledForegroundColor: AppColors.muted,
        minimumSize: controlSize,
        shape: controlShape,
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: controlSize,
        shape: controlShape,
        textStyle: text.labelLarge,
        side: const BorderSide(color: AppColors.outline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        shape: controlShape,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.ink),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 2,
      activeTrackColor: AppColors.ink,
      inactiveTrackColor: AppColors.track,
      thumbColor: AppColors.ink,
      overlayColor: Color(0x141A1A1A),
      valueIndicatorColor: AppColors.ink,
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.paper,
      selectedColor: AppColors.ink,
      checkmarkColor: AppColors.paper,
      labelStyle: text.bodyMedium,
      secondaryLabelStyle: text.bodyMedium?.copyWith(color: AppColors.paper),
      side: const BorderSide(color: AppColors.outline),
      shape: controlShape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.sheet,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.ink,
      linearTrackColor: AppColors.track,
      circularTrackColor: Colors.transparent,
      linearMinHeight: 2,
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.rule,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.muted,
      contentPadding: EdgeInsets.symmetric(horizontal: Space.page),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.dialog),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.paper),
      behavior: SnackBarBehavior.floating,
      shape: controlShape,
    ),
  );
}
