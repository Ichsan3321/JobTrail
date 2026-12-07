import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';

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
    final palette = AppPalette.of(context);
    final loading = loadingLabel != null;
    final primary = kind == AppButtonKind.primary;
    final ink = kind == AppButtonKind.destructive
        ? palette.error
        : palette.primary;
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
        textStyle: WidgetStatePropertyAll(palette.typography.button),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (loading || primary && !states.contains(WidgetState.disabled)) {
            return primary ? palette.onPrimary : ink;
          }
          return states.contains(WidgetState.disabled)
              ? palette.disabledText
              : ink;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (loading) return primary ? palette.primary : palette.surface;
          if (states.contains(WidgetState.disabled)) {
            return palette.disabledSurface;
          }
          if (!primary) return palette.surface;
          return states.contains(WidgetState.pressed)
              ? palette.primaryPressed
              : palette.primary;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return primary ? Colors.transparent : ink.withValues(alpha: .12);
          }
          if (states.contains(WidgetState.hovered)) {
            return primary
                ? palette.onPrimary.withValues(alpha: .09)
                : palette.primaryContainer;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(
              color: primary ? palette.onPrimary : palette.focus,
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
                      ? palette.error
                      : palette.outline,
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
    this.outlined = false,
  });

  final Widget? content;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final Size minimumSize;
  final bool outlined;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    icon: content ?? Icon(icon),
    onPressed: onPressed,
    focusNode: focusNode,
    autofocus: autofocus,
    style: ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        outlined ? const Size.square(48) : minimumSize,
      ),
      shape: outlined
          ? WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
            )
          : null,
      animationDuration: AppMotion.duration(context, AppMotion.hover),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(
                color: AppPalette.of(context).focus,
                width: AppControl.focusWidth,
              )
            : outlined
            ? BorderSide(color: AppPalette.of(context).outlineVariant)
            : BorderSide.none,
      ),
    ),
  );
}
