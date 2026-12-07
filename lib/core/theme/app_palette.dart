import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';
import '../../models/recruitment_status.dart';

enum _AppColorRole {
  background,
  surface,
  surfaceLow,
  surfaceContainer,
  surfaceHigh,
  primary,
  onPrimary,
  primaryPressed,
  primaryContainer,
  onPrimaryContainer,
  secondary,
  onSecondary,
  textPrimary,
  textSecondary,
  outline,
  outlineVariant,
  focus,
  error,
  onError,
  errorPressed,
  errorContainer,
  onErrorContainer,
  warning,
  warningContainer,
  success,
  successContainer,
  information,
  informationContainer,
  scrim,
  criticalScrim,
  logoSurface,
  fallbackSurface,
  skeletonBase,
  skeletonHighlight,
  disabledSurface,
  disabledText,
  shadow,
  chartTrack,
  appliedInk,
  appliedContainer,
  screeningInk,
  screeningContainer,
  interviewInk,
  interviewContainer,
  offeringInk,
  offeringContainer,
  rejectedInk,
  rejectedContainer,
}

/// Frozen JobTrail V2 semantic colors. The released V1 constants and official
/// brand artwork retain their original values.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette._(this._values);

  static const light = AppPalette._({
    _AppColorRole.background: Color(0xFFF5F4F0),
    _AppColorRole.surface: Color(0xFFFFFFFF),
    _AppColorRole.surfaceLow: Color(0xFFFAF9F6),
    _AppColorRole.surfaceContainer: Color(0xFFECEAE3),
    _AppColorRole.surfaceHigh: Color(0xFFE4E2DA),
    _AppColorRole.primary: Color(0xFF4942C9),
    _AppColorRole.onPrimary: Color(0xFFFFFFFF),
    _AppColorRole.primaryPressed: Color(0xFF363099),
    _AppColorRole.primaryContainer: Color(0xFFE4E2FF),
    _AppColorRole.onPrimaryContainer: Color(0xFF1E1B5E),
    _AppColorRole.secondary: Color(0xFF0D7C60),
    _AppColorRole.onSecondary: Color(0xFFFFFFFF),
    _AppColorRole.textPrimary: Color(0xFF141522),
    _AppColorRole.textSecondary: Color(0xFF525466),
    _AppColorRole.outline: Color(0xFF727382),
    _AppColorRole.outlineVariant: Color(0xFFDDDAD0),
    _AppColorRole.focus: Color(0xFF4942C9),
    _AppColorRole.error: Color(0xFFB91C1C),
    _AppColorRole.onError: Color(0xFFFFFFFF),
    _AppColorRole.errorPressed: Color(0xFF941A1A),
    _AppColorRole.errorContainer: Color(0xFFFFF1F2),
    _AppColorRole.onErrorContainer: Color(0xFF9F1239),
    _AppColorRole.warning: Color(0xFF7A5208),
    _AppColorRole.warningContainer: Color(0xFFFBF0DA),
    _AppColorRole.success: Color(0xFF047857),
    _AppColorRole.successContainer: Color(0xFFD1FAE5),
    _AppColorRole.information: Color(0xFF0369A1),
    _AppColorRole.informationContainer: Color(0xFFE0F2FE),
    _AppColorRole.scrim: Color(0x611E2A4A),
    _AppColorRole.criticalScrim: Color(0x751E2A4A),
    _AppColorRole.logoSurface: Color(0xFFF8F9FC),
    _AppColorRole.fallbackSurface: Color(0xFFECEAE3),
    _AppColorRole.skeletonBase: Color(0xFFECEAE3),
    _AppColorRole.skeletonHighlight: Color(0xFFFFFFFF),
    _AppColorRole.disabledSurface: Color(0xFFE4E2DA),
    _AppColorRole.disabledText: Color(0xFF525466),
    _AppColorRole.shadow: Color(0x1A141522),
    _AppColorRole.chartTrack: Color(0xFFE4E2DA),
    _AppColorRole.appliedInk: Color(0xFF475569),
    _AppColorRole.appliedContainer: Color(0xFFF1F5F9),
    _AppColorRole.screeningInk: Color(0xFFB45309),
    _AppColorRole.screeningContainer: Color(0xFFFEF3C7),
    _AppColorRole.interviewInk: Color(0xFF0369A1),
    _AppColorRole.interviewContainer: Color(0xFFE0F2FE),
    _AppColorRole.offeringInk: Color(0xFF047857),
    _AppColorRole.offeringContainer: Color(0xFFD1FAE5),
    _AppColorRole.rejectedInk: Color(0xFFB91C1C),
    _AppColorRole.rejectedContainer: Color(0xFFFEE2E2),
  });

  static const midnight = AppPalette._({
    _AppColorRole.background: Color(0xFF10111B),
    _AppColorRole.surface: Color(0xFF191B29),
    _AppColorRole.surfaceLow: Color(0xFF0C0D16),
    _AppColorRole.surfaceContainer: Color(0xFF232537),
    _AppColorRole.surfaceHigh: Color(0xFF2C2F45),
    _AppColorRole.primary: Color(0xFF9485F5),
    _AppColorRole.onPrimary: Color(0xFF10111B),
    _AppColorRole.primaryPressed: Color(0xFFB0A4FF),
    _AppColorRole.primaryContainer: Color(0xFF4942C9),
    _AppColorRole.onPrimaryContainer: Color(0xFFF3F3FA),
    _AppColorRole.secondary: Color(0xFF4DD6AF),
    _AppColorRole.onSecondary: Color(0xFF052E24),
    _AppColorRole.textPrimary: Color(0xFFF3F3FA),
    _AppColorRole.textSecondary: Color(0xFFA6AABD),
    _AppColorRole.outline: Color(0xFF81869F),
    _AppColorRole.outlineVariant: Color(0xFF303344),
    _AppColorRole.focus: Color(0xFFB0A4FF),
    _AppColorRole.error: Color(0xFFFF897D),
    _AppColorRole.onError: Color(0xFF410002),
    _AppColorRole.errorPressed: Color(0xFFFFAA9F),
    _AppColorRole.errorContainer: Color(0xFF3B181B),
    _AppColorRole.onErrorContainer: Color(0xFFFFDAD6),
    _AppColorRole.warning: Color(0xFFF6C979),
    _AppColorRole.warningContainer: Color(0xFF352A1B),
    _AppColorRole.success: Color(0xFF4DD6AF),
    _AppColorRole.successContainer: Color(0xFF133B32),
    _AppColorRole.information: Color(0xFF7FD3F7),
    _AppColorRole.informationContainer: Color(0xFF192E3E),
    _AppColorRole.scrim: Color(0x9907080F),
    _AppColorRole.criticalScrim: Color(0xB807080F),
    _AppColorRole.logoSurface: Color(0xFFF8F9FC),
    _AppColorRole.fallbackSurface: Color(0xFF232537),
    _AppColorRole.skeletonBase: Color(0xFF232537),
    _AppColorRole.skeletonHighlight: Color(0xFF2C2F45),
    _AppColorRole.disabledSurface: Color(0xFF2C2F45),
    _AppColorRole.disabledText: Color(0xFFB2B5C9),
    _AppColorRole.shadow: Color(0x6607080F),
    _AppColorRole.chartTrack: Color(0xFF2C2F45),
    _AppColorRole.appliedInk: Color(0xFFB8C0FF),
    _AppColorRole.appliedContainer: Color(0xFF25294A),
    _AppColorRole.screeningInk: Color(0xFFF6C979),
    _AppColorRole.screeningContainer: Color(0xFF352A1B),
    _AppColorRole.interviewInk: Color(0xFFC8BAFF),
    _AppColorRole.interviewContainer: Color(0xFF2E254D),
    _AppColorRole.offeringInk: Color(0xFF4DD6AF),
    _AppColorRole.offeringContainer: Color(0xFF133B32),
    _AppColorRole.rejectedInk: Color(0xFFF49CA8),
    _AppColorRole.rejectedContainer: Color(0xFF361D24),
  });

  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark ? midnight : light);
  }

  final Map<_AppColorRole, Color> _values;

  Color get background => _values[_AppColorRole.background]!;
  Color get surface => _values[_AppColorRole.surface]!;
  Color get surfaceLow => _values[_AppColorRole.surfaceLow]!;
  Color get surfaceContainer => _values[_AppColorRole.surfaceContainer]!;
  Color get surfaceHigh => _values[_AppColorRole.surfaceHigh]!;
  Color get primary => _values[_AppColorRole.primary]!;
  Color get onPrimary => _values[_AppColorRole.onPrimary]!;
  Color get primaryPressed => _values[_AppColorRole.primaryPressed]!;
  Color get primaryContainer => _values[_AppColorRole.primaryContainer]!;
  Color get onPrimaryContainer => _values[_AppColorRole.onPrimaryContainer]!;
  Color get secondary => _values[_AppColorRole.secondary]!;
  Color get onSecondary => _values[_AppColorRole.onSecondary]!;
  Color get textPrimary => _values[_AppColorRole.textPrimary]!;
  Color get textSecondary => _values[_AppColorRole.textSecondary]!;
  Color get outline => _values[_AppColorRole.outline]!;
  Color get outlineVariant => _values[_AppColorRole.outlineVariant]!;
  Color get focus => _values[_AppColorRole.focus]!;
  Color get error => _values[_AppColorRole.error]!;
  Color get onError => _values[_AppColorRole.onError]!;
  Color get errorPressed => _values[_AppColorRole.errorPressed]!;
  Color get errorContainer => _values[_AppColorRole.errorContainer]!;
  Color get onErrorContainer => _values[_AppColorRole.onErrorContainer]!;
  Color get warning => _values[_AppColorRole.warning]!;
  Color get warningContainer => _values[_AppColorRole.warningContainer]!;
  Color get success => _values[_AppColorRole.success]!;
  Color get successContainer => _values[_AppColorRole.successContainer]!;
  Color get information => _values[_AppColorRole.information]!;
  Color get informationContainer =>
      _values[_AppColorRole.informationContainer]!;
  Color get scrim => _values[_AppColorRole.scrim]!;
  Color get criticalScrim => _values[_AppColorRole.criticalScrim]!;
  Color get logoSurface => _values[_AppColorRole.logoSurface]!;
  Color get fallbackSurface => _values[_AppColorRole.fallbackSurface]!;
  Color get skeletonBase => _values[_AppColorRole.skeletonBase]!;
  Color get skeletonHighlight => _values[_AppColorRole.skeletonHighlight]!;
  Color get disabledSurface => _values[_AppColorRole.disabledSurface]!;
  Color get disabledText => _values[_AppColorRole.disabledText]!;
  Color get shadow => _values[_AppColorRole.shadow]!;
  Color get chartTrack => _values[_AppColorRole.chartTrack]!;
  Color get appliedInk => _values[_AppColorRole.appliedInk]!;
  Color get appliedContainer => _values[_AppColorRole.appliedContainer]!;
  Color get screeningInk => _values[_AppColorRole.screeningInk]!;
  Color get screeningContainer => _values[_AppColorRole.screeningContainer]!;
  Color get interviewInk => _values[_AppColorRole.interviewInk]!;
  Color get interviewContainer => _values[_AppColorRole.interviewContainer]!;
  Color get offeringInk => _values[_AppColorRole.offeringInk]!;
  Color get offeringContainer => _values[_AppColorRole.offeringContainer]!;
  Color get rejectedInk => _values[_AppColorRole.rejectedInk]!;
  Color get rejectedContainer => _values[_AppColorRole.rejectedContainer]!;

  // Compatibility names for incremental migration of existing components.
  Color get primaryDark => primaryPressed;
  Color get primaryLight => primaryContainer;
  Color get mint => success;
  Color get mintDark => success;
  Color get peach => warning;
  Color get peachTint => warningContainer;
  Color get errorTint => errorContainer;
  Color get navy => textPrimary;
  Color get gray => textSecondary;
  Color get border => outlineVariant;
  Color get white => surface;

  AppV2Type get typography => AppV2Type(this);

  Color statusInk(RecruitmentStatus status) => switch (status) {
    RecruitmentStatus.applied => appliedInk,
    RecruitmentStatus.screening || RecruitmentStatus.test => screeningInk,
    RecruitmentStatus.interview => interviewInk,
    RecruitmentStatus.offering => offeringInk,
    RecruitmentStatus.rejected => rejectedInk,
  };

  Color statusContainer(RecruitmentStatus status) => switch (status) {
    RecruitmentStatus.applied => appliedContainer,
    RecruitmentStatus.screening || RecruitmentStatus.test => screeningContainer,
    RecruitmentStatus.interview => interviewContainer,
    RecruitmentStatus.offering => offeringContainer,
    RecruitmentStatus.rejected => rejectedContainer,
  };

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null || identical(this, other)) return this;
    return AppPalette._({
      for (final role in _AppColorRole.values)
        role: Color.lerp(_values[role], other._values[role], t)!,
    });
  }
}

class AppV2Type {
  const AppV2Type(this.palette);

  final AppPalette palette;

  TextStyle get display => _heading(36, 42, -.75, FontWeight.w700);
  TextStyle get heading => _heading(24, 30, -.4, FontWeight.w600);
  TextStyle get section => _heading(18, 24, -.25, FontWeight.w600);
  TextStyle get cardTitle => _heading(16, 22, -.1, FontWeight.w600);
  TextStyle get metric => _heading(28, 34, -.5, FontWeight.w700);
  TextStyle get body => _body(14, 20, 0, FontWeight.w400);
  TextStyle get strong => _body(14, 20, 0, FontWeight.w600);
  TextStyle get caption => _body(12, 17, .1, FontWeight.w400, supporting: true);
  TextStyle get label => _body(12, 16, .15, FontWeight.w600);
  TextStyle get button => _body(13, 18, .1, FontWeight.w600);
  TextStyle get metadata =>
      _body(11, 14, .2, FontWeight.w500, supporting: true);
  TextStyle get navigation =>
      _body(11, 14, 0, FontWeight.w600, supporting: true);

  TextStyle _heading(
    double size,
    double height,
    double spacing,
    FontWeight weight,
  ) => TextStyle(
    fontFamily: AppTypography.headingFamily,
    fontSize: size,
    height: height / size,
    letterSpacing: spacing,
    fontWeight: weight,
    color: palette.textPrimary,
  );

  TextStyle _body(
    double size,
    double height,
    double spacing,
    FontWeight weight, {
    bool supporting = false,
  }) => TextStyle(
    fontFamily: AppTypography.bodyFamily,
    fontSize: size,
    height: height / size,
    letterSpacing: spacing,
    fontWeight: weight,
    color: supporting ? palette.textSecondary : palette.textPrimary,
  );
}
