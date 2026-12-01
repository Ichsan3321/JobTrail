import 'package:flutter/material.dart';

import '../../widgets/destination_header.dart';

import '../../core/activity_streak.dart';
import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/routes/app_navigation.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';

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
  fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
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
  });
  final JobTrailStore store;
  final AppNavigation navigation;
  final String? displayName;
  final VoidCallback? onAccountPressed;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _read = {};
  JobTrailStore get store => widget.store;
  int get remaining =>
      (store.weeklyGoal.target - store.weeklyAchieved).clamp(0, 1 << 30);
  String get percent =>
      '${(store.weeklyProgress * 100).toStringAsFixed(1).replaceAll('.', ',')}%';
  Widget _progress({bool signature = false}) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: LinearProgressIndicator(
      minHeight: signature ? 8 : 6,
      value: store.weeklyProgress,
      color: signature ? AppColors.signatureProgress : AppColors.primary,
      backgroundColor: signature ? AppColors.signatureTrack : AppColors.border,
    ),
  );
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
  Widget _close(BuildContext context) => IconButton(
    tooltip: 'Tutup',
    onPressed: () => Navigator.pop(context),
    style: IconButton.styleFrom(backgroundColor: AppColors.background),
    icon: const Icon(Icons.close, color: AppColors.gray),
  );
  void _sheet(double height, Widget Function(BuildContext, StateSetter) body) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (context) => FractionallySizedBox(
        heightFactor: height,
        child: SafeArea(top: false, child: StatefulBuilder(builder: body)),
      ),
    );
  }

  Widget _sheetHeader(BuildContext context, String title, String subtitle) =>
      Column(
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.section.copyWith(fontSize: 20),
                      ),
                      _label(subtitle, 13, color: AppColors.gray),
                    ],
                  ),
                ),
                _close(context),
              ],
            ),
          ),
          const Divider(color: AppColors.border),
        ],
      );
  void notifications() {
    var unreadOnly = false;
    _sheet(
      .78,
      (context, refresh) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final agendas = store.agendas
              .where((a) => !unreadOnly || !_read.contains(a.id))
              .toList();
          return Column(
            children: [
              _sheetHeader(
                context,
                'Notifikasi',
                'Agenda dan aktivitas mingguan',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 8,
                  children: [
                    _filter(
                      'Semua (${store.agendas.length + 1})',
                      !unreadOnly,
                      () => refresh(() => unreadOnly = false),
                    ),
                    _filter(
                      'Belum dibaca ${store.agendas.where((a) => !_read.contains(a.id)).length}',
                      unreadOnly,
                      () => refresh(() => unreadOnly = true),
                    ),
                    TextButton(
                      onPressed: () => refresh(
                        () => setState(
                          () => _read.addAll(store.agendas.map((a) => a.id)),
                        ),
                      ),
                      child: Text(
                        'Tandai dibaca',
                        style: _text(12, color: AppColors.primary, bold: true),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.border),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final a in agendas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _notification(a),
                      ),
                    if (!unreadOnly)
                      _surface(
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.track_changes,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Progress mingguan', 14, bold: true),
                                  _label(
                                    '${store.weeklyAchieved} dari ${store.weeklyGoal.target} lamaran telah tercatat. Tinggal $remaining lagi untuk mencapai targetmu.',
                                    13,
                                    color: AppColors.gray,
                                  ),
                                  _label(
                                    'Target minggu ini',
                                    12,
                                    color: AppColors.gray,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        color: const Color(0xFFFAFAFF),
                      ),
                    if (unreadOnly && agendas.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Tidak ada notifikasi belum dibaca.'),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filter(
    String text,
    bool selected,
    VoidCallback tap, {
    String? dayDescription,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Semantics(
      button: true,
      selected: selected,
      label: dayDescription ?? text,
      onTap: tap,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: tap,
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: EdgeInsets.symmetric(
            horizontal: dayDescription == null ? 12 : 4,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            softWrap: dayDescription == null,
            style: _text(
              12,
              color: selected ? AppColors.primaryDark : AppColors.gray,
              bold: selected,
            ),
          ),
        ),
      ),
    ),
  );
  Widget _notification(Agenda a) {
    final isPast = a.scheduledAt.isBefore(store.referenceInstantUtc);
    final title = switch ((a.type, isPast)) {
      (AgendaType.interview, false) => 'Interview mendatang',
      (AgendaType.interview, true) => 'Jadwal interview lalu',
      (AgendaType.test, false) => 'Psikotes terjadwal',
      (AgendaType.test, true) => 'Jadwal psikotes lalu',
    };
    return InkWell(
      onTap: () {
        setState(() => _read.add(a.id));
        Navigator.pop(context);
        widget.navigation.openDetail(a.applicationId);
      },
      child: _surface(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tileIcon(a),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(title, 14, bold: true),
                  _label(
                    store.applicationById(a.applicationId)?.company ?? '',
                    13,
                    color: AppColors.gray,
                  ),
                  _label(
                    '${AppDates.formatWib(a.scheduledAt)} · ${a.locationOrLink}',
                    12,
                    color: AppColors.gray,
                  ),
                ],
              ),
            ),
            if (!_read.contains(a.id))
              const Icon(
                Icons.radio_button_checked,
                size: 16,
                color: AppColors.primary,
              ),
          ],
        ),
        color: const Color(0xFFFAFAFF),
      ),
    );
  }

  Widget _tileIcon(Agenda a) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: a.type == AgendaType.interview
          ? const Color(0xFFE0F2FE)
          : const Color(0xFFFEF3C7),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      a.type == AgendaType.interview
          ? Icons.calendar_today_outlined
          : Icons.fact_check_outlined,
      color: a.type == AgendaType.interview
          ? const Color(0xFF0369A1)
          : const Color(0xFFB45309),
      size: 22,
    ),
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

  void weeklyGoal() {
    int? selected;
    _sheet(
      .69,
      (context, refresh) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final start = store.weeklyGoal.weekStart;
          final day = start.add(Duration(days: selected ?? 0));
          final apps = store.applicationsInPeriod(
            start: day,
            end: day.add(const Duration(days: 1)),
          );
          return Column(
            children: [
              _sheetHeader(
                context,
                'Target Mingguan',
                '${AppDates.formatDate(start)} – ${AppDates.formatDate(start.add(const Duration(days: 6)))}',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _surface(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(
                            'Lamaran terkirim minggu ini',
                            13,
                            color: AppColors.gray,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 20,
                            children: [
                              _label(
                                '${store.weeklyAchieved} / ${store.weeklyGoal.target} lamaran',
                                22,
                                bold: true,
                              ),
                              _label(
                                percent,
                                14,
                                color: AppColors.primaryDark,
                                bold: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _progress(),
                          const SizedBox(height: 8),
                          _label(
                            '$remaining lamaran lagi untuk mencapai target',
                            12,
                            color: AppColors.gray,
                          ),
                        ],
                      ),
                      color: AppColors.primaryLight,
                      padding: const EdgeInsets.all(18),
                    ),
                    const SizedBox(height: 20),
                    _label('Aktivitas Minggu Ini', 15, bold: true),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final minTarget =
                            (MediaQuery.textScalerOf(context).scale(12) * 3 +
                                    12)
                                .clamp(48.0, double.infinity);
                        final columns = (width / minTarget).floor().clamp(1, 7);
                        final spacing = columns == 1
                            ? 0.0
                            : ((width - minTarget * columns) / (columns - 1))
                                  .clamp(0.0, 5.0);
                        return Wrap(
                          spacing: spacing,
                          runSpacing: 5,
                          children: [
                            for (var i = 0; i < 7; i++)
                              SizedBox(
                                width:
                                    (width - (columns - 1) * spacing) / columns,
                                child: Builder(
                                  builder: (context) {
                                    final date = start.add(Duration(days: i));
                                    final count = store
                                        .applicationsInPeriod(
                                          start: date,
                                          end: date.add(
                                            const Duration(days: 1),
                                          ),
                                        )
                                        .length;
                                    return _filter(
                                      '${_days[i]}\n$count',
                                      selected == i,
                                      () => refresh(() => selected = i),
                                      dayDescription:
                                          '${_weekdays[i]}, ${AppDates.formatDate(date)}, $count lamaran',
                                    );
                                  },
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _surface(
                      _label(
                        selected == null
                            ? 'Ketuk hari untuk melihat ringkasan lamaran.'
                            : '${AppDates.formatDate(day)}: ${apps.length} lamaran',
                        12,
                        color: AppColors.gray,
                      ),
                      color: AppColors.background,
                      padding: const EdgeInsets.all(12),
                    ),
                    if (selected != null)
                      for (final app in apps)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.navigation.openDetail(app.id);
                          },
                          child: Text(app.company),
                        ),
                    const SizedBox(height: 20),
                    _streakCard(streak),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final dist = store.distribution();
      final activity = streak;
      final agendas =
          store.agendas
              .where((a) => !a.scheduledAt.isBefore(store.referenceInstantUtc))
              .toList()
            ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      final apps = store.applications.toList()
        ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
      final agendaSection = <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            const Text('Jadwal Terdekat', style: AppTypography.section),
            TextButton(
              onPressed: () => widget.navigation.showTab(AppTab.schedule),
              child: _label(
                'Lihat semua ›',
                13,
                color: AppColors.primaryDark,
                bold: true,
              ),
            ),
          ],
        ),
        if (agendas.isEmpty)
          _label('Tidak ada jadwal mendatang.', 13, color: AppColors.gray),
        for (final a in agendas.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => widget.navigation.openDetail(a.applicationId),
              child: _surface(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: MediaQuery.textScalerOf(context)
                          .scale(50)
                          .clamp(50.0, 78.0),
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: a.type == AgendaType.interview
                            ? RecruitmentStatus.interview.background
                            : RecruitmentStatus.test.background,
                        borderRadius: BorderRadius.circular(AppRadius.button),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _days[AppDates.wibDate(a.scheduledAt).weekday - 1],
                            style: AppTypography.caption.copyWith(
                              color: AppColors.navy,
                            ),
                          ),
                          Text(
                            '${AppDates.wibDate(a.scheduledAt).day}',
                            style: AppTypography.metric.copyWith(
                              color: a.type == AgendaType.interview
                                  ? RecruitmentStatus.interview.foreground
                                  : RecruitmentStatus.test.foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(
                            a.type == AgendaType.interview
                                ? 'Interview User'
                                : 'Psikotes Online',
                            14,
                            bold: true,
                          ),
                          _label(
                            store.applicationById(a.applicationId)?.company ??
                                '',
                            13,
                            color: AppColors.gray,
                          ),
                          _label(
                            '${AppDates.formatWib(a.scheduledAt)} · ${a.locationOrLink}',
                            12,
                            color: AppColors.gray,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                color: AppColors.agendaTint,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
              ),
            ),
          ),
      ];
      final goal = Semantics(
        button: true,
        excludeSemantics: true,
        key: const ValueKey('home-weekly-goal'),
        label: 'Detail target mingguan',
        value:
            '${store.weeklyAchieved} dari ${store.weeklyGoal.target} lamaran, $percent. '
            'Streak ${activity.consecutiveWeeks} minggu.',
        onTap: weeklyGoal,
        child: Material(
          color: AppColors.signatureStart,
          borderRadius: BorderRadius.circular(AppRadius.hero),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: AppColors.signatureGradient,
            ),
            child: InkWell(
              excludeFromSemantics: true,
              onTap: weeklyGoal,
              borderRadius: BorderRadius.circular(AppRadius.hero),
              focusColor: const Color(0x38FFFFFF),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Target minggu ini',
                            style: TextStyle(
                              fontFamily: AppTypography.bodyFamily,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: AppColors.white),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${store.weeklyAchieved}',
                            style: AppTypography.displayMetric.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                          TextSpan(
                            text: ' dari ${store.weeklyGoal.target} lamaran',
                          ),
                        ],
                      ),
                      style: AppTypography.section.copyWith(
                        color: AppColors.onSignatureMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _progress(signature: true),
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: AppSpacing.sm,
                        runSpacing: 4,
                        children: [
                          Text(
                            '$remaining lamaran lagi untuk capai target',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.onSignatureMuted,
                            ),
                          ),
                          Text(
                            percent,
                            style: AppTypography.label.copyWith(
                              color: AppColors.signatureProgress,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Streak · ${activity.consecutiveWeeks} minggu',
                      style: AppTypography.label.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final overview = _surface(
        LayoutBuilder(
          builder: (context, c) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final item in [
                (
                  'Total',
                  store.applications.length,
                  AppColors.navy,
                  '+${store.weeklyAchieved} minggu ini',
                ),
                (
                  'Interview',
                  dist[RecruitmentStatus.interview]!,
                  const Color(0xFF0369A1),
                  '${agendas.where((a) => a.type == AgendaType.interview).length} mendatang',
                ),
                (
                  'Offering',
                  dist[RecruitmentStatus.offering]!,
                  const Color(0xFF047857),
                  '',
                ),
              ])
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(12) > 18
                      ? c.maxWidth
                      : (c.maxWidth - 20) / 3,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.$1, style: AppTypography.label),
                        Text(
                          '${item.$2}',
                          key: item.$1 == 'Total'
                              ? const ValueKey('home-total')
                              : null,
                          style: AppTypography.metric.copyWith(color: item.$3),
                        ),
                        if (item.$4.isNotEmpty)
                          Text(item.$4, style: AppTypography.caption),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 4,
        ),
      );
      final recent = <Widget>[
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          children: [
            const Text('Lamaran Terbaru', style: AppTypography.section),
            _label('${apps.length} Terdaftar', 12, color: AppColors.gray),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (apps.isEmpty)
          const Text('Belum ada lamaran.')
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final app in apps.take(3)) _application(app)],
            ),
          ),
      ];
      return Column(
        key: const ValueKey('S01'),
        children: [
          Expanded(
            child: ListView(
              key: const ValueKey('home-content'),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              children: [
                DestinationHeader(
                  title: 'Beranda',
                  subtitle: widget.displayName ?? 'Ringkasan lamaran',
                  leading: widget.onAccountPressed == null
                      ? null
                      : IconButton.filledTonal(
                          tooltip: 'Buka menu akun',
                          onPressed: widget.onAccountPressed,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            backgroundColor: AppColors.primaryLight,
                            foregroundColor: AppColors.primary,
                          ),
                          icon: widget.displayName == null
                              ? const Icon(Icons.person_outline_rounded)
                              : ExcludeSemantics(
                                  child: Text(
                                    widget.displayName!.characters.first
                                        .toUpperCase(),
                                    style: _text(
                                      18,
                                      color: AppColors.primary,
                                      bold: true,
                                    ),
                                  ),
                                ),
                        ),
                  action: IconButton(
                    tooltip: 'Notifikasi',
                    onPressed: notifications,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    icon: Stack(
                      children: [
                        const Icon(Icons.notifications_outlined, size: 22),
                        if (store.agendas.any((a) => !_read.contains(a.id)))
                          const Positioned(
                            right: 0,
                            top: 0,
                            child: Icon(
                              Icons.circle,
                              size: 6,
                              color: AppColors.peach,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (MediaQuery.sizeOf(context).width >=
                    AppLayout.twoColumnWidth + 40)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            goal,
                            const SizedBox(height: AppSpacing.md),
                            overview,
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: agendaSection,
                        ),
                      ),
                    ],
                  )
                else ...[
                  goal,
                  const SizedBox(height: AppSpacing.sm),
                  ...agendaSection,
                  const SizedBox(height: AppSpacing.xs),
                  overview,
                ],
                ...recent,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FloatingActionButton(
                key: const ValueKey('home-add'),
                onPressed: store.canAddApplication
                    ? widget.navigation.openAdd
                    : null,
                tooltip: store.canAddApplication
                    ? 'Tambah Lamaran'
                    : 'Tambah lamaran belum tersedia',
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                backgroundColor: store.canAddApplication
                    ? AppColors.primary
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                foregroundColor: store.canAddApplication
                    ? Colors.white
                    : Theme.of(context).disabledColor,
                elevation: 0,
                child: const Icon(Icons.add, size: 24),
              ),
            ),
          ),
        ],
      );
    },
  );
  Widget _application(Application app) => Material(
    color: AppColors.white,
    child: InkWell(
      onTap: () => widget.navigation.openDetail(app.id),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(app.company, style: AppTypography.section),
              Text(app.position, style: AppTypography.body),
              const SizedBox(height: 4),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: app.status, showDot: true),
                  Text(
                    '${app.location} · ${app.workType.label}',
                    style: AppTypography.caption,
                  ),
                  Text(
                    AppDates.formatDate(app.appliedAt),
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
