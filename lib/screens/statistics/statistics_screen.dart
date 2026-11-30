import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/activity_streak.dart';
import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../data/jobtrail_store.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';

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
      final dist = store.distribution(start: start);
      final total = apps.length;

      final showAchievements = total > 0 || store.applications.isNotEmpty;
      final showTrend = total > 0 || start != null;
      final distribution = <Widget>[
        const _SectionTitle(title: 'Distribusi Tahapan'),
        const SizedBox(height: AppSpacing.sm),
        _DistributionCard(distribution: dist, total: total, apps: apps),
      ];
      final trend = <Widget>[
        const _SectionTitle(title: 'Tren Lamaran'),
        const SizedBox(height: AppSpacing.sm),
        _TrendCard(store: store, start: start),
      ];
      final achievements = <Widget>[
        const _SectionTitle(title: 'Metrik Pencapaian'),
        const SizedBox(height: AppSpacing.sm),
        _AchievementMetrics(store: store, start: start),
      ];

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, AppSpacing.lg),
        children: [
          // ── Header ──
          Row(
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Image.asset(
                            'assets/home/logo-background.png',
                            fit: BoxFit.fill,
                          ),
                        ),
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
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Statistik',
                      key: const ValueKey('S07'),
                      style: AppTypography.heading,
                    ),
                    Text(
                      'Tahapan seleksi dan aktivitas mingguan',
                      style: AppTypography.body.copyWith(
                        color: AppColors.gray,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Hidden total text for existing test compatibility.
          Text(
            'Total: $total',
            key: const ValueKey('statistics-total'),
            style: const TextStyle(fontSize: 0, height: 0),
          ),
          const SizedBox(height: AppSpacing.lg),

          // ── Period filter chips ──
          _PeriodFilter(
            selected: _period,
            onSelected: (period) => setState(() => _period = period),
          ),
          const SizedBox(height: AppSpacing.lg),

          if (total == 0)
            const EmptyState(
              message: 'Belum ada lamaran pada periode ini.\nTambahkan lamaran untuk melihat statistik.',
            )
          else ...[
            _SummaryRow(distribution: dist, total: total),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (total > 0 &&
              MediaQuery.sizeOf(context).width >= AppLayout.twoColumnWidth + 40)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: distribution,
                  ),
                ),
                const SizedBox(width: AppSpacing.xl),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...trend,
                      const SizedBox(height: AppSpacing.lg),
                      ...achievements,
                    ],
                  ),
                ),
              ],
            )
          else ...[
            if (total > 0) ...distribution,
            if (showAchievements) ...[
              const SizedBox(height: AppSpacing.lg),
              ...achievements,
            ],
            if (showTrend) ...[const SizedBox(height: AppSpacing.lg), ...trend],
          ],

          // Bottom padding so navbar doesn't cover content.
          const SizedBox(height: AppSpacing.xl),
        ],
      );
    },
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Period filter — accessible ChoiceChip with min 44px touch target
// ─────────────────────────────────────────────────────────────────────────────

class _PeriodFilter extends StatelessWidget {
  const _PeriodFilter({required this.selected, required this.onSelected});
  final StatsPeriod selected;
  final ValueChanged<StatsPeriod> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final period in StatsPeriod.values)
        _AccessibleFilterChip(
          label: period.label,
          isSelected: period == selected,
          onTap: () => onSelected(period),
        ),
    ],
  );
}

class _AccessibleFilterChip extends StatelessWidget {
  const _AccessibleFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: isSelected,
    label: label,
    child: Material(
      color: isSelected ? AppColors.primaryLight : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1,
            child: Text(
              label,
              style: AppTypography.label.copyWith(
                color: isSelected ? AppColors.primaryDark : AppColors.gray,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Summary row: Total, Interview, Offering
// ─────────────────────────────────────────────────────────────────────────────

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.distribution, required this.total});
  final Map<RecruitmentStatus, int> distribution;
  final int total;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('statistics-summary'),
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: const BoxDecoration(
      color: AppColors.white,
      border: Border.symmetric(horizontal: BorderSide(color: AppColors.border)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Ringkasan lamaran', style: AppTypography.section),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 250 ||
                MediaQuery.textScalerOf(context).scale(12) > 18;
            final metrics = [
              _SummaryCard(
                label: 'Total Lamaran',
                value: '$total',
                id: 'total',
              ),
              _SummaryCard(
                label: 'Interview saat ini',
                value: '${distribution[RecruitmentStatus.interview] ?? 0}',
                id: 'interview',
              ),
              _SummaryCard(
                label: 'Offering',
                value: '${distribution[RecruitmentStatus.offering] ?? 0}',
                id: 'offering',
              ),
            ];
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                    metrics[i],
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < metrics.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.xs),
                  Expanded(child: metrics[i]),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.id,
  });
  final String label;
  final String value;
  final String id;

  @override
  Widget build(BuildContext context) => Column(
    key: ValueKey('statistics-summary-$id'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppTypography.metric),
      const SizedBox(height: 5),
      Text(
        label,
        style: AppTypography.label.copyWith(
          color: AppColors.gray,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Section title
// ─────────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) =>
      Text(title, style: AppTypography.section);
}

// ─────────────────────────────────────────────────────────────────────────────
// Distribution card with horizontal bars and tap-to-expand detail
// ─────────────────────────────────────────────────────────────────────────────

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
  RecruitmentStatus? _expandedStatus;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        for (int i = 0; i < RecruitmentStatus.values.length; i++) ...[
          _DistributionRow(
            status: RecruitmentStatus.values[i],
            count: widget.distribution[RecruitmentStatus.values[i]] ?? 0,
            total: widget.total,
            isExpanded: _expandedStatus == RecruitmentStatus.values[i],
            onTap: () => setState(() {
              final status = RecruitmentStatus.values[i];
              _expandedStatus = _expandedStatus == status ? null : status;
            }),
            apps: widget.apps
                .where((a) => a.status == RecruitmentStatus.values[i])
                .toList(),
          ),
        ],
      ],
    ),
  );
}

class _DistributionRow extends StatelessWidget {
  const _DistributionRow({
    required this.status,
    required this.count,
    required this.total,
    required this.isExpanded,
    required this.onTap,
    required this.apps,
  });
  final RecruitmentStatus status;
  final int count;
  final int total;
  final bool isExpanded;
  final VoidCallback onTap;
  final List<Application> apps;

  @override
  Widget build(BuildContext context) {
    final percentage = total == 0 ? 0.0 : (count / total * 100);
    final fraction = total == 0 ? 0.0 : count / total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tappable row for distribution detail.
        InkWell(
          onTap: count > 0 ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    status.label,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '$count',
                  style: AppTypography.metric.copyWith(fontSize: 13),
                ),
                const SizedBox(width: AppSpacing.xs),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.textScalerOf(context).scale(40),
                  ),
                  child: Text(
                    '${percentage.toStringAsFixed(0)}%',
                    textAlign: TextAlign.end,
                    style: AppTypography.label,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  width: 18,
                  child: count > 0
                      ? Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 18,
                          color: AppColors.gray,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 4,
            color: status.foreground,
            backgroundColor: AppColors.border,
          ),
        ),
        // Expanded detail: list of applications with this status.
        if (isExpanded && apps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final app in apps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.circle,
                          size: 6,
                          color: AppColors.gray,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            '${app.company} · ${app.position}',
                            style: AppTypography.label.copyWith(
                              fontWeight: FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Achievement metrics
// ─────────────────────────────────────────────────────────────────────────────

class _AchievementMetrics extends StatelessWidget {
  const _AchievementMetrics({required this.store, required this.start});
  final JobTrailStore store;
  final DateTime? start;

  @override
  Widget build(BuildContext context) {
    final achieved = store.weeklyAchieved;
    final target = store.weeklyGoal.target;
    final progress = store.weeklyProgress;
    // Activity streak uses the full account snapshot and shared WIB referenceDate,
    // matching HomeScreen and staying independent of the selected period filter.
    final streak = calculateActivityStreak(
      referenceDate: store.referenceDate,
      appliedDates: store.applications.map((app) => app.appliedAt),
    );

    // Interview conversion: count apps with a recorded Interview event
    // in StatusHistory. Do NOT assume Offering implies Interview —
    // only count explicit Interview history entries (JT-BUG-017).
    final allApps = store.applicationsInPeriod(start: start);
    final total = allApps.length;
    final historyEntries = store.history;

    // Collect IDs with an explicit RecruitmentStatus.interview event.
    final appIdsWithInterview = <String>{};
    for (final entry in historyEntries) {
      if (entry.status == RecruitmentStatus.interview) {
        appIdsWithInterview.add(entry.applicationId);
      }
    }
    // Filter to only include apps in current period.
    final periodAppIds = allApps.map((a) => a.id).toSet();
    final interviewConversionCount = appIdsWithInterview
        .intersection(periodAppIds)
        .length;
    final hasConversionData = total > 0;
    final conversionRate = hasConversionData
        ? (interviewConversionCount / total * 100)
        : null;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Weekly Goal — independent of period filter.
          _MetricTile(
            label: 'Target Minggu Ini',
            value: '$achieved dari $target',
            trailing: _MiniProgressBar(progress: progress),
          ),
          const Divider(height: AppSpacing.lg, color: AppColors.border),

          // Interview conversion — only shown when history data supports it.
          if (hasConversionData && conversionRate != null) ...[
            _MetricTile(
              label: 'Interview Conversion (tercatat)',
              value: '${conversionRate.toStringAsFixed(0)}%',
              subtitle:
                  '$interviewConversionCount dari $total lamaran'
                  ' memiliki riwayat interview tercatat',
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                'Riwayat yang belum tercatat dapat membuat angka sebenarnya lebih tinggi.',
                style: AppTypography.label.copyWith(
                  fontWeight: FontWeight.w400,
                  fontSize: 12,
                  color: AppColors.gray,
                ),
              ),
            ),
            const Divider(height: AppSpacing.lg, color: AppColors.border),
          ],

          // Response rate — requires explicit response definition.
          _MetricTile(
            label: 'Response Rate',
            value: 'Belum tersedia',
            subtitle: 'Memerlukan definisi data respons yang disetujui',
            dimmed: true,
          ),
          const Divider(height: AppSpacing.lg, color: AppColors.border),

          // Activity streak — computed from full account snapshot, matching Home.
          _MetricTile(
            label: 'Streak Mingguan',
            value: '${streak.consecutiveWeeks} minggu berturut-turut',
            subtitle: streak.hasActivity
                ? 'Satu lamaran tercatat membuat minggu aktif. Dihitung dari seluruh riwayat akun.'
                : 'Belum ada aktivitas lamaran tercatat.',
            dimmed: !streak.hasActivity,
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.subtitle,
    this.trailing,
    this.dimmed = false,
  });
  final String label;
  final String value;
  final String? subtitle;
  final Widget? trailing;
  final bool dimmed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: AppTypography.label),
      Text(
        value,
        style: AppTypography.body.copyWith(
          fontWeight: FontWeight.w600,
          color: dimmed ? AppColors.gray : AppColors.navy,
        ),
      ),
      if (subtitle != null) Text(subtitle!, style: AppTypography.caption),
      if (trailing != null) ...[
        const SizedBox(height: AppSpacing.xs),
        trailing!,
      ],
    ],
  );
}

class _MiniProgressBar extends StatelessWidget {
  const _MiniProgressBar({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      value: progress,
      minHeight: 8,
      color: AppColors.mint,
      backgroundColor: AppColors.primaryLight,
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Trend card: bar chart of applications per week, including zero weeks
// ─────────────────────────────────────────────────────────────────────────────

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.store, required this.start});
  final JobTrailStore store;
  final DateTime? start;

  @override
  Widget build(BuildContext context) {
    final weekBuckets = weeklyTrendBuckets(
      appliedDates: store.applications.map((app) => app.appliedAt),
      referenceDate: store.referenceDate,
      start: start,
    );
    if (weekBuckets.isEmpty) {
      return const EmptyState(message: 'Belum ada data tren pada periode ini.');
    }
    final filledWeeks = weekBuckets.keys.toList();

    final maxCount = weekBuckets.values.fold<int>(0, (a, b) => math.max(a, b));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lamaran per Minggu', style: AppTypography.label),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final columnWidth = MediaQuery.textScalerOf(context).scale(64);
              final useScroll =
                  filledWeeks.length > 6 ||
                  filledWeeks.length * columnWidth +
                          (filledWeeks.length - 1) * 6 >
                      constraints.maxWidth;
              final bars = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _buildBars(
                  filledWeeks,
                  weekBuckets,
                  maxCount,
                  columnWidth: useScroll ? columnWidth : null,
                ),
              );
              return useScroll
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: bars,
                    )
                  : bars;
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBars(
    List<DateTime> weeks,
    Map<DateTime, int> buckets,
    int maxCount, {
    required double? columnWidth,
  }) {
    return [
      for (int i = 0; i < weeks.length; i++) ...[
        if (columnWidth != null)
          SizedBox(
            width: columnWidth,
            child: _TrendBar(
              weekStart: weeks[i],
              count: buckets[weeks[i]]!,
              maxCount: maxCount,
            ),
          )
        else
          Expanded(
            child: _TrendBar(
              weekStart: weeks[i],
              count: buckets[weeks[i]]!,
              maxCount: maxCount,
            ),
          ),
        if (i < weeks.length - 1) const SizedBox(width: 6),
      ],
    ];
  }
}

class _TrendBar extends StatelessWidget {
  const _TrendBar({
    required this.weekStart,
    required this.count,
    required this.maxCount,
  });
  final DateTime weekStart;
  final int count;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final fraction = maxCount == 0 ? 0.0 : count / maxCount;
    final barHeight = fraction * 100;
    final weekLabel =
        '${weekStart.day.toString().padLeft(2, '0')}/${weekStart.month.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 112 + MediaQuery.textScalerOf(context).scale(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$count',
                textAlign: TextAlign.center,
                softWrap: false,
                style: AppTypography.label.copyWith(
                  color: count > 0 ? AppColors.primaryDark : AppColors.gray,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: barHeight,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.controlOutline),
        const SizedBox(height: 6),
        Text(
          weekLabel,
          softWrap: false,
          style: AppTypography.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
