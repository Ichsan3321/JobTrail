import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';

abstract final class AppLayout {
  static const tablet = 768.0;
  static const desktop = 1024.0;
  static const maxContent = 1200.0;
  static const modalWidth = 560.0;
  static const confirmationWidth = 440.0;
  static const panelWidth = 480.0;

  static double gutter(double width) => width >= desktop
      ? AppSpacing.xl
      : width >= tablet
      ? AppSpacing.lg
      : AppSpacing.md;
}

/// Keeps the same content tree while its container reflows.
class AppContentWidth extends StatelessWidget {
  const AppContentWidth({
    super.key,
    required this.child,
    this.maxWidth = AppLayout.maxContent,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.gutter(constraints.maxWidth),
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// Keeps destinations awaiting redesign at the released maximum width.
class LegacyContentWidth extends StatelessWidget {
  const LegacyContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: child,
    ),
  );
}
