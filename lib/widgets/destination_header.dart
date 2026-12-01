import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';

class DestinationHeader extends StatelessWidget {
  const DestinationHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.titleKey,
    this.leading,
    this.action,
  });

  final String title;
  final String subtitle;
  final Key? titleKey;
  final Widget? leading;
  final Widget? action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          constraints.maxWidth <= 320 ||
          (constraints.maxWidth < 380 &&
              MediaQuery.textScalerOf(context).scale(24) > 40);
      return Row(
        children: [
          SizedBox.square(
            dimension: 48,
            child: leading ?? const Center(child: _JobTrailMark()),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: titleKey,
                  style: compact
                      ? AppTypography.heading.copyWith(
                          fontFamily: AppTypography.bodyFamily,
                          fontSize: 20,
                        )
                      : AppTypography.heading,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.label.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: AppSpacing.sm),
            action!,
          ],
        ],
      );
    },
  );
}

class _JobTrailMark extends StatelessWidget {
  const _JobTrailMark();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'JobTrail',
    image: true,
    child: SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/home/logo-background.png'),
          ),
          Positioned(
            left: 22.3,
            top: 9.1,
            width: 7,
            height: 7,
            child: Image.asset('assets/home/logo-dot.png'),
          ),
          Positioned(
            left: 14.3,
            top: 17.6,
            width: 13.2,
            height: 18.7,
            child: Image.asset('assets/home/logo-letter.png'),
          ),
        ],
      ),
    ),
  );
}
