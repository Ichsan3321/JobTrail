import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF5B5BF0);
  static const primaryDark = Color(0xFF4343C9);
  static const primaryLight = Color(0xFFEEEEFF);
  static const mint = Color(0xFF2DD4A7);
  static const mintDark = Color(0xFF10A982);
  static const peach = Color(0xFFFFB37A);
  static const peachTint = Color(0xFFFFF4EC);
  static const error = Color(0xFFB91C1C);
  static const errorTint = Color(0xFFFFF1F2);
  static const navy = Color(0xFF1E2A4A);
  static const gray = Color(0xFF5A6380);
  static const muted = Color(0xFF686F84);
  static const background = Color(0xFFF7F7FC);
  static const surfaceLow = Color(0xFFFAFAFF);
  static const surfaceHigh = Color(0xFFEEEEF6);
  static const border = Color(0xFFE4E4F0);
  static const controlOutline = Color(0xFF828AA1);
  static const white = Color(0xFFFFFFFF);
}

abstract final class AppSpacing {
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class AppLayout {
  static const workspaceWidth = 1040.0;
  static const twoColumnWidth = 860.0;
  static const formWidth = 720.0;
  static const authWidth = 440.0;
  static const sheetWidth = 560.0;
  static const dialogWidth = 480.0;
  static const navWidth = 640.0;
}

abstract final class AppRadius {
  static const card = 14.0;
  static const button = 10.0;
  static const chip = 8.0;
  static const sheet = 20.0;
}

abstract final class AppTypography {
  static const headingFamily = 'Poppins';
  static const bodyFamily = 'Plus Jakarta Sans';
  static const heading = TextStyle(
    fontFamily: headingFamily,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    color: AppColors.navy,
  );
  static const section = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    color: AppColors.navy,
  );
  static const body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14,
    height: 21 / 14,
    color: AppColors.navy,
  );
  static const label = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w600,
    color: AppColors.gray,
  );
  static const caption = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );
  static const metric = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    color: AppColors.navy,
  );
}
