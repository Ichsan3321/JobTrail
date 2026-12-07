import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/activity_streak.dart';
import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_motion.dart';
import '../../data/jobtrail_repository.dart';
import '../../widgets/app_skeleton.dart';
import '../auth/auth_brand.dart';
import '../schedule/schedule_format.dart';
import '../../data/jobtrail_store.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/empty_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Period enum & safe month subtraction
// ─────────────────────────────────────────────────────────────────────────────

/// Filter options for the statistics period.
enum StatsPeriod {
  all('Saat Ini'),
  oneMonth('1 Bulan Terakhir'),
  twoMonths('2 Bulan Terakhir'),
  threeMonths('3 Bulan Terakhir');

  const StatsPeriod(this.label);
  final String label;
}

/// Subtract [months] calendar months from [date] with day-clamping.
/// E.g. 31 Mar − 1 month = 28 Feb (or 29 in leap year).
/// Handles year rollover (Jan − 1 = Dec of previous year).
@visibleForTesting
DateTime subtractMonths(DateTime date, int months) {
  assert(months >= 0);
  if (months == 0) return date;
  var year = date.year;
  var month = date.month - months;
  while (month < 1) {
    month += 12;
    year -= 1;
  }
  // Clamp day to last day of target month.
  final lastDay = DateUtils.getDaysInMonth(year, month);
  final day = date.day > lastDay ? lastDay : date.day;
  return AppDates.date(year, month, day);
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

/// Monday buckets for the inclusive reporting interval. The unbounded period
/// starts with its earliest historical application; without one it has no range.
/// Boundary weeks count only dates inside the interval through referenceDate.
@visibleForTesting
Map<DateTime, int> weeklyTrendBuckets({
  required Iterable<DateTime> appliedDates,
  required DateTime referenceDate,
  DateTime? start,
}) {
  final dates = appliedDates
      .where(
        (date) =>
            !date.isAfter(referenceDate) &&
            (start == null || !date.isBefore(start)),
      )
      .toList();
  if (start != null && start.isAfter(referenceDate)) return {};
  if (start == null && dates.isEmpty) return {};
  DateTime monday(DateTime date) {
    final day = AppDates.date(date.year, date.month, date.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  final firstDate = start ?? dates.reduce((a, b) => a.isBefore(b) ? a : b);
  final lastWeek = monday(referenceDate);
  final buckets = <DateTime, int>{};
  for (
    var week = monday(firstDate);
    !week.isAfter(lastWeek);
    week = week.add(const Duration(days: 7))
  ) {
    buckets[week] = 0;
  }
  for (final date in dates) {
    final week = monday(date);
    buckets[week] = buckets[week]! + 1;
  }
  return buckets;
}

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key, required this.store});
  final JobTrailStore store;

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  StatsPeriod _period = StatsPeriod.all;

  JobTrailStore get store => widget.store;

  /// Compute inclusive start date from the selected period using the store's
  /// fixed reference date so results are deterministic and anchor-based.
  DateTime? _periodStart() {
    switch (_period) {
      case StatsPeriod.all:
        return null;
      case StatsPeriod.oneMonth:
        return subtractMonths(store.referenceDate, 1);
      case StatsPeriod.twoMonths:
        return subtractMonths(store.referenceDate, 2);
      case StatsPeriod.threeMonths:
        return subtractMonths(store.referenceDate, 3);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final start = _periodStart();
      final apps = store.applicationsInPeriod(start: start);
      final distribution = store.distribution(start: start);
      final total = apps.length;
      final pending = !store.hasSnapshot && store.phase == StorePhase.loading;
      final failed = !store.hasSnapshot && store.phase == StorePhase.error;
      final trend = _WeeklyChart(
        buckets: pending || failed
            ? const {}
            : weeklyTrendBuckets(
                appliedDates: store.applications.map((app) => app.appliedAt),
                referenceDate: store.referenceDate,
                start: start,
              ),
      );
      final summary = _StatisticsPanel(
        child: _SummaryRow(
          distribution: distribution,
          total: total,
          trend: trend,
        ),
      );
      final achievement = _AchievementMetrics(store: store, start: start);
      final overview = _DistributionCard(
        distribution: distribution,
        total: total,
        apps: apps,
      );

      return AppContentWidth(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 860;
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              children: [
                const AuthBrand(size: 32, tagline: false),
                const SizedBox(height: 4),
                Semantics(
                  header: true,
                  child: Text(
                    'Statistik',
                    key: ValueKey('S07'),
                    style: AppPalette.of(context).typography.heading,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _PeriodFilter(
                  selected: _period,
                  onSelected: (period) => setState(() => _period = period),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (pending)
                  const _StatisticsLoading()
                else if (failed)
                  ListTile(
                    title: Text(
                      store.failure?.issue.message ??
                          'Statistik belum dapat dimuat.',
                    ),
                    trailing: TextButton(
                      onPressed: store.refresh,
                      child: const Text('Muat ulang'),
                    ),
                  )
                else ...[
                  ExcludeSemantics(
                    child: Text(
                      'Total: $total',
                      key: const ValueKey('statistics-total'),
                      style: const TextStyle(fontSize: 0, height: 0),
                    ),
                  ),
                  if (total == 0) ...[
                    const EmptyState(
                      message: 'Belum ada lamaran pada periode ini.\nTambahkan lamaran untuk melihat statistik.',
                    ),
                    if (start != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _StatisticsPanel(child: trend),
                    ],
                    if (store.applications.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      achievement,
                    ],
                  ] else if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              summary,
                              const SizedBox(height: AppSpacing.sm),
                              achievement,
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 7, child: overview),
                      ],
                    )
                  else ...[
                    summary,
                    const SizedBox(height: AppSpacing.sm),
                    overview,
                    const SizedBox(height: AppSpacing.sm),
                    achievement,
                  ],
                ],
                const SizedBox(height: AppSpacing.lg),
              ],
            );
          },
        ),
      );
    },
  );
}

class _PeriodFilter extends StatelessWidget {
  const _PeriodFilter({required this.selected, required this.onSelected});
  final StatsPeriod selected;
  final ValueChanged<StatsPeriod> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide =
          constraints.maxWidth >= 560 &&
          MediaQuery.textScalerOf(context).scale(12) < 18;
      final width = wide
          ? math.min(152.0, (constraints.maxWidth - 24) / 4)
          : (constraints.maxWidth - AppSpacing.xs) / 2;
      return Wrap(
        spacing: AppSpacing.xs,
        runSpacing: 4,
        children: [
          for (final period in StatsPeriod.values)
            SizedBox(
              width: width,
              child: Semantics(
                button: true,
                selected: period == selected,
                label: period.label,
                child: Material(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  color: period == selected
                      ? AppPalette.of(context).primary
                      : AppPalette.of(context).surface,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    onTap: () => onSelected(period),
                    focusColor: AppPalette.of(context).navy
                        .withValues(alpha: .22),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        border: Border.all(
                          color: period == selected
                              ? AppPalette.of(context).primaryDark
                              : AppPalette.of(context).border,
                        ),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            child: Text(
                              period.label,
                              textAlign: TextAlign.center,
                              style: AppPalette.of(context).typography.label.copyWith(
                                color: period == selected
                                    ? AppPalette.of(context).onPrimary
                                    : AppPalette.of(context).textPrimary,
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
        ],
      );
    },
  );
}

class _StatisticsPanel extends StatelessWidget {
  const _StatisticsPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('statistics-summary'),
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: AppPalette.of(context).surface,
      border: Border.all(color: AppPalette.of(context).outlineVariant),
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: child,
  );
}

TextStyle _panelLabel(BuildContext context) =>
    AppPalette.of(context).typography.caption;

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.distribution,
    required this.total,
    required this.trend,
  });
  final Map<RecruitmentStatus, int> distribution;
  final int total;
  final Widget trend;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(12);
          final metrics = [
            _SummaryMetric(label: 'Total Lamaran', value: total, id: 'total'),
            _SummaryMetric(
              label: 'Interview saat ini',
              value: distribution[RecruitmentStatus.interview] ?? 0,
              id: 'interview',
            ),
            _SummaryMetric(
              label: 'Offering',
              value: distribution[RecruitmentStatus.offering] ?? 0,
              id: 'offering',
            ),
          ];
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final metric in metrics)
                SizedBox(
                  width: scale > 16 && constraints.maxWidth < 350
                      ? constraints.maxWidth
                      : constraints.maxWidth / 3,
                  child: metric,
                ),
            ],
          );
        },
      ),
      Divider(
        height: AppSpacing.lg,
        color: AppPalette.of(context).outlineVariant,
      ),
      trend,
    ],
  );
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.id,
  });

  final String label;
  final int value;
  final String id;

  @override
  Widget build(BuildContext context) {
    final number = Text(
      '$value',
      key: ValueKey('statistics-value-$id'),
      style: AppPalette.of(context).typography.metric
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    return Padding(
      key: ValueKey('statistics-summary-$id'),
      padding: const EdgeInsets.only(right: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          number,
          Text(label, style: _panelLabel(context), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _DataCard extends StatelessWidget {
  const _DataCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: AppPalette.of(context).white,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppPalette.of(context).border),
    ),
    child: child,
  );
}

class _DistributionCard extends StatefulWidget {
  const _DistributionCard({
    required this.distribution,
    required this.total,
    required this.apps,
  });
  final Map<RecruitmentStatus, int> distribution;
  final int total;
  final List<Application> apps;

  @override
  State<_DistributionCard> createState() => _DistributionCardState();
}

class _DistributionCardState extends State<_DistributionCard> {
  RecruitmentStatus? _expanded;

  @override
  Widget build(BuildContext context) => _DataCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Distribusi tahapan', style: AppPalette.of(context).typography.section),
        const SizedBox(height: 4),
        Text(
          'Status saat ini · ${widget.total} lamaran',
          style: AppPalette.of(context).typography.caption,
        ),
        for (final status in RecruitmentStatus.values) ...[
          _DistributionRow(
            status: status,
            count: widget.distribution[status] ?? 0,
            total: widget.total,
            expanded: _expanded == status,
            onTap: () =>
                setState(() => _expanded = _expanded == status ? null : status),
            records: widget.apps.where((app) => app.status == status).toList(),
          ),
          if (status != RecruitmentStatus.rejected)
            Divider(height: 1, color: AppPalette.of(context).border),
        ],
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Persentase dibulatkan per status.',
          style: AppPalette.of(context).typography.caption,
        ),
      ],
    ),
  );
}

class _DistributionRow extends StatelessWidget {
  const _DistributionRow({
    required this.status,
    required this.count,
    required this.total,
    required this.expanded,
    required this.onTap,
    required this.records,
  });
  final RecruitmentStatus status;
  final int count;
  final int total;
  final bool expanded;
  final VoidCallback onTap;
  final List<Application> records;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : count / total;
    final percent = '${(fraction * 100).toStringAsFixed(0)}%';
    final active = expanded && records.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: count > 0,
          expanded: count > 0 ? active : null,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey('statistics-status-${status.name}'),
              onTap: count > 0 ? onTap : null,
              borderRadius: BorderRadius.circular(AppRadius.button),
              focusColor: AppPalette.of(context).primaryLight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final showBar =
                        constraints.maxWidth >= 320 &&
                        MediaQuery.textScalerOf(context).scale(12) <= 16;
                    return Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: AppPalette.of(context).statusInk(status),
                            shape: status == RecruitmentStatus.test
                                ? BoxShape.rectangle
                                : BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            status.label,
                            style: AppPalette.of(context).typography.label
                                .copyWith(color: AppPalette.of(context).navy),
                          ),
                        ),
                        if (showBar) ...[
                          SizedBox(
                            width: (constraints.maxWidth * .23).clamp(
                              64.0,
                              220.0,
                            ),
                            child: ExcludeSemantics(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.line,
                                ),
                                child: LinearProgressIndicator(
                                  key: ValueKey(
                                    'statistics-bar-${status.name}',
                                  ),
                                  value: fraction,
                                  minHeight: 6,
                                  color: AppPalette.of(context)
                                      .statusInk(status),
                                  backgroundColor: AppPalette.of(context)
                                      .statusContainer(status),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(
                          '$count',
                          style: AppPalette.of(context).typography.strong,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          percent,
                          style: AppPalette.of(context).typography.caption,
                        ),
                        const SizedBox(width: 4),
                        if (count > 0)
                          Icon(
                            active
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 16,
                            color: AppPalette.of(context).primaryDark,
                          )
                        else
                          const SizedBox(width: 16),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: AppMotion.duration(context, AppMotion.expansion),
          curve: AppMotion.standard,
          alignment: Alignment.topCenter,
          child: active
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).statusContainer(status),
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final app in records)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.company,
                                  style: AppPalette.of(context).typography.caption,
                                ),
                                Text(
                                  app.position,
                                  style: AppPalette.of(context).typography.strong,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _AchievementMetrics extends StatelessWidget {
  const _AchievementMetrics({required this.store, required this.start});
  final JobTrailStore store;
  final DateTime? start;

  @override
  Widget build(BuildContext context) {
    final achieved = store.weeklyAchieved;
    final target = store.weeklyGoal.target;
    final progress = store.weeklyProgress;
    final streak = calculateActivityStreak(
      referenceDate: store.referenceDate,
      appliedDates: store.applications.map((app) => app.appliedAt),
    );

    // A recorded Interview event qualifies each application at most once.
    final apps = store.applicationsInPeriod(start: start);
    final periodIds = apps.map((app) => app.id).toSet();
    final interviewed = {
      for (final event in store.history)
        if (event.status == RecruitmentStatus.interview &&
            periodIds.contains(event.applicationId))
          event.applicationId,
    }.length;
    final end = ScheduleFormat.addDays(store.weeklyGoal.weekStart, 6);

    return _DataCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Metrik pencapaian', style: AppPalette.of(context).typography.section),
          const SizedBox(height: AppSpacing.xs),
          if (apps.isNotEmpty) ...[
            Text(
              'Periode terpilih',
              style: AppPalette.of(context).typography.label
                  .copyWith(color: AppPalette.of(context).primaryDark),
            ),
            Text(
              'Interview Conversion (tercatat)',
              style: AppPalette.of(context).typography.strong,
            ),
            Text(
              '${(interviewed / apps.length * 100).toStringAsFixed(0)}%',
              style: AppPalette.of(context).typography.section,
            ),
            Text(
              '$interviewed dari ${apps.length} lamaran memiliki riwayat interview tercatat',
              style: AppPalette.of(context).typography.caption,
            ),
            Text(
              'Riwayat yang belum tercatat dapat membuat angka sebenarnya lebih tinggi.',
              style: AppPalette.of(context).typography.caption,
            ),
            Divider(
              height: AppSpacing.lg,
              color: AppPalette.of(context).border,
            ),
          ],
          Text(
            'Seluruh akun',
            style: AppPalette.of(context).typography.label
                .copyWith(color: AppPalette.of(context).primaryDark),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              Text(
                '$achieved dari $target',
                style: AppPalette.of(context).typography.section,
              ),
              Text(
                '${(progress * 100).toStringAsFixed(0)}%',
                style: AppPalette.of(context).typography.label,
              ),
            ],
          ),
          Text(
            'Target Minggu Ini · ${ScheduleFormat.shortDayMonth(store.weeklyGoal.weekStart)}'
            '–${ScheduleFormat.shortDayMonth(end)}',
            style: AppPalette.of(context).typography.caption,
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.line),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              color: AppPalette.of(context).mint,
              backgroundColor: AppPalette.of(context).primaryLight,
              semanticsLabel: 'Target minggu ini',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Streak Mingguan', style: AppPalette.of(context).typography.label),
          Text(
            '${streak.consecutiveWeeks} minggu berturut-turut',
            style: AppPalette.of(context).typography.strong,
          ),
          Text(
            streak.hasActivity
                ? 'Satu lamaran tercatat membuat minggu aktif. Dihitung dari seluruh riwayat akun.'
                : 'Belum ada aktivitas lamaran tercatat.',
            style: AppPalette.of(context).typography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppPalette.of(context).peachTint,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Response Rate',
                    style: AppPalette.of(context).typography.label,
                  ),
                  Text(
                    'Belum tersedia',
                    style: AppPalette.of(context).typography.strong,
                  ),
                  Text(
                    'JobTrail belum memiliki data untuk menghitung tingkat respons.',
                    style: AppPalette.of(context).typography.caption,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.buckets});
  final Map<DateTime, int> buckets;

  @override
  Widget build(BuildContext context) {
    if (buckets.isEmpty) {
      return Text(
        'Belum ada data tren pada periode ini.',
        style: _panelLabel(context),
      );
    }
    final maxCount = buckets.values.fold<int>(0, math.max);
    final step = math.max(1, (maxCount / 4).ceil());
    final axisMax = math.max(1, (maxCount / step).ceil()) * step;
    final plotHeight = MediaQuery.textScalerOf(context).scale(72);
    final numberHeight = MediaQuery.textScalerOf(context).scale(18);
    final weeks = buckets.entries.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.xs,
          children: [
            Semantics(
              header: true,
              child: Text('Lamaran per Minggu', style: _panelLabel(context)),
            ),
            Text('Mulai Senin', style: _panelLabel(context)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                height: numberHeight + plotHeight,
                width: MediaQuery.textScalerOf(context)
                    .scale(8 * '$axisMax'.length.toDouble()),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var tick = axisMax; tick >= 0; tick -= step)
                      Positioned(
                        top:
                            numberHeight +
                            plotHeight * (1 - tick / axisMax) -
                            MediaQuery.textScalerOf(context).scale(8),
                        left: 0,
                        child: Text(
                          '$tick',
                          style: _panelLabel(context).copyWith(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final minimumSlot = MediaQuery.textScalerOf(context)
                      .scale(52);
                  final slotWidth = math.max(
                    minimumSlot,
                    constraints.maxWidth / weeks.length,
                  );
                  final content = Row(
                    children: [
                      for (final entry in weeks)
                        SizedBox(
                          width: slotWidth,
                          child: _WeekBar(
                            week: entry.key,
                            count: entry.value,
                            axisMax: axisMax,
                            plotHeight: plotHeight,
                            labelHeight: numberHeight,
                          ),
                        ),
                    ],
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: content,
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WeekBar extends StatelessWidget {
  const _WeekBar({
    required this.week,
    required this.count,
    required this.axisMax,
    required this.plotHeight,
    required this.labelHeight,
  });
  final DateTime week;
  final int count;
  final int axisMax;
  final double plotHeight;
  final double labelHeight;

  @override
  Widget build(BuildContext context) {
    final height = plotHeight * count / axisMax;
    final date = ScheduleFormat.dayMonth(week);
    return Semantics(
      label: 'Minggu mulai $date, $count lamaran',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            height: plotHeight + labelHeight,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppPalette.of(context).outlineVariant,
                ),
              ),
            ),
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$count', style: _panelLabel(context)),
                if (count > 0)
                  Container(
                    key: ValueKey('statistics-week-${week.toIso8601String()}'),
                    width: 24,
                    height: height,
                    decoration: BoxDecoration(
                      color: AppPalette.of(context).mint,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadius.line),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              date,
              style: _panelLabel(context),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatisticsLoading extends StatelessWidget {
  const _StatisticsLoading();

  @override
  Widget build(BuildContext context) => const AppSkeleton(
    label: 'Memuat statistik',
    child: Column(
      children: [
        AppSkeletonShape(height: 220, radius: AppRadius.card),
        SizedBox(height: AppSpacing.sm),
        AppSkeletonShape(height: 250, radius: AppRadius.card),
        SizedBox(height: AppSpacing.sm),
        AppSkeletonShape(height: 132, radius: AppRadius.card),
      ],
    ),
  );
}
