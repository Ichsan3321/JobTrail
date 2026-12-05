import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_motion.dart';

enum AppButtonKind { primary, secondary, destructive }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.loadingLabel,
    this.icon,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final String? loadingLabel;
  final IconData? icon;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final loading = loadingLabel != null;
    final primary = kind == AppButtonKind.primary;
    final ink = kind == AppButtonKind.destructive
        ? AppColors.error
        : AppColors.primaryDark;
    return FilledButton(
      focusNode: focusNode,
      autofocus: autofocus,
      onPressed: loading ? null : onPressed,
      style: ButtonStyle(
        animationDuration: AppMotion.duration(context, AppMotion.press),
        minimumSize: const WidgetStatePropertyAll(AppControl.target),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
        ),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (loading || primary && !states.contains(WidgetState.disabled)) {
            return primary ? AppColors.white : ink;
          }
          return states.contains(WidgetState.disabled) ? AppColors.gray : ink;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (loading) return primary ? AppColors.primaryDark : AppColors.white;
          if (states.contains(WidgetState.disabled)) {
            return AppColors.background;
          }
          if (!primary) return AppColors.white;
          return states.contains(WidgetState.pressed)
              ? AppColors.navy
              : AppColors.primaryDark;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return primary ? Colors.transparent : ink.withValues(alpha: .12);
          }
          if (states.contains(WidgetState.hovered)) {
            return primary
                ? AppColors.white.withValues(alpha: .09)
                : AppColors.primaryLight;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(
              color: primary ? AppColors.white : AppColors.primaryDark,
              width: AppControl.focusWidth,
              strokeAlign: primary
                  ? BorderSide.strokeAlignInside
                  : BorderSide.strokeAlignCenter,
            );
          }
          return primary && !states.contains(WidgetState.disabled)
              ? BorderSide.none
              : BorderSide(
                  color:
                      kind == AppButtonKind.destructive &&
                          !states.contains(WidgetState.disabled)
                      ? AppColors.error
                      : AppColors.border,
                );
        }),
      ),
      child: loading
          ? Semantics(liveRegion: true, child: Text(loadingLabel!))
          : icon == null
          ? Text(label)
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: AppSpacing.xs),
                Flexible(child: Text(label)),
              ],
            ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.focusNode,
    this.content,
    this.autofocus = false,
    this.minimumSize = AppControl.target,
  });

  final Widget? content;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final Size minimumSize;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    icon: content ?? Icon(icon),
    onPressed: onPressed,
    focusNode: focusNode,
    autofocus: autofocus,
    style: ButtonStyle(
      minimumSize: WidgetStatePropertyAll(minimumSize),
      animationDuration: AppMotion.duration(context, AppMotion.hover),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(
                color: AppColors.primaryDark,
                width: AppControl.focusWidth,
              )
            : BorderSide.none,
      ),
    ),
  );
}
