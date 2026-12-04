import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_layout.dart';
import '../core/theme/app_motion.dart';
import 'app_button.dart';

enum AppTaskPlacement { adaptive, confirmation, sidePanel }

typedef AppTaskBuilder<T> = Widget Function(
  BuildContext context,
  AppTaskActions<T> actions,
);

class AppTaskActions<T> {
  AppTaskActions._(this.dismiss, this.complete);

  /// Dismisses through the caller's draft or reconciliation guard.
  final Future<void> Function() dismiss;

  /// Call only after the task outcome permits returning to the invoking screen.
  final void Function([T? result]) complete;
}

final _activeTask = Expando<Route<Object?>>('active JobTrail modal task');

/// Opens one task on the app navigator. Change steps inside [builder] to keep
/// the same scrim and draft. When guarded, backdrop taps are inert.
Future<T?> showAppTask<T>(
  BuildContext context, {
  required AppTaskBuilder<T> builder,
  AppTaskPlacement placement = AppTaskPlacement.adaptive,
  FutureOr<bool> Function()? canDismiss,
  bool blurBackdrop = false,
  FocusNode? returnFocus,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_activeTask[navigator] != null) return null;

  final width = MediaQuery.sizeOf(navigator.context).width;
  final narrow = width < AppLayout.tablet;
  final sheet = placement != AppTaskPlacement.confirmation && narrow;
  final route = _AppTaskRoute<T>(
    builder: builder,
    placement: placement,
    initialSheet: sheet,
    canDismiss: canDismiss,
    reducedMotion: AppMotion.reduce(context),
    label: 'Tutup',
    filter: blurBackdrop && !narrow
        ? ImageFilter.blur(
            sigmaX: AppOverlay.blurSigma,
            sigmaY: AppOverlay.blurSigma,
          )
        : null,
  );
  _activeTask[navigator] = route;
  try {
    final result = await navigator.push(route);
    await route.completed;
    if (navigator.mounted && returnFocus?.context?.mounted == true) {
      returnFocus!.requestFocus();
    }
    return result;
  } finally {
    _activeTask[navigator] = null;
  }
}

class _AppTaskRoute<T> extends PopupRoute<T> {
  _AppTaskRoute({
    required this.builder,
    required this.placement,
    required this.initialSheet,
    required this.canDismiss,
    required this.reducedMotion,
    required this.label,
    super.filter,
  }) : super(
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         directionalTraversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
       );

  final AppTaskBuilder<T> builder;
  final AppTaskPlacement placement;
  final bool initialSheet;
  final FutureOr<bool> Function()? canDismiss;
  final bool reducedMotion;
  final String label;
  bool _checkingDismissal = false;

  bool get _critical => placement == AppTaskPlacement.confirmation;

  @override
  bool get barrierDismissible => canDismiss == null && !_critical;

  @override
  String get barrierLabel => label;

  @override
  Color get barrierColor =>
      _critical ? AppOverlay.criticalScrim : AppOverlay.taskScrim;

  @override
  Duration get transitionDuration => reducedMotion
      ? Duration.zero
      : initialSheet
      ? AppMotion.sheetIn
      : AppMotion.dialogIn;

  @override
  Duration get reverseTransitionDuration => reducedMotion
      ? Duration.zero
      : initialSheet
      ? AppMotion.sheetOut
      : AppMotion.dialogOut;

  void _complete([T? result]) {
    if (isCurrent) navigator!.pop(result);
  }

  Future<void> _dismiss() async {
    if (!isCurrent || _checkingDismissal) return;
    _checkingDismissal = true;
    try {
      if (await (canDismiss?.call() ?? true)) _complete();
    } finally {
      _checkingDismissal = false;
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final sheet = !_critical && width < AppLayout.tablet;
    final panel = placement == AppTaskPlacement.sidePanel && !sheet;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final gutter = sheet ? 0.0 : AppLayout.gutter(width);
    final radius = Radius.circular(AppRadius.card);
    return PopScope<T>(
      canPop: canDismiss == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_dismiss());
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              unawaited(_dismiss()),
        },
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SafeArea(
            bottom: !sheet,
            child: Padding(
              padding: sheet
                  ? const EdgeInsets.only(top: AppSpacing.xl)
                  : EdgeInsets.all(gutter),
              child: Align(
                alignment: sheet
                    ? Alignment.bottomCenter
                    : panel
                    ? AlignmentDirectional.centerEnd
                    : Alignment.center,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: _critical
                        ? AppLayout.confirmationWidth
                        : panel
                        ? AppLayout.panelWidth
                        : AppLayout.modalWidth,
                  ),
                  child: _TaskTransition(
                    animation: animation,
                    sheet: sheet,
                    reducedMotion: AppMotion.reduce(context),
                    child: Material(
                      color: AppColors.white,
                      elevation: sheet ? 0 : AppOverlay.elevation,
                      borderRadius: sheet
                          ? BorderRadius.vertical(top: radius)
                          : BorderRadius.all(radius),
                      clipBehavior: Clip.antiAlias,
                      child: MediaQuery.removeViewInsets(
                        context: context,
                        removeBottom: true,
                        child: SafeArea(
                          top: false,
                          bottom: sheet,
                          child: builder(
                            context,
                            AppTaskActions._(_dismiss, _complete),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

class _TaskTransition extends StatefulWidget {
  const _TaskTransition({
    required this.animation,
    required this.sheet,
    required this.reducedMotion,
    required this.child,
  });

  final Animation<double> animation;
  final bool sheet;
  final bool reducedMotion;
  final Widget child;

  @override
  State<_TaskTransition> createState() => _TaskTransitionState();
}

class _TaskTransitionState extends State<_TaskTransition> {
  late final _curved = CurvedAnimation(
    parent: widget.animation,
    curve: AppMotion.enter,
    reverseCurve: AppMotion.exit.flipped,
  );

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reducedMotion) return widget.child;
    if (!widget.sheet) {
      return FadeTransition(opacity: _curved, child: widget.child);
    }
    return SlideTransition(
      position: _curved.drive(
        Tween(begin: const Offset(0, 1), end: Offset.zero),
      ),
      child: widget.child,
    );
  }
}

/// A scrollable body between a stable title and safe-area action footer.
class AppTaskLayout extends StatefulWidget {
  const AppTaskLayout({
    super.key,
    required this.title,
    required this.onDismiss,
    required this.body,
    this.footer,
    this.dragHandle = false,
  });

  final String title;
  final VoidCallback onDismiss;
  final Widget body;
  final Widget? footer;
  final bool dragHandle;

  @override
  State<AppTaskLayout> createState() => _AppTaskLayoutState();
}

class _AppTaskLayoutState extends State<AppTaskLayout> {
  double _dragDistance = 0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.dragHandle)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (_) => _dragDistance = 0,
            onVerticalDragUpdate: (details) =>
                _dragDistance += details.delta.dy,
            onVerticalDragEnd: (_) {
              if (_dragDistance >= AppControl.target.height) widget.onDismiss();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Center(
                child: Container(
                  width: AppSpacing.xl,
                  height: AppRadius.line,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppRadius.line),
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(widget.title, style: AppTypography.section),
                ),
              ),
              AppIconButton(
                label: 'Tutup',
                icon: Icons.close,
                autofocus: true,
                onPressed: widget.onDismiss,
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: widget.body,
          ),
        ),
        if (widget.footer case final footer?)
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: footer,
            ),
          ),
      ],
    ),
  );
}

class AppContextMenu<T> extends StatelessWidget {
  const AppContextMenu({
    super.key,
    required this.label,
    required this.entries,
    required this.onSelected,
  });

  final String label;
  final List<PopupMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: label,
    icon: const Icon(Icons.more_horiz),
    constraints: const BoxConstraints(minWidth: 168, maxWidth: 280),
    position: PopupMenuPosition.under,
    requestFocus: true,
    color: AppColors.white,
    elevation: AppOverlay.elevation,
    popUpAnimationStyle: AppMotion.reduce(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: AppMotion.popoverIn,
            reverseDuration: AppMotion.popoverOut,
            curve: AppMotion.enter,
            reverseCurve: AppMotion.exit,
          ),
    itemBuilder: (_) => entries,
    onSelected: onSelected,
  );
}
