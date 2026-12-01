import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';

abstract final class AppTheme {
  static const _controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
  );

  static final _focusSide = WidgetStateProperty.resolveWith<BorderSide?>((
    states,
  ) {
    if (states.contains(WidgetState.focused)) {
      return const BorderSide(color: AppColors.primaryDark, width: 2);
    }
    return null;
  });

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      fontFamily: AppTypography.bodyFamily,
      focusColor: AppColors.primaryLight,
      hoverColor: const Color(0x123B32AA),
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.white,
        primaryContainer: AppColors.primaryLight,
        onPrimaryContainer: AppColors.primaryDark,
        secondary: AppColors.mint,
        onSecondary: AppColors.navy,
        tertiary: AppColors.peach,
        onTertiary: AppColors.navy,
        error: AppColors.error,
        onError: AppColors.white,
        errorContainer: AppColors.errorTint,
        onErrorContainer: AppColors.error,
        surface: AppColors.white,
        onSurface: AppColors.navy,
        surfaceContainerLowest: AppColors.white,
        surfaceContainerLow: AppColors.surfaceLow,
        surfaceContainer: AppColors.background,
        surfaceContainerHigh: AppColors.surfaceHigh,
        surfaceContainerHighest: AppColors.border,
        outline: AppColors.border,
      ),
    );
    final colors = base.colorScheme;
    final text = base.textTheme;
    return base.copyWith(
      scaffoldBackgroundColor: colors.surfaceContainer,
      textTheme: text.copyWith(
        displayLarge: text.displayLarge?.copyWith(
          fontFamily: AppTypography.headingFamily,
        ),
        displayMedium: text.displayMedium?.copyWith(
          fontFamily: AppTypography.headingFamily,
        ),
        displaySmall: text.displaySmall?.copyWith(
          fontFamily: AppTypography.headingFamily,
        ),
        headlineLarge: AppTypography.heading.copyWith(fontSize: 32),
        headlineMedium: AppTypography.heading,
        headlineSmall: AppTypography.section,
        titleLarge: AppTypography.section,
        bodyLarge: AppTypography.body.copyWith(fontSize: 16),
        bodyMedium: AppTypography.body,
        bodySmall: AppTypography.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.onSurface,
        titleTextStyle: AppTypography.section,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainerLowest,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: colors.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: _controlShape,
        ).copyWith(side: _focusSide),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: AppColors.primaryDark,
              shape: _controlShape,
            ).copyWith(
              side: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return const BorderSide(color: AppColors.border);
                }
                if (states.contains(WidgetState.focused)) {
                  return const BorderSide(
                    color: AppColors.primaryDark,
                    width: 2,
                  );
                }
                return const BorderSide(color: AppColors.controlOutline);
              }),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          minimumSize: const Size(48, 48),
          shape: _controlShape,
        ).copyWith(side: _focusSide),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        hintStyle: AppTypography.body.copyWith(color: AppColors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.controlOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.primaryDark, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: const WidgetStatePropertyAll(AppTypography.label),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        modalBackgroundColor: colors.surface,
        constraints: const BoxConstraints(maxWidth: AppLayout.sheetWidth),
        modalBarrierColor: const Color(0x80181A35),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      dialogTheme: const DialogThemeData(
        constraints: BoxConstraints(
          minWidth: 280,
          maxWidth: AppLayout.dialogWidth,
        ),
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
        ),
        titleTextStyle: AppTypography.section,
        contentTextStyle: AppTypography.body,
      ),
    );
  }
}
