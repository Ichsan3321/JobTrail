import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_layout.dart';
import '../../widgets/app_skeleton.dart';
import '../auth/auth_brand.dart';
import '../../core/routes/app_navigation.dart';
import '../../data/jobtrail_store.dart';
import '../../data/jobtrail_repository.dart';
import '../../models/agenda.dart';
import 'add_agenda_sheet.dart';
import 'agenda_action_gate.dart';
import 'delete_agenda_dialog.dart';
import 'schedule_agenda_card.dart';
import 'schedule_format.dart';

/// S05 Interview Schedule (Figma `270:3817`, states `333:4879`, `333:4578`).
/// Reads agendas from the shared store; "today" is `store.referenceDate`.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.store,
    required this.navigation,
    this.monthCalendar = const bool.fromEnvironment(
      'JOBTRAIL_V2_MONTH_CALENDAR',
    ),
  });
  final JobTrailStore store;
  final AppNavigation navigation;
  final bool monthCalendar;
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  AppPalette get _palette => AppPalette.of(context);

  TextStyle _text(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: AppTypography.bodyFamily,
    fontSize: size,
    color: color ?? _palette.textPrimary,
    fontWeight: weight,
  );

  bool get _monthCalendar => widget.monthCalendar;
  int _periodOffset = 0;
  DateTime? _selectedDate;
  AgendaType? _normalType;
  AgendaType? _relatedType;

  AgendaType? get _type => widget.navigation.scheduleApplicationId == null
      ? _normalType
      : _relatedType;
  set _type(AgendaType? value) {
    if (widget.navigation.scheduleApplicationId == null) {
      _normalType = value;
    } else {
      _relatedType = value;
    }
  }

  /// A saved agenda waiting to be revealed. Kept until a read contains it,
  /// and only for the store (account session) that saved it.
  String? _revealId;
  JobTrailStore? _revealStore;
  int? _revealMinRevision;
  bool _revealEdited = false;
  int? _revealContext;
  int? _revealNavigationIntent;

  /// Schedule context generation: bumped whenever the visible context the
  /// user acts in changes (navigation to a tab or application scope, week,
  /// day or type filter). Late feedback is owned only by the context that
  /// started the intent, so a completion for application A never rewrites
  /// a newer "Agenda Terkait" view of B (or its filters).
  int _context = 0;

  /// One add sheet at a time (fast double tap on Add).
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    widget.navigation.addListener(_onNavigation);
    widget.store.addListener(_onStore);
  }

  @override
  void didUpdateWidget(covariant ScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.store, widget.store)) {
      oldWidget.store.removeListener(_onStore);
      widget.store.addListener(_onStore);
      _clearReveal();
    }
    if (!identical(oldWidget.navigation, widget.navigation)) {
      oldWidget.navigation.removeListener(_onNavigation);
      widget.navigation.addListener(_onNavigation);
      _newContext();
    }
  }

  void _onNavigation() {
    // Every navigation (another tab, another application scope, or the same
    // scope entered again) is a new context: late feedback of an earlier
    // intent no longer belongs here. The store still reconciles that write.
    _newContext();
    if (widget.navigation.selectedTab == AppTab.schedule &&
        widget.navigation.scheduleApplicationId != null) {
      _relatedType = null;
    }
  }

  void _onStore() => _tryReveal();

  @override
  void dispose() {
    widget.navigation.removeListener(_onNavigation);
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  void _clearReveal() {
    _revealId = null;
    _revealStore = null;
    _revealMinRevision = null;
    _revealEdited = false;
    _revealContext = null;
    _revealNavigationIntent = null;
  }

  void _newContext() {
    _context++;
    _clearReveal();
  }

  /// Read live navigation state, not the IndexedStack's shared route state
  /// (same rule as S06 `isActiveTab`).
  bool get _isActiveTab => widget.navigation.selectedTab == AppTab.schedule;

  /// Late feedback (snackbar, week/filter change) is owned by this screen
  /// only while it is mounted, its route is current, the Schedule tab is
  /// active, the store is the one of the session that saved the agenda and
  /// the Schedule context is still the one the intent started in.
  bool _ownsFeedback(
    JobTrailStore? owner,
    int? generation,
    int? navigationIntent,
  ) =>
      mounted &&
      identical(store, owner) &&
      generation == _context &&
      navigationIntent == widget.navigation.intentGeneration &&
      _isActiveTab &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  JobTrailStore get store => widget.store;

  /// Mock writes in memory. Backend creates go through `saveAgendaRemote`,
  /// which only accepts a write on a current snapshot with no read or write
  /// in flight; Add mirrors that so the sheet never opens onto a rejection
  /// (loading, refreshing, a failed refresh over cached data, signed out).
  bool get _canAdd => canStartAgendaCreate(store);

  /// Opens the add sheet prefilled with the selected date (week view) or the
  /// related application (Agenda Terkait view), then focuses the new agenda.
  Future<void> _openAddSheet() async {
    if (_sheetOpen || !_canAdd) return;
    final appFilter = widget.navigation.scheduleApplicationId;
    final owner = store;
    final intentContext = _context;
    final navigationIntent = widget.navigation.intentGeneration;
    _clearReveal();
    _sheetOpen = true;
    final String? id;
    try {
      id = await showAddAgendaSheet(
        context,
        store: owner,
        initialDate: appFilter == null ? _selectedDate : null,
        initialApplicationId: appFilter,
      );
    } finally {
      _sheetOpen = false;
    }
    if (id == null || !_ownsFeedback(owner, intentContext, navigationIntent)) {
      return;
    }
    _revealId = id;
    _revealStore = owner;
    _revealContext = intentContext;
    _revealNavigationIntent = navigationIntent;
    _tryReveal();
  }

  bool _canChangeAgenda(String id) =>
      !_sheetOpen && _isActiveTab && AgendaActionGate.canChange(store, id);

  /// "Ubah" (W13-024): the record and its revision are captured here, when
  /// the user opens the intent, and handed to the sheet unchanged.
  Future<void> _openEditSheet(String agendaId) async {
    if (!_canChangeAgenda(agendaId)) return;
    final owner = store;
    final intentContext = _context;
    final navigationIntent = widget.navigation.intentGeneration;
    final agenda = owner.agendaById(agendaId);
    if (agenda == null) return;
    final revision = owner.agendaRevision(agendaId);
    _clearReveal();
    _sheetOpen = true;
    final AgendaSaved? saved;
    try {
      saved = await showEditAgendaSheet(
        context,
        store: owner,
        agenda: agenda,
        expectedRevision: revision,
      );
    } finally {
      _sheetOpen = false;
    }
    if (saved == null ||
        !_ownsFeedback(owner, intentContext, navigationIntent)) {
      return;
    }
    _revealId = saved.id;
    _revealStore = owner;
    _revealContext = intentContext;
    _revealNavigationIntent = navigationIntent;
    _revealEdited = true;
    // Mock (null revisions) is synchronous, so the snapshot is already new.
    _revealMinRevision =
        saved.revision ?? (revision == null ? null : revision + 1);
    _tryReveal();
  }

  /// "Hapus" (W13-024): revision captured before the dialog is shown.
  Future<void> _deleteAgenda(String agendaId) async {
    if (!_canChangeAgenda(agendaId)) return;
    final owner = store;
    final intentContext = _context;
    final navigationIntent = widget.navigation.intentGeneration;
    final agenda = owner.agendaById(agendaId);
    if (agenda == null) return;
    final revision = owner.agendaRevision(agendaId);
    _sheetOpen = true;
    final bool deleted;
    try {
      deleted = await showDeleteAgendaDialog(
        context,
        store: owner,
        agenda: agenda,
        expectedRevision: revision,
      );
    } finally {
      _sheetOpen = false;
    }
    if (!mounted ||
        !deleted ||
        !_ownsFeedback(owner, intentContext, navigationIntent)) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          key: ValueKey('schedule-delete-result'),
          content: Text('Agenda dihapus'),
        ),
      );
  }

  /// Reveals [_revealId] once the snapshot contains it. A confirmed write
  /// whose reconciling read failed stays pending until a later read succeeds;
  /// a successful read without the ID (deleted elsewhere) drops it.
  void _tryReveal() {
    final id = _revealId;
    if (id == null || !_canAdd) return;
    if (!_ownsFeedback(_revealStore, _revealContext, _revealNavigationIntent)) {
      _clearReveal();
      return;
    }
    final agenda = store.agendaById(id);
    final min = _revealMinRevision;
    if (agenda != null && min != null && (agenda.revision ?? 0) < min) return;
    final edited = _revealEdited;
    _clearReveal();
    if (agenda == null || store.applicationById(agenda.applicationId) == null) {
      return;
    }
    _reveal(agenda, edited: edited);
  }

  void _reveal(Agenda agenda, {required bool edited}) {
    final appFilter = widget.navigation.scheduleApplicationId;
    final messenger = ScaffoldMessenger.of(context);
    final date = _dateOf(agenda);
    final stayRelated = appFilter == agenda.applicationId;
    if (appFilter != null && !stayRelated) {
      // Same context: the user picked another application in the sheet.
      widget.navigation.showTab(AppTab.schedule);
    }
    setState(() {
      _periodOffset = _monthCalendar
          ? ScheduleFormat.monthDistance(store.referenceDate, date)
          : ScheduleFormat.weekStartSunday(date)
                    .difference(
                      ScheduleFormat.weekStartSunday(store.referenceDate),
                    )
                    .inDays ~/
                7;
      _selectedDate = stayRelated ? null : date;
      _type = null;
    });
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('schedule-saved-snackbar'),
          content: Text(
            '${edited ? 'Agenda diperbarui' : 'Agenda tersimpan'}: '
            '${ScheduleFormat.shortDayMonth(date)}, '
            '${ScheduleFormat.timeWib(agenda.scheduledAt)} WIB',
          ),
        ),
      );
  }

  void _shiftPeriod(int delta) => setState(() {
    _newContext();
    _periodOffset += delta;
    _selectedDate = null;
  });

  void _toggleDate(DateTime date) => setState(() {
    _newContext();
    _selectedDate = _selectedDate == date ? null : date;
  });

  void _selectType(AgendaType? type) => setState(() {
    _newContext();
    _type = type;
    // Preserve the released week shortcut while the month view treats
    // agenda type and the selected date as independent filters.
    if (!_monthCalendar && type == null) _selectedDate = null;
  });

  static DateTime _dateOf(Agenda agenda) =>
      AppDates.wibDate(agenda.scheduledAt);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([store, widget.navigation]),
    builder: (context, _) {
      final today = store.referenceDate;
      final periodStart = _monthCalendar
          ? AppDates.date(today.year, today.month + _periodOffset, 1)
          : ScheduleFormat.addDays(
              ScheduleFormat.weekStartSunday(today),
              7 * _periodOffset,
            );
      final periodEnd = _monthCalendar
          ? AppDates.date(periodStart.year, periodStart.month + 1, 1)
          : ScheduleFormat.addDays(periodStart, 7);
      final days = _monthCalendar
          ? ScheduleFormat.monthSlots(periodStart)
          : [
              for (var i = 0; i < 7; i++)
                ScheduleFormat.addDays(periodStart, i),
            ];

      final appFilter = widget.navigation.scheduleApplicationId;
      final filterApp = appFilter == null
          ? null
          : store.applicationById(appFilter);
      final scoped =
          (appFilter == null ? store.agendas : store.agendasFor(appFilter))
              .where((a) => store.applicationById(a.applicationId) != null)
              .toList()
            ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      final inPeriod = scoped.where((a) {
        final date = _dateOf(a);
        return !date.isBefore(periodStart) && date.isBefore(periodEnd);
      }).toList();
      // Related-application view lists every agenda of that application.
      final base = appFilter == null ? inPeriod : scoped;
      final selected = appFilter == null ? _selectedDate : null;
      final dayFiltered = selected == null
          ? base
          : base.where((a) => _dateOf(a) == selected).toList();
      final visible = _type == null
          ? dayFiltered
          : dayFiltered.where((a) => a.type == _type).toList();

      final waiting = !store.hasSnapshot && store.phase == StorePhase.loading;
      final failed = !store.hasSnapshot && store.phase == StorePhase.error;
      final calendar = _monthCalendar
          ? _monthCalendarCard(
              context,
              days,
              periodStart,
              periodEnd,
              today,
              base,
              datesResolved: !waiting && !failed,
            )
          : _calendar(
              days.cast<DateTime>(),
              periodStart,
              periodEnd,
              today,
              base,
              datesResolved: !waiting && !failed,
            );
      final upcoming = selected == null || !_monthCalendar
          ? const <Agenda>[]
          : base
                .where(
                  (a) =>
                      _dateOf(a).isAfter(selected) &&
                      !a.scheduledAt.isBefore(store.referenceInstantUtc) &&
                      (_type == null || a.type == _type),
                )
                .toList();
      final agenda = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            appFilter != null
                ? 'Agenda terkait'
                : !_monthCalendar
                ? 'Agenda minggu ini'
                : selected != null
                ? 'Agenda Hari Terpilih'
                : 'Agenda ${ScheduleFormat.monthYear(periodStart)}',
            style: _palette.typography.section,
          ),
          const SizedBox(height: AppSpacing.xs),
          if (waiting)
            const _AgendaLoading()
          else if (failed)
            ListTile(
              title: Text(
                store.failure?.issue.message ?? 'Jadwal belum dapat dimuat.',
              ),
              trailing: TextButton(
                onPressed: store.refresh,
                child: const Text('Muat ulang'),
              ),
            )
          else ...[
            _typeFilter(base),
            const SizedBox(height: AppSpacing.sm),
            ...(visible.isEmpty
                ? _emptyGroup(selected)
                : _groups(visible, today)),
            if (upcoming.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Agenda Berikutnya',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              ..._groups(upcoming, today),
            ],
          ],
        ],
      );

      return LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= AppLayout.desktop;
          final narrow = constraints.maxWidth < 344;
          final calendarSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              calendar,
              const SizedBox(height: AppSpacing.sm),
              if (!_monthCalendar && !waiting && !failed)
                narrow
                    ? _inset(_summary(today, scoped, base, dayFiltered))
                    : _summary(today, scoped, base, dayFiltered),
            ],
          );
          return ListView(
            key: const ValueKey('S05'),
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.lg,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.maxContent,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _inset(_titleRow()),
                      if (store.hasUnreconciledAgendaMutation)
                        _inset(
                          ListTile(
                            key: const ValueKey('schedule-action-recovery'),
                            title: const Text('Periksa hasil perubahan agenda'),
                            trailing: TextButton(
                              onPressed: store.isRefreshing || store.isMutating
                                  ? null
                                  : store.refresh,
                              child: const Text('Muat ulang'),
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      if (appFilter != null) ...[
                        _inset(
                          _relatedBanner(filterApp?.company ?? 'lamaran ini'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _inset(agenda),
                      ] else if (wide)
                        _inset(
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 4, child: calendarSection),
                              const SizedBox(width: AppSpacing.lg),
                              Expanded(flex: 6, child: agenda),
                            ],
                          ),
                        )
                      else ...[
                        if (narrow)
                          calendarSection
                        else
                          _inset(calendarSection),
                        const SizedBox(height: AppSpacing.md),
                        _inset(agenda),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  static const _pageInset = AppSpacing.md;
  static const _minTarget = 44.0;

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _pageInset),
    child: child,
  );

  Widget _titleRow() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(child: AuthBrand(size: 32, tagline: false)),
          const SizedBox(width: AppSpacing.xs),
          _addButton(),
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      Semantics(
        header: true,
        child: Text('Jadwal Seleksi', style: _palette.typography.heading),
      ),
    ],
  );

  Widget _monthCalendarCard(
    BuildContext context,
    List<DateTime?> slots,
    DateTime start,
    DateTime end,
    DateTime today,
    List<Agenda> agendas, {
    required bool datesResolved,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final counts = <DateTime, int>{};
    if (datesResolved) {
      for (final agenda in agendas) {
        counts.update(_dateOf(agenda), (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final canGoBack = start.isAfter(ScheduleFormat.firstDate);
    final canGoForward = !end.isAfter(ScheduleFormat.lastDate);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('schedule-month-prev'),
                  tooltip: 'Bulan sebelumnya',
                  onPressed: canGoBack ? () => _shiftPeriod(-1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    ScheduleFormat.monthYear(start),
                    key: const ValueKey('schedule-month-title'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const ValueKey('schedule-month-next'),
                  tooltip: 'Bulan berikutnya',
                  onPressed: canGoForward ? () => _shiftPeriod(1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
              children: [
                for (final label in const [
                  'Min',
                  'Sen',
                  'Sel',
                  'Rab',
                  'Kam',
                  'Jum',
                  'Sab',
                ])
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, style: theme.textTheme.labelMedium),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (var index = 0; index < slots.length; index += 7)
              Row(
                children: [
                  for (final day in slots.getRange(index, index + 7))
                    Expanded(
                      child: day == null
                          ? const SizedBox(height: 48)
                          : _monthDay(
                              day,
                              today,
                              counts[day] ?? 0,
                              datesResolved,
                            ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _monthDay(DateTime day, DateTime today, int count, bool resolved) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSelected = day == _selectedDate;
    final isToday = day == today;
    final textColor = isSelected ? colors.onPrimary : colors.onSurface;
    final hasAgenda = resolved && count > 0;
    final label = [
      ScheduleFormat.dayMonthLong(day),
      if (isToday) 'hari ini',
      if (resolved) '$count agenda',
      if (isSelected) 'terpilih',
    ].join(', ');
    final radius = BorderRadius.circular(AppRadius.button);

    return Semantics(
      label: label,
      button: true,
      selected: isSelected,
      onTap: () => _toggleDate(day),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('schedule-day-${day.toIso8601String().substring(0, 10)}'),
        borderRadius: radius,
        focusColor: colors.primaryContainer,
        onTap: () => _toggleDate(day),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Ink(
            height: 44,
            decoration: BoxDecoration(
              color: isSelected ? colors.primary : Colors.transparent,
              borderRadius: radius,
              border: isToday
                  ? Border.all(
                      color: isSelected ? colors.onPrimary : colors.primary,
                      width: 2,
                    )
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${day.day}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: textColor,
                    ),
                  ),
                ),
                if (hasAgenda)
                  Positioned(
                    bottom: 3,
                    child: Icon(
                      Icons.circle,
                      size: 5,
                      color: isSelected ? textColor : colors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _calendar(
    List<DateTime> days,
    DateTime weekStart,
    DateTime weekEnd,
    DateTime today,
    List<Agenda> agendas, {
    required bool datesResolved,
  }) {
    final last = days.last;
    final first = weekStart.month == last.month
        ? '${weekStart.day}'
        : ScheduleFormat.dayMonth(weekStart);
    final weekLabel = '$first–${ScheduleFormat.dayMonth(last)} · WIB';
    return Material(
      color: _palette.primaryLight,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              4,
            ),
            child: _monthRow(weekStart, weekEnd, today),
          ),
          _weekStrip(days, today, agendas, datesResolved: datesResolved),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.xs,
              runSpacing: 4,
              children: [
                if (datesResolved)
                  Text('• Ada agenda', style: _palette.typography.caption),
                Text(weekLabel, style: _palette.typography.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _addUnavailableHint = 'Tersedia setelah data terbaru dimuat';

  /// Header Add. While writes are not ready it reads as disabled both
  /// visually (same surfaceContainerHighest + disabledColor roles as the
  /// disabled empty-state button) and in the accessibility tree.
  Widget _addButton() {
    final enabled = _canAdd;
    final theme = Theme.of(context);
    final showLabel =
        MediaQuery.sizeOf(context).width >= 345 &&
        MediaQuery.textScalerOf(context).scale(14) <= 20;
    return Tooltip(
      message: enabled ? 'Tambah agenda' : _addUnavailableHint,
      excludeFromSemantics: true,
      child: Semantics(
        key: const ValueKey('schedule-add-semantics'),
        container: true,
        button: true,
        enabled: enabled,
        label: 'Tambah agenda',
        hint: enabled ? null : _addUnavailableHint,
        child: Material(
          key: const ValueKey('schedule-add-surface'),
          color: enabled
              ? _palette.primaryDark
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: InkWell(
            key: const ValueKey('schedule-add'),
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: enabled ? _openAddSheet : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add,
                      key: const ValueKey('schedule-add-icon'),
                      color: enabled ? _palette.onPrimary : theme.disabledColor,
                      size: 22,
                    ),
                    if (showLabel) ...[
                      const SizedBox(width: 4),
                      ExcludeSemantics(
                        child: Text(
                          'Tambah Agenda',
                          style: _palette.typography.strong.copyWith(
                            color: enabled
                                ? _palette.onPrimary
                                : theme.disabledColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _monthRow(DateTime weekStart, DateTime weekEnd, DateTime today) {
    // JT-BUG-012: stop at the week that contains a supported-range bound.
    final canGoBack = weekStart.isAfter(ScheduleFormat.firstDate);
    // weekEnd is exclusive, so the last visible day is weekEnd - 1.
    final canGoForward = !weekEnd.isAfter(ScheduleFormat.lastDate);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                // Month of the week's midpoint, so cross-month weeks read well.
                ScheduleFormat.monthYear(ScheduleFormat.addDays(weekStart, 3)),
                style: _palette.typography.section,
              ),
              const SizedBox(height: 2),
              Text(
                'Hari ini · ${ScheduleFormat.longDate(today)}',
                key: const ValueKey('schedule-today'),
                style: _text(12, color: _palette.gray),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        _weekButton(
          key: const ValueKey('schedule-week-prev'),
          tooltip: 'Minggu sebelumnya',
          icon: Icons.chevron_left,
          onTap: canGoBack ? () => _shiftPeriod(-1) : null,
        ),
        _weekButton(
          key: const ValueKey('schedule-week-next'),
          tooltip: 'Minggu berikutnya',
          icon: Icons.chevron_right,
          onTap: canGoForward ? () => _shiftPeriod(1) : null,
        ),
      ],
    );
  }

  Widget _weekButton({
    required Key key,
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
  }) => Tooltip(
    message: tooltip,
    excludeFromSemantics: true,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _palette.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _palette.border),
              ),
              child: Icon(
                icon,
                size: 18,
                color: onTap == null ? _palette.border : _palette.navy,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Seven equal slots; each whole slot (incl. the 3 px visual gap) is the
  /// tap target. On narrow screens the strip eats into the page inset so a
  /// slot never drops below 44 px (320 → 6 px inset, 393 → 20 px as Figma).
  Widget _weekStrip(
    List<DateTime> days,
    DateTime today,
    List<Agenda> base, {
    required bool datesResolved,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final inset = ((constraints.maxWidth - 7 * _minTarget) / 2).clamp(
        0.0,
        _pageInset - 3,
      );
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final day in days)
              Expanded(
                child: _dayChip(
                  day,
                  isToday: day == today,
                  isSelected: day == _selectedDate,
                  enabled: ScheduleFormat.isInRange(day),
                  datesResolved: datesResolved,
                  agendas: base.where((a) => _dateOf(a) == day).toList(),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _dayChip(
    DateTime day, {
    required bool isToday,
    required bool isSelected,
    required bool enabled,
    required bool datesResolved,
    required List<Agenda> agendas,
  }) {
    final Color background;
    final Color border;
    final Color labelColor;
    final Color dateColor;
    if (isSelected) {
      background = _palette.primary;
      border = _palette.primary;
      labelColor = _palette.onPrimary;
      dateColor = _palette.onPrimary;
    } else if (isToday) {
      background = _palette.primaryLight;
      border = _palette.primary;
      labelColor = _palette.primaryDark;
      dateColor = _palette.primaryDark;
    } else if (!enabled) {
      // Outside the supported range (JT-BUG-012): visible but inert.
      background = _palette.background;
      border = _palette.border;
      labelColor = _palette.border;
      dateColor = _palette.border;
    } else {
      background = _palette.white;
      border = _palette.border;
      labelColor = _palette.gray;
      dateColor = _palette.navy;
    }
    final dots = <Color>[
      for (final a in agendas.take(3))
        isSelected
            ? _palette.onPrimary
            : ScheduleAgendaCard.typeForeground(context, a.type),
    ];
    final label = [
      ScheduleFormat.dayMonthLong(day),
      if (isToday) 'hari ini',
      if (datesResolved) '${agendas.length} agenda',
      if (isSelected) 'terpilih',
      if (!enabled) 'di luar rentang',
    ].join(', ');
    final onTap = enabled ? () => _toggleDate(day) : null;
    final radius = BorderRadius.circular(AppRadius.button);
    return Semantics(
      selected: isSelected,
      label: label,
      button: true,
      enabled: enabled,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: ValueKey('schedule-day-${day.toIso8601String().substring(0, 10)}'),
        onTap: onTap,
        focusColor: _palette.primaryDark.withValues(alpha: .2),
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: _minTarget,
            minHeight: 68,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Ink(
              decoration: BoxDecoration(
                color: background,
                borderRadius: radius,
                border: Border.all(color: border, width: isToday ? 1.5 : 1),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          ScheduleFormat.dayLong(day).substring(0, 3),
                          style: _text(
                            10,
                            color: labelColor,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${day.day}',
                          style: _text(
                            16,
                            color: dateColor,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (isToday)
                        FittedBox(
                          child: Text(
                            'Kini',
                            style: _text(10, color: labelColor),
                          ),
                        ),
                      if (dots.isNotEmpty)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final color in dots)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                child: Icon(
                                  Icons.circle,
                                  size: 5,
                                  color: color,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _relatedBanner(String company) => Row(
    children: [
      Expanded(
        child: Text(
          'Agenda untuk $company',
          style: _text(12, color: _palette.gray, weight: FontWeight.w600),
        ),
      ),
      TextButton(
        onPressed: () => widget.navigation.showTab(AppTab.schedule),
        child: const Text('Tampilkan semua agenda'),
      ),
    ],
  );

  Widget _summary(
    DateTime today,
    List<Agenda> scoped,
    List<Agenda> base,
    List<Agenda> dayFiltered,
  ) {
    final String title;
    final String detail;
    if (_selectedDate != null && dayFiltered.isEmpty) {
      title =
          'Tidak ada agenda pada ${ScheduleFormat.longDayMonth(_selectedDate!)}';
      detail =
          'Pilih tanggal lain atau ketuk "Semua" untuk melihat '
          '${base.length} agenda minggu ini.';
    } else {
      final horizon = ScheduleFormat.addDays(today, 7);
      final upcoming = scoped.where((a) {
        final date = _dateOf(a);
        return !a.scheduledAt.isBefore(store.referenceInstantUtc) &&
            date.isBefore(horizon);
      }).toList();
      final interviews = upcoming
          .where((a) => a.type == AgendaType.interview)
          .length;
      final tests = upcoming.length - interviews;
      title = '${upcoming.length} agenda dalam 7 hari ke depan';
      final parts = ['$interviews interview', '$tests test/psikotes'];
      if (upcoming.isNotEmpty) {
        final next = upcoming.first;
        parts.add(
          'terdekat ${ScheduleFormat.relativeDay(_dateOf(next), today)} '
          '${ScheduleFormat.timeWib(next.scheduledAt)} WIB',
        );
      }
      detail = parts.join(' · ');
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: _palette.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: _palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            key: const ValueKey('schedule-summary-title'),
            style: _palette.typography.strong,
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            key: const ValueKey('schedule-summary-detail'),
            style: _palette.typography.caption,
          ),
        ],
      ),
    );
  }

  Widget _typeFilter(List<Agenda> base) {
    final interviews = base.where((a) => a.type == AgendaType.interview).length;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        _pill(
          'all',
          'Semua',
          base.length,
          _type == null,
          () => _selectType(null),
        ),
        _pill(
          'interview',
          AgendaType.interview.label,
          interviews,
          _type == AgendaType.interview,
          () => _selectType(AgendaType.interview),
        ),
        _pill(
          'test',
          AgendaType.test.label,
          base.length - interviews,
          _type == AgendaType.test,
          () => _selectType(AgendaType.test),
        ),
      ],
    );
  }

  Widget _pill(
    String id,
    String label,
    int count,
    bool active,
    VoidCallback onTap,
  ) {
    final color = active ? _palette.primaryDark : _palette.navy;
    return Semantics(
      selected: active,
      child: Material(
        color: active ? _palette.primaryLight : _palette.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: active ? _palette.primary : _palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('schedule-filter-$id'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: _text(12, color: color, weight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Opacity(
                    opacity: 0.8,
                    child: Text(
                      '$count',
                      style: _text(13, color: color, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupHeader(DateTime date, DateTime today) {
    final diff = date.difference(today).inDays;
    final isPast = diff < 0;
    final badge = isPast
        ? 'Lewat'
        : diff == 0
        ? 'Hari ini'
        : diff == 1
        ? 'Besok'
        : 'Mendatang';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            ScheduleFormat.longDayMonth(date),
            style: _text(12, color: _palette.gray, weight: FontWeight.w700),
          ),
          Container(
            key: isPast
                ? ValueKey(
                    'schedule-past-badge-${date.toIso8601String().substring(0, 10)}',
                  )
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isPast ? _palette.border : _palette.primaryLight,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Text(
              badge,
              style: _text(
                10,
                color: isPast ? _palette.gray : _palette.primaryDark,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _groups(List<Agenda> visible, DateTime today) {
    final grouped = <DateTime, List<Agenda>>{};
    for (final agenda in visible) {
      grouped.putIfAbsent(_dateOf(agenda), () => []).add(agenda);
    }
    return [
      for (final entry in grouped.entries) ...[
        _groupHeader(entry.key, today),
        for (final agenda in entry.value) ...[
          ScheduleAgendaCard(
            agenda: agenda,
            application: store.applicationById(agenda.applicationId)!,
            onTap: () => widget.navigation.openDetail(agenda.applicationId),
            onEdit: () => _openEditSheet(agenda.id),
            onDelete: () => _deleteAgenda(agenda.id),
            actionsAvailable: () => _canChangeAgenda(agenda.id),
            availability: Listenable.merge([store, widget.navigation]),
            actionsNote: AgendaActionGate.gatedNote,
            isPast: agenda.scheduledAt.isBefore(store.referenceInstantUtc),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
      ],
    ];
  }

  List<Widget> _emptyGroup(DateTime? date) {
    return [
      if (date != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            ScheduleFormat.longDayMonth(date),
            style: _text(12, color: _palette.gray, weight: FontWeight.w700),
          ),
        ),
      Container(
        key: const ValueKey('schedule-empty'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: _palette.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: _palette.border),
        ),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: _palette.peachTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_today_outlined,
                size: 28,
                color: _palette.peach,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              date != null
                  ? 'Belum ada agenda di tanggal ini'
                  : _monthCalendar
                  ? 'Belum ada agenda di bulan ini'
                  : 'Belum ada agenda di minggu ini',
              textAlign: TextAlign.center,
              style: _text(15, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Tambahkan jadwal tes atau interview dari lamaran yang sedang '
              'berjalan agar tidak terlewat.',
              textAlign: TextAlign.center,
              style: _text(12, color: _palette.gray),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              key: const ValueKey('schedule-empty-add'),
              onPressed: _canAdd ? _openAddSheet : null,
              style: FilledButton.styleFrom(
                backgroundColor: _palette.primary,
                foregroundColor: _palette.onPrimary,
                minimumSize: const Size(180, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
              ),
              // No explicit colour: the button's foreground switches to the
              // disabled role while writes are not ready (white on grey was
              // unreadable and looked enabled).
              child: const Text(
                '+ Tambah Agenda',
                style: TextStyle(
                  fontFamily: AppTypography.bodyFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
    ];
  }
}

class _AgendaLoading extends StatelessWidget {
  const _AgendaLoading();

  @override
  Widget build(BuildContext context) => const AppSkeleton(
    key: ValueKey('schedule-loading'),
    label: 'Memuat jadwal',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSkeletonShape(width: 152, height: 44, radius: AppRadius.button),
        SizedBox(height: AppSpacing.md),
        AppSkeletonShape(height: 104, radius: AppRadius.card),
        SizedBox(height: AppSpacing.sm),
        AppSkeletonShape(height: 104, radius: AppRadius.card),
      ],
    ),
  );
}
