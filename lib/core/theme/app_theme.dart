import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';
import 'app_palette.dart';

abstract final class AppTheme {
  static final light = _build(AppPalette.light, Brightness.light);
  static final midnight = _build(AppPalette.midnight, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final colors = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      primaryContainer: palette.primaryContainer,
      onPrimaryContainer: palette.onPrimaryContainer,
      secondary: palette.secondary,
      onSecondary: palette.onSecondary,
      tertiary: palette.warning,
      onTertiary: palette.textPrimary,
      tertiaryContainer: palette.warningContainer,
      onTertiaryContainer: palette.warning,
      error: palette.error,
      onError: palette.onError,
      errorContainer: palette.errorContainer,
      onErrorContainer: palette.onErrorContainer,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      surfaceContainerLowest: palette.surfaceLow,
      surfaceContainerLow: palette.surfaceLow,
      surfaceContainer: palette.surfaceContainer,
      surfaceContainerHigh: palette.surfaceHigh,
      surfaceContainerHighest: palette.surfaceHigh,
      outline: palette.outline,
      outlineVariant: palette.outlineVariant,
      scrim: palette.scrim,
      shadow: palette.shadow,
    );
    final base = ThemeData(
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      fontFamily: AppTypography.bodyFamily,
      colorScheme: colors,
      extensions: [palette],
    );
    final type = palette.typography;
    OutlineInputBorder fieldBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      scaffoldBackgroundColor: palette.background,
      disabledColor: palette.disabledText,
      dividerColor: palette.outlineVariant,
      textTheme: base.textTheme.copyWith(
        displayLarge: type.display,
        displayMedium: type.display,
        displaySmall: type.metric,
        headlineLarge: type.display,
        headlineMedium: type.heading,
        headlineSmall: type.section,
        titleLarge: type.section,
        titleMedium: type.cardTitle,
        titleSmall: type.strong,
        bodyLarge: type.body,
        bodyMedium: type.body,
        bodySmall: type.caption,
        labelLarge: type.button,
        labelMedium: type.label,
        labelSmall: type.metadata,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        titleTextStyle: type.section,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: AppControl.target,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: type.label,
        hintStyle: type.caption,
        border: fieldBorder(palette.outline),
        enabledBorder: fieldBorder(palette.outline),
        disabledBorder: fieldBorder(palette.outlineVariant),
        focusedBorder: fieldBorder(palette.focus, width: AppControl.focusWidth),
        errorBorder: fieldBorder(palette.error),
        focusedErrorBorder: fieldBorder(
          palette.error,
          width: AppControl.focusWidth,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(type.navigation),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        modalBackgroundColor: palette.surface,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
