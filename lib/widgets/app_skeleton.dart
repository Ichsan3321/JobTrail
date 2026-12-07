import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';

enum AppSkeletonTone { light, indigo }

/// One phase for the entire visible placeholder region. Retained tabs must
/// pass their selected state in [visible] when retaining an IndexedStack child.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    required this.label,
    required this.child,
    this.tone = AppSkeletonTone.light,
    this.visible = true,
  });

  final Widget child;
  final String label;
  final AppSkeletonTone tone;
  final bool visible;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _phase = AnimationController(
    vsync: this,
    duration: AppMotion.shimmer,
  );
  bool _canAnimate = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground = _isVisible(binding.lifecycleState);
    binding.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _canAnimate =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        TickerMode.valuesOf(context).enabled &&
        !AppMotion.reduce(context);
    _sync();
  }

  @override
  void didUpdateWidget(AppSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _sync();
  }

  // A desktop window can be visible while inactive. Stop only when the
  // platform hides, pauses or detaches the app.
  bool _isVisible(AppLifecycleState? state) =>
      state == null ||
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _foreground = _isVisible(state));
    _sync();
  }

  bool get _animates => _canAnimate && _foreground && widget.visible;

  void _sync() {
    if (_animates) {
      if (!_phase.isAnimating) _phase.repeat();
    } else {
      _phase.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final indigo = widget.tone == AppSkeletonTone.indigo;
    final base = indigo ? AppSkeletonColors.indigoBase : palette.skeletonBase;
    final highlight = indigo
        ? AppSkeletonColors.indigoHighlight
        : palette.skeletonHighlight;
    final shapes = _SkeletonPalette(base: base, child: widget.child);
    return Semantics(
      label: widget.label,
      liveRegion: true,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: _animates
            ? AnimatedBuilder(
                animation: _phase,
                child: shapes,
                builder: (context, child) => ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) {
                    final center = rect.width * (1.6 * _phase.value - .3);
                    final halfBand = rect.width * .24;
                    return LinearGradient(
                      colors: [
                        highlight.withValues(alpha: 0),
                        highlight.withValues(alpha: indigo ? .72 : 1),
                        highlight.withValues(alpha: 0),
                      ],
                    ).createShader(
                      Rect.fromLTRB(
                        center - halfBand,
                        0,
                        center + halfBand,
                        rect.height,
                      ),
                    );
                  },
                  child: child,
                ),
              )
            : shapes,
      ),
    );
  }
}

class _SkeletonPalette extends InheritedWidget {
  const _SkeletonPalette({required this.base, required super.child});

  final Color base;

  @override
  bool updateShouldNotify(_SkeletonPalette oldWidget) => oldWidget.base != base;
}

class AppSkeletonShape extends StatelessWidget {
  const AppSkeletonShape({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = AppRadius.line,
  });

  const AppSkeletonShape.avatar({super.key, double size = 44})
    : width = size,
      height = size,
      radius = AppRadius.chip;

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color:
            context
                .dependOnInheritedWidgetOfExactType<_SkeletonPalette>()
                ?.base ??
            AppSkeletonColors.lightBase,
      ),
    ),
  );
}
