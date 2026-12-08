import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_motion.dart';

/// Selection stays visible underneath the independent keyboard focus outline.
class AppInteractiveSurface extends StatefulWidget {
  const AppInteractiveSurface({
    super.key,
    required this.child,
    required this.onPressed,
    this.selected,
    this.focusNode,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.radius = AppRadius.button,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final bool? selected;
  final FocusNode? focusNode;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  State<AppInteractiveSurface> createState() => _AppInteractiveSurfaceState();
}

class _AppInteractiveSurfaceState extends State<AppInteractiveSurface> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      selected: widget.selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          statesController: _states,
          focusNode: widget.focusNode,
          onTap: widget.onPressed,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          child: ListenableBuilder(
            listenable: _states,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
            builder: (context, child) {
              final pressed = _states.value.contains(WidgetState.pressed);
              final focused = _states.value.contains(WidgetState.focused);
              final highlighted =
                  widget.selected == true ||
                  _states.value.contains(WidgetState.hovered);
              return AnimatedContainer(
                duration: AppMotion.duration(
                  context,
                  pressed ? AppMotion.press : AppMotion.hover,
                ),
                curve: AppMotion.standard,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: pressed
                      ? AppPalette.of(context).surfaceHigh
                      : highlighted
                      ? AppPalette.of(context).primaryLight
                      : AppPalette.of(context).white,
                  border: Border.all(
                    color: focused
                        ? AppPalette.of(context).primaryDark
                        : AppPalette.of(context).border,
                    width: AppControl.focusWidth,
                    strokeAlign: BorderSide.strokeAlignInside,
                  ),
                ),
                child: child,
              );
            },
          ),
        ),
      ),
    );
  }
}

class AppSelectionControl extends StatelessWidget {
  const AppSelectionControl({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppInteractiveSurface(
    selected: selected,
    onPressed: onPressed,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected) ...[
          ExcludeSemantics(
            child: Icon(
              Icons.check,
              size: 16,
              color: AppPalette.of(context).primaryDark,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            style: AppPalette.of(context).typography.strong.copyWith(
              color: selected || onPressed == null
                  ? AppPalette.of(context).gray
                  : AppPalette.of(context).navy,
            ),
          ),
        ),
      ],
    ),
  );
}
