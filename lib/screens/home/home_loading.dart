import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_skeleton.dart';

class HomeLoading extends StatelessWidget {
  const HomeLoading({super.key, required this.visible});
  final bool visible;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: AppPalette.of(context).primaryDark,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppSkeleton(
            visible: visible,
            label: 'Memuat target mingguan',
            tone: AppSkeletonTone.indigo,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeletonShape(width: 128, height: 16),
                SizedBox(height: AppSpacing.md),
                AppSkeletonShape(width: 184, height: 36),
                SizedBox(height: AppSpacing.sm),
                _PlaceholderSlots(count: 8, height: 26),
                SizedBox(height: AppSpacing.xs),
                _PlaceholderSlots(count: 7, height: 28),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      AppSkeleton(
        label: 'Memuat ringkasan dan aktivitas',
        visible: visible,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PlaceholderSlots(count: 3, height: 36),
            SizedBox(height: AppSpacing.lg),
            AppSkeletonShape(width: 144, height: 18),
            SizedBox(height: AppSpacing.sm),
            _RecordPlaceholder(date: true),
            SizedBox(height: AppSpacing.xs),
            _RecordPlaceholder(date: true),
            SizedBox(height: AppSpacing.lg),
            AppSkeletonShape(width: 168, height: 18),
            SizedBox(height: AppSpacing.sm),
            _RecordPlaceholder(),
            SizedBox(height: AppSpacing.xs),
            _RecordPlaceholder(),
          ],
        ),
      ),
    ],
  );
}

class _PlaceholderSlots extends StatelessWidget {
  const _PlaceholderSlots({required this.count, required this.height});
  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) const SizedBox(width: 4),
        Expanded(child: AppSkeletonShape(height: height)),
      ],
    ],
  );
}

class _RecordPlaceholder extends StatelessWidget {
  const _RecordPlaceholder({this.date = false});
  final bool date;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          if (date) ...[
            const AppSkeletonShape(width: 64, height: 42),
            const SizedBox(width: AppSpacing.sm),
          ],
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: .67,
                  child: AppSkeletonShape(height: 14),
                ),
                SizedBox(height: AppSpacing.xs),
                FractionallySizedBox(
                  widthFactor: .84,
                  child: AppSkeletonShape(height: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
