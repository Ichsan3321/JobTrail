import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
import '../../core/routes/app_navigation.dart';
import '../../core/theme/app_layout.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_interactive_surface.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/app_task_overlay.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';

part 'board_sheets.dart';

/// S02 Career Workspace.
/// Reads the shared store only; filter/search/sort are view state, not data.
class BoardScreen extends StatefulWidget {
  const BoardScreen({
    super.key,
    required this.store,
    required this.navigation,
    this.savedApplicationId,
  });
  final JobTrailStore store;
  final AppNavigation navigation;
  final String? savedApplicationId;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

enum BoardSort {
  newest('Terbaru', 'Terbaru dilamar'),
  oldest('Terlama', 'Terlama dilamar'),
  company('A–Z', 'Nama perusahaan A–Z');

  const BoardSort(this.label, this.sheetLabel);
  final String label;
  final String sheetLabel;
}

class _BoardScreenState extends State<BoardScreen> {
  final _searchController = TextEditingController();
  RecruitmentStatus? _statusFilter;
  BoardSort _sort = BoardSort.newest;
  Set<String> _sources = const {};
  String? _previewId;
  final _savedRow = GlobalKey();

  @override
  void didUpdateWidget(covariant BoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final savedId = widget.savedApplicationId;
    if (savedId == null || savedId == oldWidget.savedApplicationId) return;
    final saved = widget.store.applicationById(savedId);
    if (saved == null) return;
    _previewId = savedId;

    if (!_matchesSearch(saved, _query.toLowerCase())) _searchController.clear();
    if (!_matchesStatus(saved)) _statusFilter = null;
    if (!_matchesSource(saved)) _sources = {..._sources, saved.source};
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.savedApplicationId != savedId) return;
      if (_savedRow.currentContext case final row?) {
        unawaited(Scrollable.ensureVisible(row));
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _query => _searchController.text.trim();

  bool _matchesSearch(Application app, String query) =>
      query.isEmpty ||
      app.company.toLowerCase().contains(query) ||
      app.position.toLowerCase().contains(query);

  bool _matchesStatus(Application app) =>
      _statusFilter == null || app.status == _statusFilter;

  bool _matchesSource(Application app) =>
      _sources.isEmpty || _sources.contains(app.source);

  List<Application> _visible(List<Application> all) {
    final query = _query.toLowerCase();
    final items = all
        .where(
          (app) =>
              _matchesStatus(app) &&
              _matchesSource(app) &&
              _matchesSearch(app, query),
        )
        .toList();
    int byCompany(Application a, Application b) =>
        a.company.toLowerCase().compareTo(b.company.toLowerCase());
    items.sort((a, b) {
      final order = switch (_sort) {
        BoardSort.newest => b.appliedAt.compareTo(a.appliedAt),
        BoardSort.oldest => a.appliedAt.compareTo(b.appliedAt),
        BoardSort.company => byCompany(a, b),
      };
      return order != 0 ? order : byCompany(a, b);
    });
    return items;
  }

  /// Distinct sources from shared data, so every chip can match something.
  List<String> get _availableSources => {
    for (final app in widget.store.applications) app.source,
    ..._sources,
  }.toList()..sort();

  Future<void> _openFilterSheet() async {
    final result = await showAppTask<_BoardFilter>(
      context,
      builder: (_, actions) => _FilterSheet(
        initial: _BoardFilter(sort: _sort, sources: _sources),
        sources: _availableSources,
        actions: actions,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _sort = result.sort;
      _sources = result.sources;
    });
  }

  Future<void> _openPreview(String applicationId) async {
    final preview = GlobalKey<_PreviewSheetState>();
    final openDetail = await showAppTask<bool>(
      context,
      canDismiss: () => preview.currentState?.backFromStatus() ?? true,
      builder: (_, actions) => _PreviewSheet(
        key: preview,
        store: widget.store,
        applicationId: applicationId,
        onClose: actions.dismiss,
        onDetail: () => actions.complete(true),
      ),
    );
    if (openDetail == true && mounted) {
      await widget.navigation.openDetail(applicationId);
    }
  }

  void _resetSearch() {
    _searchController.clear();
    setState(() {
      _statusFilter = null;
      _sources = const {};
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final all = widget.store.applications;
      final counts = widget.store.distribution();
      final visible = _visible(all);
      return AppContentWidth(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 880;
            // A selected record never escapes the active search/filter results.
            final selected = desktop
                ? visible.where((app) => app.id == _previewId).firstOrNull ??
                      visible.firstOrNull
                : null;
            final pending =
                !widget.store.hasSnapshot &&
                widget.store.phase == StorePhase.loading;
            return Column(
              key: const ValueKey('S02'),
              children: [
                const SizedBox(height: AppSpacing.sm),
                _Header(
                  onAdd: widget.store.canAddApplication
                      ? widget.navigation.openAdd
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                          children: [
                            _SearchRow(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              onClear: () => setState(_searchController.clear),
                              onFilter: _openFilterSheet,
                              filterActive:
                                  _sources.isNotEmpty ||
                                  _sort != BoardSort.newest,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (!pending)
                              _StatusPills(
                                selected: _statusFilter,
                                total: all.length,
                                counts: counts,
                                onSelected: (status) =>
                                    setState(() => _statusFilter = status),
                              ),
                            if (pending)
                              const _BoardLoading()
                            else ...[
                              _SummaryCard(
                                total: all.length,
                                resultCount: visible.length,
                                counts: counts,
                                sort: _sort,
                                onSort: (sort) => setState(() => _sort = sort),
                              ),
                              if (_query.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: Text(
                                    '${visible.length} hasil untuk "$_query"',
                                    key: const ValueKey('board-result-count'),
                                    style: AppPalette.of(context).typography.label,
                                  ),
                                ),
                              if (!widget.store.hasSnapshot &&
                                  widget.store.phase == StorePhase.error)
                                Column(
                                  children: [
                                    Text(
                                      widget.store.failure?.issue.message ??
                                          RepositoryIssue.unexpected.message,
                                    ),
                                    AppButton(
                                      label: 'Muat ulang',
                                      onPressed: widget.store.refresh,
                                    ),
                                  ],
                                )
                              else if (all.isEmpty)
                                const EmptyState(message: 'Belum ada lamaran.')
                              else if (visible.isEmpty)
                                _NoMatch(onReset: _resetSearch)
                              else
                                Column(
                                  children: [
                                    for (var i = 0; i < visible.length; i++)
                                      KeyedSubtree(
                                        key:
                                            widget.savedApplicationId ==
                                                visible[i].id
                                            ? _savedRow
                                            : ValueKey(visible[i].id),
                                        child: _BoardApplicationCard(
                                          key: ValueKey(
                                            'application-${visible[i].id}',
                                          ),
                                          application: visible[i],
                                          agenda: _highlightAgenda(
                                            widget.store.agendasFor(
                                              visible[i].id,
                                            ),
                                            widget.store.referenceInstantUtc,
                                          ),
                                          first: i == 0,
                                          last: i == visible.length - 1,
                                          selected:
                                              selected?.id == visible[i].id,
                                          saved:
                                              widget.savedApplicationId ==
                                                  visible[i].id ||
                                              widget
                                                      .navigation
                                                      .updatedBoardApplicationId ==
                                                  visible[i].id,
                                          onTap: desktop
                                              ? () => setState(
                                                  () => _previewId =
                                                      visible[i].id,
                                                )
                                              : () =>
                                                    _openPreview(visible[i].id),
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                      ),
                      if (selected != null) ...[
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(
                          flex: 4,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppPalette.of(context).white,
                              border: Border.all(
                                color: AppPalette.of(context).border,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppRadius.card,
                              ),
                            ),
                            child: _PreviewSheet(
                              key: ValueKey(selected.id),
                              store: widget.store,
                              applicationId: selected.id,
                              onDetail: () =>
                                  widget.navigation.openDetail(selected.id),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

/// Whether [agenda] is at or after the reference instant (same day counts
/// only when its time has not passed yet).
bool _isUpcoming(Agenda agenda, DateTime now) =>
    !agenda.scheduledAt.isBefore(now);

/// Next agenda at/after [now]; otherwise the most recent past one.
/// [agendas] must be sorted ascending (JobTrailStore.agendasFor does this).
Agenda? _highlightAgenda(List<Agenda> agendas, DateTime now) {
  if (agendas.isEmpty) return null;
  for (final agenda in agendas) {
    if (_isUpcoming(agenda, now)) return agenda;
  }
  return agendas.last;
}

/// Keeps the Figma visual size while guaranteeing a 48x48 hit area, matching
/// the project's button theme minimum (JT-BUG-003).
class _HitArea extends StatelessWidget {
  const _HitArea({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: kMinInteractiveDimension,
        minHeight: kMinInteractiveDimension,
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );
}

DateTime _wib(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 7));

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

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')} ${_months[date.month - 1]} ${date.year}';

String _formatAgenda(Agenda agenda) {
  final civil = _wib(agenda.scheduledAt);
  final time =
      '${civil.hour.toString().padLeft(2, '0')}.${civil.minute.toString().padLeft(2, '0')}';
  return '${agenda.type.label} · ${civil.day} ${_months[civil.month - 1]}, '
      '$time WIB · ${agenda.locationOrLink}';
}

TextStyle _jakarta(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: AppTypography.bodyFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
);

/// Placeholder text color from Figma search field (not a GSM token).

class _Header extends StatelessWidget {
  const _Header({required this.onAdd});
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const _Logo(),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Board Lamaran', style: AppPalette.of(context).typography.section),
            const SizedBox(height: 2),
            Text(
              'Pantau status setiap lamaranmu',
              style: _jakarta(12, FontWeight.w400, AppPalette.of(context).gray),
            ),
          ],
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      if (MediaQuery.sizeOf(context).width >= AppLayout.tablet)
        AppButton(
          key: const ValueKey('board-add'),
          label: 'Tambah Lamaran',
          icon: Icons.add,
          onPressed: onAdd,
        )
      else
        Tooltip(
          message: onAdd == null
              ? 'Tambah lamaran belum tersedia'
              : 'Tambah Lamaran',
          child: Semantics(
            button: true,
            enabled: onAdd != null,
            label: 'Tambah Lamaran',
            onTap: onAdd,
            excludeSemantics: true,
            child: Material(
              color: onAdd == null
                  ? AppPalette.of(context).border
                  : AppPalette.of(context).primary,
              borderRadius: BorderRadius.circular(AppRadius.button),
              child: InkWell(
                key: const ValueKey('board-add'),
                borderRadius: BorderRadius.circular(AppRadius.button),
                onTap: onAdd,
                child: SizedBox(
                  width: kMinInteractiveDimension,
                  height: kMinInteractiveDimension,
                  child: Icon(
                    Icons.add,
                    color: onAdd == null
                        ? AppPalette.of(context).disabledText
                        : AppPalette.of(context).onPrimary,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Same official logo assets and composition as S01 Home.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'JobTrail',
    image: true,
    child: SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/home/logo-background.png'),
          ),
          Positioned(
            left: 20.3,
            top: 8.3,
            width: 6.4,
            height: 6.4,
            child: Image.asset('assets/home/logo-dot.png'),
          ),
          Positioned(
            left: 13,
            top: 16,
            width: 12,
            height: 17,
            child: Image.asset('assets/home/logo-letter.png'),
          ),
        ],
      ),
    ),
  );
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onFilter,
    required this.filterActive,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onFilter;
  final bool filterActive;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      borderSide: BorderSide(color: AppPalette.of(context).border),
    );
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('board-search'),
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: _jakarta(13, FontWeight.w400, AppPalette.of(context).navy),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppPalette.of(context).white,
              hintText: MediaQuery.sizeOf(context).width < 360
                  ? 'Cari lamaran'
                  : 'Cari perusahaan atau posisi...',
              hintStyle: _jakarta(
                13,
                FontWeight.w400,
                AppPalette.of(context).textSecondary,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 18,
                color: AppPalette.of(context).gray,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 39,
                minHeight: 44,
              ),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('board-search-clear'),
                      tooltip: 'Hapus pencarian',
                      onPressed: onClear,
                      icon: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppPalette.of(context).border,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: AppPalette.of(context).navy,
                        ),
                      ),
                    ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: BorderSide(color: AppPalette.of(context).primary),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Tooltip(
          message: 'Filter & Urutkan',
          child: Material(
            color: filterActive
                ? AppPalette.of(context).primaryLight
                : AppPalette.of(context).white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button),
              side: BorderSide(
                color: filterActive
                    ? AppPalette.of(context).primary
                    : AppPalette.of(context).border,
              ),
            ),
            child: InkWell(
              key: const ValueKey('board-filter'),
              borderRadius: BorderRadius.circular(AppRadius.button),
              onTap: onFilter,
              child: SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: Icon(
                  Icons.tune,
                  size: 20,
                  color: AppPalette.of(context).navy,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPills extends StatelessWidget {
  const _StatusPills({
    required this.selected,
    required this.total,
    required this.counts,
    required this.onSelected,
  });
  final RecruitmentStatus? selected;
  final int total;
  final Map<RecruitmentStatus, int> counts;
  final ValueChanged<RecruitmentStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final pills = <Widget>[
      _HitArea(
        key: const ValueKey('board-pill-all'),
        onTap: () => onSelected(null),
        child: _Pill(
          label: 'Semua',
          count: total,
          active: selected == null,
          onTap: () => onSelected(null),
        ),
      ),
      for (final status in RecruitmentStatus.values) ...[
        _HitArea(
          key: ValueKey('board-pill-${status.name}'),
          onTap: () => onSelected(status),
          child: _Pill(
            label: status.label,
            count: counts[status] ?? 0,
            active: selected == status,
            onTap: () => onSelected(status),
          ),
        ),
      ],
    ];
    if (MediaQuery.sizeOf(context).width >= AppLayout.desktop) {
      return Wrap(spacing: AppSpacing.xs, children: pills);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: AppSpacing.xs, children: pills),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = active
        ? AppPalette.of(context).onPrimary
        : AppPalette.of(context).textPrimary;
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active
            ? AppPalette.of(context).primary
            : AppPalette.of(context).white,
        shape: StadiumBorder(
          side: BorderSide(
            color: active
                ? AppPalette.of(context).primary
                : AppPalette.of(context).border,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: _jakarta(13, FontWeight.w700, foreground)),
                  const SizedBox(width: 6),
                  Opacity(
                    opacity: 0.8,
                    child: Text(
                      '$count',
                      style: _jakarta(13, FontWeight.w600, foreground),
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
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.total,
    required this.resultCount,
    required this.counts,
    required this.sort,
    required this.onSort,
  });

  final int total;
  final int resultCount;
  final Map<RecruitmentStatus, int> counts;
  final BoardSort sort;
  final ValueChanged<BoardSort> onSort;

  @override
  Widget build(BuildContext context) {
    final inProcess =
        (counts[RecruitmentStatus.screening] ?? 0) +
        (counts[RecruitmentStatus.test] ?? 0) +
        (counts[RecruitmentStatus.interview] ?? 0);
    final waiting = counts[RecruitmentStatus.applied] ?? 0;
    return Padding(
      key: const ValueKey('board-summary'),
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daftar lamaran',
                  style: AppPalette.of(context).typography.section,
                ),
                Text(
                  resultCount == total
                      ? '$total lamaran tercatat'
                      : '$resultCount dari $total lamaran',
                  style: AppPalette.of(context).typography.label,
                ),
                Text(
                  '$inProcess sedang diproses · $waiting menunggu respons',
                  style: AppPalette.of(context).typography.caption,
                ),
              ],
            ),
          ),
          PopupMenuButton<BoardSort>(
            key: const ValueKey('board-sort'),
            tooltip: 'Urutkan lamaran',
            initialValue: sort,
            onSelected: onSort,
            itemBuilder: (_) => [
              for (final option in BoardSort.values)
                PopupMenuItem(value: option, child: Text(option.label)),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(sort.label, style: AppPalette.of(context).typography.label),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardApplicationCard extends StatelessWidget {
  const _BoardApplicationCard({
    super.key,
    required this.application,
    required this.agenda,
    required this.first,
    required this.last,
    required this.selected,
    required this.saved,
    required this.onTap,
  });

  final Application application;
  final Agenda? agenda;
  final bool first;
  final bool last;
  final bool selected;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = const Radius.circular(AppRadius.card);
    final borderRadius = BorderRadius.vertical(
      top: first ? radius : Radius.zero,
      bottom: last ? radius : Radius.zero,
    );
    return ClipRRect(
      borderRadius: borderRadius,
      child: AppInteractiveSurface(
        radius: 0,
        selected: selected,
        onPressed: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: _AdaptiveCardRow(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    application.company,
                    style: AppPalette.of(context).typography.label.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.of(context).navy,
                    ),
                  ),
                  Text(
                    application.position,
                    style: AppPalette.of(context).typography.body
                        .copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${application.source} · ${_formatDate(application.appliedAt)}',
                    style: AppPalette.of(context).typography.label
                        .copyWith(color: AppPalette.of(context).gray),
                  ),
                  if (agenda case final item?)
                    Text(
                      _formatAgenda(item),
                      style: AppPalette.of(context).typography.caption,
                    ),
                  if (saved)
                    Text(
                      'Baru diperbarui',
                      style: AppPalette.of(context).typography.label
                          .copyWith(color: AppPalette.of(context).primaryDark),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs, height: AppSpacing.xs),
            StatusChip(status: application.status, compact: true),
            Icon(
              Icons.chevron_right,
              color: AppPalette.of(context).gray,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoardLoading extends StatelessWidget {
  const _BoardLoading();

  @override
  Widget build(BuildContext context) => const AppSkeleton(
    label: 'Memuat daftar lamaran',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: AppSpacing.md),
        AppSkeletonShape(width: 180, height: 24),
        SizedBox(height: AppSpacing.md),
        AppSkeletonShape(height: 82),
        SizedBox(height: AppSpacing.xs),
        AppSkeletonShape(height: 82),
        SizedBox(height: AppSpacing.xs),
        AppSkeletonShape(height: 82),
      ],
    ),
  );
}

class _AdaptiveCardRow extends StatelessWidget {
  const _AdaptiveCardRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (MediaQuery.textScalerOf(context).scale(12) <= 16) {
        return Row(children: children);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final child in children)
            if (child is! Icon) child is Expanded ? child.child : child,
        ],
      );
    },
  );
}
