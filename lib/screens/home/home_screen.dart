import 'package:flutter/material.dart';

import '../../core/activity_streak.dart';
import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/routes/app_navigation.dart';
import '../../core/theme/app_layout.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/app_interactive_surface.dart';
import '../../widgets/app_task_overlay.dart';
import '../../widgets/account_overlay.dart';
import '../auth/auth_brand.dart';
import 'home_loading.dart';

const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _weekdays = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
TextStyle _text(
  double size, {
  Color color = AppColors.navy,
  bool bold = false,
}) => TextStyle(
  fontFamily: AppTypography.bodyFamily,
  fontSize: size,
  color: color,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
);
Widget _label(
  String value,
  double size, {
  Color color = AppColors.navy,
  bool bold = false,
}) => Text(
  value,
  style: _text(size, color: color, bold: bold),
);

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.store,
    required this.navigation,
    this.displayName,
    this.onAccountPressed,
    this.visible = true,
    this.exitPendingSnapshot,
  });
  final JobTrailStore store;
  final AppNavigation navigation;
  final String? displayName;
  final void Function(BuildContext anchor, FocusNode focus)? onAccountPressed;
  final bool visible;
  final VoidCallback? exitPendingSnapshot;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _read = {};
  JobTrailStore get store => widget.store;
  int get remaining =>
      (store.weeklyGoal.target - store.weeklyAchieved).clamp(0, 1 << 30);
  String get precisePercent =>
      '${(store.weeklyProgress * 100).toStringAsFixed(1).replaceAll('.', ',')}%';
  String get percent => precisePercent.replaceFirst(',0%', '%');
  final _goalFocus = FocusNode();
  final _notificationsFocus = FocusNode();
  final _accountFocus = FocusNode();

  @override
  void dispose() {
    _goalFocus.dispose();
    _notificationsFocus.dispose();
    _accountFocus.dispose();
    super.dispose();
  }

  Widget _surface(
    Widget child, {
    Color color = Colors.white,
    EdgeInsets padding = const EdgeInsets.all(14),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
  ActivityStreak get streak => calculateActivityStreak(
    referenceDate: store.referenceDate,
    appliedDates: store.applications.map(
      (application) => application.appliedAt,
    ),
  );

  Widget _streakCard(ActivityStreak activity) => _surface(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.local_fire_department_outlined,
              color: Color(0xFFB45309),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Konsistensi mingguan', 14, bold: true),
                  _label(
                    '${activity.consecutiveWeeks} minggu berturut-turut',
                    12,
                    color: AppColors.gray,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (!activity.hasActivity) ...[
          _label(
            'Belum ada aktivitas lamaran tercatat.',
            12,
            color: AppColors.gray,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        _label(
          'Satu lamaran tercatat membuat minggu aktif. Target 8 dihitung terpisah.',
          12,
          color: AppColors.gray,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: activity.weeks.map(_activityWeek).toList(),
        ),
        const SizedBox(height: AppSpacing.sm),
        _label(
          'Minggu ini belum memutus streak sampai berakhir. Menghapus lamaran dapat mengubah streak.',
          12,
          color: AppColors.gray,
        ),
      ],
    ),
  );

  Widget _activityWeek(ActivityWeek week) {
    final (status, icon, background, foreground) = switch (week.status) {
      ActivityWeekStatus.active => (
        'Aktif',
        Icons.check_circle_outline,
        AppColors.primaryLight,
        AppColors.primaryDark,
      ),
      ActivityWeekStatus.inactive => (
        'Tidak aktif',
        Icons.remove_circle_outline,
        AppColors.background,
        AppColors.gray,
      ),
      ActivityWeekStatus.pending => (
        'Menunggu',
        Icons.schedule_outlined,
        AppColors.peachTint,
        const Color(0xFF92400E),
      ),
    };
    final end = week.start.add(const Duration(days: 6));
    final startLabel = AppDates.formatDate(week.start);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Minggu $startLabel sampai ${AppDates.formatDate(end)}, $status',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 14, color: foreground),
            _label(
              '${startLabel.substring(0, 5)} · $status',
              11,
              color: foreground,
              bold: true,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> notifications(BuildContext anchor) async {
    var unreadOnly = false;
    final result = await showAppTask<String>(
      context,
      anchor: anchor,
      placement: AppTaskPlacement.contextual,
      returnFocus: _notificationsFocus,
      builder: (context, actions) => StatefulBuilder(
        builder: (context, refresh) => ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final unread = store.agendas.where((a) => !_read.contains(a.id));
            return AppTaskLayout(
              title: 'Notifikasi',
              onDismiss: actions.dismiss,
              dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      AppSelectionControl(
                        label: 'Semua (${store.agendas.length + 1})',
                        selected: !unreadOnly,
                        onPressed: () => refresh(() => unreadOnly = false),
                      ),
                      AppSelectionControl(
                        label: 'Belum dibaca ${unread.length}',
                        selected: unreadOnly,
                        onPressed: () => refresh(() => unreadOnly = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Tandai dibaca',
                    kind: AppButtonKind.secondary,
                    onPressed: () => refresh(
                      () => setState(
                        () => _read.addAll(store.agendas.map((a) => a.id)),
                      ),
                    ),
                  ),
                  for (final agenda in unreadOnly ? unread : store.agendas) ...[
                    _agenda(
                      agenda,
                      showRead: true,
                      onTap: () {
                        setState(() => _read.add(agenda.id));
                        actions.complete(agenda.applicationId);
                      },
                    ),
                    const Divider(height: 1, color: AppColors.border),
                  ],
                  if (unreadOnly && unread.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.md),
                      child: Text('Tidak ada notifikasi belum dibaca.'),
                    ),
                  if (!unreadOnly) ...[
                    const SizedBox(height: AppSpacing.sm),
                    const Text('Progres mingguan', style: AppTypography.strong),
                    Text(
                      '${store.weeklyAchieved} dari ${store.weeklyGoal.target} lamaran telah tercatat. Tinggal $remaining lagi untuk mencapai targetmu.',
                      style: AppTypography.caption,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
    if (mounted && result != null) widget.navigation.openDetail(result);
  }

  Future<void> weeklyGoal() async {
    int? selected;
    final result = await showAppTask<String>(
      context,
      returnFocus: _goalFocus,
      builder: (context, actions) => StatefulBuilder(
        builder: (context, refresh) => ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final start = store.weeklyGoal.weekStart;
            final day = start.add(Duration(days: selected ?? 0));
            final apps = store.applicationsInPeriod(
              start: day,
              end: day.add(const Duration(days: 1)),
            );
            return AppTaskLayout(
              title: 'Target Mingguan',
              onDismiss: actions.dismiss,
              dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: _target(streak),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text('Aktivitas lamaran', style: AppTypography.section),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < 7; i++)
                        _dayButton(
                          start,
                          i,
                          selected,
                          () => refresh(() => selected = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    selected == null
                        ? 'Pilih hari untuk melihat lamaran yang tercatat.'
                        : '${AppDates.formatDate(day)}: ${apps.length} lamaran',
                    style: AppTypography.caption,
                  ),
                  if (selected != null)
                    for (final app in apps)
                      TextButton(
                        onPressed: () => actions.complete(app.id),
                        child: Text(app.company),
                      ),
                  const SizedBox(height: AppSpacing.md),
                  _streakCard(streak),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (mounted && result != null) widget.navigation.openDetail(result);
  }

  Widget _dayButton(
    DateTime start,
    int index,
    int? selected,
    VoidCallback onTap,
  ) {
    final day = start.add(Duration(days: index));
    final count = store
        .applicationsInPeriod(start: day, end: day.add(const Duration(days: 1)))
        .length;
    final width = (MediaQuery.textScalerOf(context).scale(12) * 3.6 + 16).clamp(
      64.0,
      136.0,
    );
    return SizedBox(
      width: width,
      child: Semantics(
        label:
            '${_weekdays[index]}, ${AppDates.formatDate(day)}, $count lamaran',
        child: AppInteractiveSurface(
          selected: selected == index,
          onPressed: onTap,
          padding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            '${_days[index]}\n$count',
            textAlign: TextAlign.center,
            style: AppTypography.caption,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final initial = store.isConnected && !store.hasSnapshot;
      final loading = initial && store.phase != StorePhase.error;
      final name = widget.displayName?.trim();
      return LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= 900 &&
              MediaQuery.textScalerOf(context).scale(14) < 21;
          return SizedBox.expand(
            key: const ValueKey('S01'),
            child: ListView(
              key: const ValueKey('home-content'),
              padding: EdgeInsets.symmetric(
                horizontal: AppLayout.gutter(constraints.maxWidth),
                vertical: AppSpacing.md,
              ),
              children: [
                Center(
                  child: SizedBox(
                    width: AppLayout.maxContent,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: AuthBrand(size: 32, tagline: false),
                            ),
                            if (widget.onAccountPressed != null)
                              Builder(
                                builder: (anchor) => AppIconButton(
                                  label: 'Buka menu akun',
                                  icon: Icons.person_outline_rounded,
                                  focusNode: _accountFocus,
                                  onPressed: () => widget.onAccountPressed!(
                                    anchor,
                                    _accountFocus,
                                  ),
                                  content: AccountAvatar(name: name, size: 42),
                                ),
                              ),
                            const SizedBox(width: AppSpacing.xs),
                            Builder(
                              builder: (anchor) => AppIconButton(
                                label: 'Notifikasi',
                                icon: Icons.notifications_none_rounded,
                                focusNode: _notificationsFocus,
                                onPressed: initial
                                    ? null
                                    : () => notifications(anchor),
                                content: Badge(
                                  isLabelVisible: store.agendas.any(
                                    (a) => !_read.contains(a.id),
                                  ),
                                  backgroundColor: AppColors.peach,
                                  child: const Icon(
                                    Icons.notifications_none_rounded,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Semantics(
                              container: true,
                              header: true,
                              child: Text(
                                name == null || name.isEmpty
                                    ? 'Selamat datang'
                                    : 'Halo, $name',
                                style: AppTypography.heading.copyWith(
                                  fontSize: constraints.maxWidth < 360
                                      ? 18
                                      : 24,
                                ),
                              ),
                            ),
                            Tooltip(
                              message: store.canAddApplication
                                  ? 'Tambah Lamaran'
                                  : 'Tambah lamaran belum tersedia',
                              child: AppButton(
                                key: const ValueKey('home-add'),
                                label: 'Tambah Lamaran',
                                icon: Icons.add,
                                onPressed: store.canAddApplication
                                    ? widget.navigation.openAdd
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (initial && widget.exitPendingSnapshot != null)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: widget.exitPendingSnapshot,
                              child: const Text('Keluar'),
                            ),
                          ),
                        if (loading) ...[
                          Semantics(
                            liveRegion: true,
                            child: const Text(
                              'Memuat data JobTrail',
                              style: AppTypography.caption,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          HomeLoading(visible: widget.visible),
                        ] else if (initial)
                          AppFeedback(
                            kind: AppFeedbackKind.error,
                            title: 'Data JobTrail belum dapat dimuat',
                            detail:
                                store.failure?.issue.message ??
                                RepositoryIssue.unexpected.message,
                            action: AppButton(
                              label: 'Coba lagi',
                              kind: AppButtonKind.secondary,
                              onPressed: store.isRefreshing
                                  ? null
                                  : store.refresh,
                            ),
                          )
                        else ...[
                          if (store.isRefreshing)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: Semantics(
                                liveRegion: true,
                                child: const Text(
                                  'Memuat ulang data',
                                  style: AppTypography.caption,
                                ),
                              ),
                            ),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 5, child: _goal()),
                                const SizedBox(width: AppSpacing.lg),
                                Expanded(flex: 4, child: _agendaList()),
                              ],
                            )
                          else ...[
                            _goal(),
                            const SizedBox(height: AppSpacing.md),
                            _agendaList(),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          _recent(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );

  Widget _goal() {
    final activity = streak;
    final distribution = store.distribution();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            key: const ValueKey('home-weekly-goal'),
            container: true,
            button: true,
            label: 'Detail target mingguan',
            value:
                '${store.weeklyAchieved} dari ${store.weeklyGoal.target} lamaran, $precisePercent. Streak ${activity.consecutiveWeeks} minggu.',
            onTap: weeklyGoal,
            child: Material(
              color: AppColors.primaryDark,
              child: InkWell(
                excludeFromSemantics: true,
                focusNode: _goalFocus,
                focusColor: AppColors.white.withValues(alpha: .22),
                onTap: weeklyGoal,
                child: ExcludeSemantics(child: _target(activity)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = MediaQuery.textScalerOf(context).scale(12) > 18;
                final metrics = [
                  _metric(
                    'total',
                    'Total lamaran',
                    store.applications.length,
                    AppColors.navy,
                  ),
                  _metric(
                    'interview',
                    'Interview',
                    distribution[RecruitmentStatus.interview] ?? 0,
                    RecruitmentStatus.interview.foreground,
                  ),
                  _metric(
                    'offering',
                    'Offering',
                    distribution[RecruitmentStatus.offering] ?? 0,
                    RecruitmentStatus.offering.foreground,
                  ),
                ];
                return stacked
                    ? Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xs,
                        children: metrics,
                      )
                    : Row(
                        children: [
                          for (final metric in metrics) Expanded(child: metric),
                        ],
                      );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String id, String label, int value, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$value',
        key: ValueKey('home-$id'),
        style: AppTypography.section.copyWith(color: color, fontSize: 22),
      ),
      Text(label, style: AppTypography.caption),
    ],
  );

  Widget _target(ActivityStreak activity) {
    final start = store.weeklyGoal.weekStart;
    final target = store.weeklyGoal.target;
    final achieved = store.weeklyAchieved;
    final end = start.add(const Duration(days: 6));
    return ColoredBox(
      color: AppColors.primaryDark,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.xs,
              runSpacing: 4,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Target mingguan',
                      style: AppTypography.strong.copyWith(color: Colors.white),
                    ),
                    _label(_dateRange(start, end), 12, color: Colors.white),
                  ],
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.peachTint,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 4,
                    ),
                    child: _label(
                      'Streak · ${activity.consecutiveWeeks} minggu',
                      11,
                      bold: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              children: [
                Text.rich(
                  TextSpan(
                    text: '$achieved dari $target',
                    children: [
                      TextSpan(
                        text: ' lamaran',
                        style: AppTypography.caption.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  style: AppTypography.heading.copyWith(
                    color: Colors.white,
                    fontSize: 34,
                  ),
                ),
                _label(percent, 20, color: Colors.white, bold: true),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (target > 0)
              LayoutBuilder(
                builder: (context, limits) {
                  final minWidth =
                      MediaQuery.textScalerOf(context).scale(12) * 1.5 + 5;
                  if (target > 12 ||
                      limits.maxWidth < target * (minWidth + 4)) {
                    return LinearProgressIndicator(
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(AppRadius.line),
                      value: store.weeklyProgress,
                      color: AppColors.mint,
                      backgroundColor: Colors.white38,
                      semanticsLabel: 'Capaian mingguan',
                    );
                  }
                  return ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 0; i < target; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: i < achieved
                                    ? AppColors.mint
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: i < achieved
                                      ? AppColors.mint
                                      : Colors.white70,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Text(
                                  '${i + 1}'.padLeft(2, '0'),
                                  textAlign: TextAlign.center,
                                  style: AppTypography.caption.copyWith(
                                    color: i < achieved
                                        ? AppColors.navy
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, limits) {
                final columns =
                    (limits.maxWidth /
                            (MediaQuery.textScalerOf(context).scale(11) * 3.1))
                        .floor()
                        .clamp(1, 7);
                return Wrap(
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < 7; i++)
                      SizedBox(
                        width: limits.maxWidth / columns,
                        child: _weekday(start, i),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _weekday(DateTime start, int index) {
    final day = start.add(Duration(days: index));
    final isToday = day == store.referenceDate;
    final hasActivity = store.applications.any((app) => app.appliedAt == day);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isToday ? Colors.white : null,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(
          children: [
            _label(
              _days[index],
              11,
              color: isToday ? AppColors.primaryDark : Colors.white,
            ),
            _label(
              '${day.day}',
              11,
              color: isToday ? AppColors.primaryDark : Colors.white,
              bold: true,
            ),
            Icon(
              Icons.circle,
              size: 4,
              color: hasActivity ? AppColors.mint : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _agendaList() {
    final agendas =
        store.agendas
            .where((a) => !a.scheduledAt.isBefore(store.referenceInstantUtc))
            .toList()
          ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading(
          'Agenda terdekat',
          TextButton(
            onPressed: () => widget.navigation.showTab(AppTab.schedule),
            child: const Text('Lihat semua ›'),
          ),
        ),
        if (agendas.isEmpty)
          const AppFeedback(
            kind: AppFeedbackKind.empty,
            title: 'Tidak ada jadwal mendatang.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, agenda) in agendas.take(2).indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, color: AppColors.border),
                  _agenda(
                    agenda,
                    onTap: () =>
                        widget.navigation.openDetail(agenda.applicationId),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _agenda(
    Agenda agenda, {
    required VoidCallback onTap,
    bool showRead = false,
  }) {
    final app = store.applicationById(agenda.applicationId);
    final day = AppDates.wibDate(agenda.scheduledAt);
    final time = AppDates.formatWib(agenda.scheduledAt)
        .split(' ')
        .skip(1)
        .join(' ');
    final status = agenda.type == AgendaType.interview
        ? RecruitmentStatus.interview
        : RecruitmentStatus.test;
    final past = agenda.scheduledAt.isBefore(store.referenceInstantUtc);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showRead)
              Padding(
                padding: const EdgeInsets.only(
                  right: AppSpacing.xs,
                  top: AppSpacing.xs,
                ),
                child: Icon(
                  Icons.circle,
                  size: 7,
                  color: _read.contains(agenda.id)
                      ? Colors.transparent
                      : status.foreground,
                ),
              )
            else
              Container(
                width: MediaQuery.textScalerOf(context).scale(12) > 18
                    ? 82
                    : 76,
                decoration: const BoxDecoration(
                  border: Border(right: BorderSide(color: AppColors.border)),
                ),
                margin: const EdgeInsets.only(right: AppSpacing.xs),
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(
                      '${_days[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}',
                      12,
                      color: AppColors.primaryDark,
                      bold: true,
                    ),
                    _label(time, 12, color: AppColors.gray),
                  ],
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _recordHeading(
                    app?.company ?? (showRead ? 'Jadwal lamaran' : 'Lamaran'),
                    status,
                  ),
                  if (showRead) ...[
                    Text(switch ((agenda.type, past)) {
                      (AgendaType.interview, false) => 'Interview mendatang',
                      (AgendaType.interview, true) => 'Jadwal interview lalu',
                      (AgendaType.test, false) => 'Psikotes terjadwal',
                      (AgendaType.test, true) => 'Jadwal psikotes lalu',
                    }, style: AppTypography.caption),
                    Text(
                      AppDates.formatWib(agenda.scheduledAt),
                      style: AppTypography.caption,
                    ),
                  ] else if (app != null)
                    Text(app.position, style: AppTypography.caption),
                  if (agenda.locationOrLink.isNotEmpty)
                    Text(agenda.locationOrLink, style: AppTypography.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recent() {
    final apps = store.applications.toList()
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    return Column(
      key: const ValueKey('home-recents'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading(
          'Lamaran terbaru',
          Text('${apps.length} terdaftar', style: AppTypography.caption),
        ),
        if (apps.isEmpty)
          const AppFeedback(
            kind: AppFeedbackKind.empty,
            title: 'Belum ada lamaran.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, app) in apps.take(3).indexed) ...[
                  if (index > 0)
                    const Divider(height: 1, color: AppColors.border),
                  InkWell(
                    onTap: () => widget.navigation.openDetail(app.id),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _recordHeading(app.company, app.status),
                          const SizedBox(height: 4),
                          Text(app.position, style: AppTypography.body),
                          Text(
                            '${AppDates.formatDate(app.appliedAt)} · ${app.source}',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _sectionHeading(String text, Widget trailing) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: 4,
      children: [
        Text(text, style: AppTypography.section),
        trailing,
      ],
    ),
  );

  Widget _recordHeading(String name, RecruitmentStatus status) => LayoutBuilder(
    builder: (context, constraints) {
      final label = Text(name, style: AppTypography.strong);
      final chip = StatusChip(status: status, compact: true);
      return constraints.maxWidth < 190 ||
              MediaQuery.textScalerOf(context).scale(14) > 18
          ? Wrap(spacing: AppSpacing.xs, runSpacing: 4, children: [label, chip])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: label),
                const SizedBox(width: 4),
                chip,
              ],
            );
    },
  );
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _dateRange(DateTime start, DateTime end) {
  if (start.month == end.month) {
    return '${start.day}–${end.day} ${_months[end.month - 1]}';
  }
  return '${start.day} ${_months[start.month - 1]} – ${end.day} ${_months[end.month - 1]}';
}
