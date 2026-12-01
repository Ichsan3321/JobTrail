import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF4E46D8);
  static const primaryDark = Color(0xFF3B32AA);
  static const primaryLight = Color(0xFFECE9FF);
  static const mint = Color(0xFF2DD4A7);
  static const mintDark = Color(0xFF10A982);
  static const peach = Color(0xFFFFB37A);
  static const peachTint = Color(0xFFFFF4EC);
  static const error = Color(0xFFB91C1C);
  static const errorTint = Color(0xFFFFF1F2);
  static const navy = Color(0xFF181A35);
  static const gray = Color(0xFF545D73);
  static const muted = Color(0xFF616A80);
  static const background = Color(0xFFF6F7FB);
  static const surfaceLow = Color(0xFFFAFAFD);
  static const surfaceHigh = Color(0xFFF0EEFA);
  static const border = Color(0xFFE2E5F0);
  static const controlOutline = Color(0xFF8188A0);
  static const white = Color(0xFFFFFFFF);

  static const signatureStart = Color(0xFF272066);
  static const signatureEnd = Color(0xFF4A3DC2);
  static const onSignatureMuted = Color(0xFFEDE8FF);
  static const signatureTrack = Color(0xFF8D83DD);
  static const signatureProgress = Color(0xFFA4F4CD);
  static const agendaTint = Color(0xFFEEF6FC);
  static const accentBorder = Color(0xFFDAD3FF);

  static const signatureGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [signatureStart, signatureEnd],
  );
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
  static const card = 18.0;
  static const button = 12.0;
  static const chip = 8.0;
  static const sheet = 24.0;
  static const hero = 24.0;
}

abstract final class AppTypography {
  static const headingFamily = 'Poppins';
  static const bodyFamily = 'Plus Jakarta Sans';
  static const heading = TextStyle(
    fontFamily: headingFamily,
    fontSize: 26,
    height: 34 / 26,
    letterSpacing: -0.45,
    fontWeight: FontWeight.w600,
    color: AppColors.navy,
  );
  static const section = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 17,
    height: 24 / 17,
    fontWeight: FontWeight.w700,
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
  static const displayMetric = TextStyle(
    fontFamily: headingFamily,
    fontSize: 38,
    height: 1.15,
    fontWeight: FontWeight.w600,
    letterSpacing: -1,
    fontFeatures: [FontFeature.tabularFigures()],
    color: AppColors.navy,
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
