import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_motion.dart';
import 'app_skeleton.dart';

enum AppFeedbackKind {
  info,
  success,
  error,
  conflict,
  uncertainWrite,
  confirmedReceipt,
  empty,
}

/// Caller selects the presentation after applying the actual operation contract.
/// This widget never retries, reconciles or marks an operation complete.
class AppFeedback extends StatelessWidget {
  const AppFeedback({
    super.key,
    required this.kind,
    required this.title,
    this.detail,
    this.action,
  });

  final AppFeedbackKind kind;
  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (surface, ink, icon) = switch (kind) {
      AppFeedbackKind.success => (
        AppPalette.of(context).successContainer,
        AppPalette.of(context).success,
        Icons.check_circle_outline,
      ),
      AppFeedbackKind.error => (
        AppPalette.of(context).errorTint,
        AppPalette.of(context).onErrorContainer,
        Icons.error_outline,
      ),
      AppFeedbackKind.conflict || AppFeedbackKind.uncertainWrite => (
        AppPalette.of(context).peachTint,
        AppPalette.of(context).warning,
        Icons.info_outline,
      ),
      AppFeedbackKind.info || AppFeedbackKind.confirmedReceipt => (
        AppPalette.of(context).informationContainer,
        AppPalette.of(context).information,
        Icons.info_outline,
      ),
      AppFeedbackKind.empty => (
        AppPalette.of(context).surfaceLow,
        AppPalette.of(context).navy,
        Icons.inbox_outlined,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(icon, size: 20, color: ink)),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: kind != AppFeedbackKind.empty,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppPalette.of(context).typography.strong
                              .copyWith(color: ink),
                        ),
                        if (detail case final message?)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Text(
                              message,
                              style: AppPalette.of(context).typography.body,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (action case final control?)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: control,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Use only after a confirmed result. For a message inside an active task
/// prefer inline AppFeedback so the task and its context remain visible.
void showAppFeedback(BuildContext context, String message) {
  final animation = AppMotion.duration(context, AppMotion.feedback);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message)),
      snackBarAnimationStyle: AnimationStyle(
        duration: animation,
        reverseDuration: animation,
      ),
    );
}

/// Resolve errors/empty/missing content at the call site. [initialLoading]
/// means a first read is pending. [hasSnapshot] means an authorized, safe
/// snapshot exists for the current owner, even during a refresh or its failure.
class AppSnapshotRegion extends StatelessWidget {
  const AppSnapshotRegion({
    super.key,
    required this.initialLoading,
    required this.hasSnapshot,
    required this.refreshing,
    required this.loadingLabel,
    required this.placeholder,
    required this.content,
    this.visible = true,
  });

  final bool initialLoading;
  final bool hasSnapshot;
  final bool refreshing;
  final bool visible;
  final String loadingLabel;
  final Widget placeholder;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    if (initialLoading && !hasSnapshot) {
      return AppSkeleton(
        label: loadingLabel,
        visible: visible,
        child: placeholder,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (refreshing && hasSnapshot)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Memuat ulang',
                style: AppPalette.of(context).typography.caption,
              ),
            ),
          ),
        content,
      ],
    );
  }
}
