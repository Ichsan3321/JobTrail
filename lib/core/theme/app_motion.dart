import 'package:flutter/material.dart';

abstract final class AppMotion {
  static const press = Duration(milliseconds: 90);
  static const hover = Duration(milliseconds: 120);
  static const tooltip = Duration(milliseconds: 150);
  static const popoverIn = Duration(milliseconds: 160);
  static const popoverOut = Duration(milliseconds: 140);
  static const expansion = Duration(milliseconds: 220);
  static const dialogIn = Duration(milliseconds: 200);
  static const dialogOut = Duration(milliseconds: 180);
  static const sheetIn = Duration(milliseconds: 260);
  static const sheetOut = Duration(milliseconds: 220);
  static const page = Duration(milliseconds: 220);
  static const navigation = Duration(milliseconds: 200);
  static const theme = Duration(milliseconds: 200);
  static const feedback = Duration(milliseconds: 200);
  static const shimmer = Duration(milliseconds: 1600);
  static const reveal = Duration(milliseconds: 140);

  static const standard = Cubic(.2, 0, 0, 1);
  static const enter = Cubic(.16, 1, .3, 1);
  static const exit = Cubic(.4, 0, 1, 1);

  static bool reduce(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration duration(BuildContext context, Duration normal) =>
      reduce(context) ? Duration.zero : normal;

  /// Opt in at a route's existing call site, without changing its destination.
  static PageRoute<T> pageRoute<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    final transition = duration(context, page);
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: transition,
      reverseTransitionDuration: transition,
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: standard)),
        child: child,
      ),
    );
  }
}
