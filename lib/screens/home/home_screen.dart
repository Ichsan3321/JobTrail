import 'package:flutter/material.dart';

import '../../core/activity_streak.dart';
import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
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
TextStyle _text(double size, {Color? color, bool bold = false}) => TextStyle(
  fontFamily: AppTypography.bodyFamily,
  fontSize: size,
  color: color,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
);
Widget _label(String value, double size, {Color? color, bool bold = false}) =>
    Text(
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
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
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
    Color? color,
    EdgeInsets padding = const EdgeInsets.all(14),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? AppPalette.of(context).surface,
      border: Border.all(color: AppPalette.of(context).border),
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
            Icon(
              Icons.local_fire_department_outlined,
              color: AppPalette.of(context).warning,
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
                    color: AppPalette.of(context).gray,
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
            color: AppPalette.of(context).gray,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        _label(
          'Satu lamaran tercatat membuat minggu aktif. Target 8 dihitung terpisah.',
          12,
          color: AppPalette.of(context).gray,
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
          color: AppPalette.of(context).gray,
        ),
      ],
    ),
  );

  Widget _activityWeek(ActivityWeek week) {
    final (status, icon, background, foreground) = switch (week.status) {
      ActivityWeekStatus.active => (
        'Aktif',
        Icons.check_circle_outline,
        AppPalette.of(context).primaryLight,
        AppPalette.of(context).primaryDark,
      ),
      ActivityWeekStatus.inactive => (
        'Tidak aktif',
        Icons.remove_circle_outline,
        AppPalette.of(context).background,
        AppPalette.of(context).gray,
      ),
      ActivityWeekStatus.pending => (
        'Menunggu',
        Icons.schedule_outlined,
        AppPalette.of(context).peachTint,
        AppPalette.of(context).warning,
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

  Future<void> showNotifications(BuildContext anchor, FocusNode focus) async {
    var unreadOnly = false;
    final result = await showAppTask<String>(
      context,
      anchor: anchor,
      placement: AppTaskPlacement.contextual,
      returnFocus: focus,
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
                    Divider(height: 1, color: AppPalette.of(context).border),
                  ],
                  if (unreadOnly && unread.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.md),
                      child: Text('Tidak ada notifikasi belum dibaca.'),
                    ),
                  if (!unreadOnly) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Progres mingguan',
                      style: AppPalette.of(context).typography.strong,
                    ),
                    Text(
                      '${store.weeklyAchieved} dari ${store.weeklyGoal.target} lamaran telah tercatat. Tinggal $remaining lagi untuk mencapai targetmu.',
                      style: AppPalette.of(context).typography.caption,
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
                  Text(
                    'Aktivitas lamaran',
                    style: AppPalette.of(context).typography.section,
                  ),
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
                    style: AppPalette.of(context).typography.caption,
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
            style: AppPalette.of(context).typography.caption,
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
                vertical: AppSpacing.xs,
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
                                  outlined: true,
                                  onPressed: () => widget.onAccountPressed!(
                                    anchor,
                                    _accountFocus,
                                  ),
                                ),
                              ),
                            const SizedBox(width: AppSpacing.xs),
                            Builder(
                              builder: (anchor) => AppIconButton(
                                label: 'Notifikasi',
                                icon: Icons.notifications_none_rounded,
                                outlined: true,
                                focusNode: _notificationsFocus,
                                onPressed: initial
                                    ? null
                                    : () => showNotifications(
                                        anchor,
                                        _notificationsFocus,
                                      ),
                                content: Badge(
                                  isLabelVisible: store.agendas.any(
                                    (a) => !_read.contains(a.id),
                                  ),
                                  backgroundColor: AppPalette.of(context).peach,
                                  child: Icon(
                                    Icons.notifications_none_rounded,
                                    color: AppPalette.of(context).navy,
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
                              child: SizedBox(
                                width: constraints.maxWidth < 400
                                    ? (constraints.maxWidth - 190)
                                          .clamp(110, 210)
                                          .toDouble()
                                    : 260,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name == null || name.isEmpty
                                          ? 'Selamat datang'
                                          : 'Halo, $name',
                                      style: AppPalette.of(context)
                                          .typography
                                          .heading,
                                    ),
                                    Text(
                                      'Siap lanjutkan langkah kariermu hari ini?',
                                      style: AppPalette.of(context)
                                          .typography
                                          .caption,
                                    ),
                                  ],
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
                            child: Text(
                              'Memuat data JobTrail',
                              style: AppPalette.of(context).typography.caption,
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
                                child: Text(
                                  'Memuat ulang data',
                                  style: AppPalette.of(context).typography.caption,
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
              color: AppPalette.of(context).surface,
              child: InkWell(
                excludeFromSemantics: true,
                focusNode: _goalFocus,
                focusColor: AppPalette.of(context).focus.withValues(alpha: .22),
                onTap: weeklyGoal,
                child: ExcludeSemantics(child: _target(activity)),
              ),
            ),
          ),
          Divider(height: 1, color: AppPalette.of(context).outlineVariant),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = MediaQuery.textScalerOf(context).scale(12) > 18;
                final metrics = [
                  _metric(
                    'total',
                    'Total lamaran',
                    store.applications.length,
                    AppPalette.of(context).navy,
                  ),
                  _metric(
                    'interview',
                    'Interview',
                    distribution[RecruitmentStatus.interview] ?? 0,
                    AppPalette.of(context).textPrimary,
                  ),
                  _metric(
                    'offering',
                    'Offering',
                    distribution[RecruitmentStatus.offering] ?? 0,
                    AppPalette.of(context).textPrimary,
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
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(
        '$value',
        key: ValueKey('home-$id'),
        style: AppPalette.of(context).typography.metric.copyWith(color: color),
      ),
      Text(
        label,
        style: AppPalette.of(context).typography.caption,
        textAlign: TextAlign.center,
      ),
    ],
  );

  Widget _target(ActivityStreak activity) {
    final palette = AppPalette.of(context);
    final start = store.weeklyGoal.weekStart;
    final target = store.weeklyGoal.target;
    final achieved = store.weeklyAchieved;
    final end = start.add(const Duration(days: 6));
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Target mingguan', style: palette.typography.cardTitle),
              ),
              Text(
                percent,
                style: palette.typography.label.copyWith(color: palette.success),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_dateRange(start, end), style: palette.typography.caption),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: 4,
            children: [
              Text(
                '$achieved dari $target lamaran',
                style: palette.typography.section,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.successContainer,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_outlined,
                        size: 18,
                        color: palette.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Streak ${activity.consecutiveWeeks} minggu',
                          style: palette.typography.metadata.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (target > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            if (target <= 12)
              Row(
                children: [
                  for (var i = 0; i < target; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: i < achieved
                              ? palette.success
                              : palette.chartTrack,
                          borderRadius: BorderRadius.circular(AppRadius.line),
                        ),
                      ),
                    ),
                  ],
                ],
              )
            else
              LinearProgressIndicator(
                minHeight: 8,
                borderRadius: BorderRadius.circular(AppRadius.line),
                value: store.weeklyProgress,
                color: palette.success,
                backgroundColor: palette.chartTrack,
                semanticsLabel: 'Capaian mingguan',
              ),
          ],
        ],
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
          'Jadwal Mendatang',
          TextButton(
            key: const ValueKey('home-see-schedule'),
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
                    Divider(height: 1, color: AppPalette.of(context).border),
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
                      : AppPalette.of(context).statusInk(status),
                ),
              )
            else
              Container(
                width: MediaQuery.textScalerOf(context).scale(12) > 18
                    ? 82
                    : 76,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: AppPalette.of(context).border),
                  ),
                ),
                margin: const EdgeInsets.only(right: AppSpacing.xs),
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(
                      '${_days[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}',
                      12,
                      color: AppPalette.of(context).primaryDark,
                      bold: true,
                    ),
                    _label(time, 12, color: AppPalette.of(context).gray),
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
                    }, style: AppPalette.of(context).typography.caption),
                    Text(
                      AppDates.formatWib(agenda.scheduledAt),
                      style: AppPalette.of(context).typography.caption,
                    ),
                  ] else if (app != null)
                    Text(
                      app.position,
                      style: AppPalette.of(context).typography.caption,
                    ),
                  if (agenda.locationOrLink.isNotEmpty)
                    Text(
                      agenda.locationOrLink,
                      style: AppPalette.of(context).typography.caption,
                    ),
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
          TextButton(
            key: const ValueKey('home-see-board'),
            onPressed: () => widget.navigation.showTab(AppTab.board),
            child: const Text('Lihat semua'),
          ),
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
                    Divider(height: 1, color: AppPalette.of(context).border),
                  InkWell(
                    onTap: () => widget.navigation.openDetail(app.id),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _recordHeading(app.company, app.status),
                          const SizedBox(height: 4),
                          Text(
                            app.position,
                            style: AppPalette.of(context).typography.body,
                          ),
                          Text(
                            '${AppDates.formatDate(app.appliedAt)} · ${app.source}',
                            style: AppPalette.of(context).typography.caption,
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
        Text(text, style: AppPalette.of(context).typography.section),
        trailing,
      ],
    ),
  );

  Widget _recordHeading(String name, RecruitmentStatus status) => LayoutBuilder(
    builder: (context, constraints) {
      final label = Text(name, style: AppPalette.of(context).typography.strong);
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
