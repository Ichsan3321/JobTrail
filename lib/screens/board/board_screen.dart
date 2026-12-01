import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/company_mark.dart';
import '../../widgets/destination_header.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/routes/app_navigation.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';

part 'board_sheets.dart';

/// S02 Application Board (Figma node 173:1792, PIC Hanif).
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

  @override
  void didUpdateWidget(covariant BoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final savedId = widget.savedApplicationId;
    if (savedId == null || savedId == oldWidget.savedApplicationId) return;
    final saved = widget.store.applicationById(savedId);
    if (saved == null) return;

    if (!_matchesSearch(saved, _query.toLowerCase())) _searchController.clear();
    if (!_matchesStatus(saved)) _statusFilter = null;
    if (!_matchesSource(saved)) _sources = {..._sources, saved.source};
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
    final result = await showModalBottomSheet<_BoardFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(
        initial: _BoardFilter(sort: _sort, sources: _sources),
        sources: _availableSources,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _sort = result.sort;
      _sources = result.sources;
    });
  }

  Future<void> _openPreview(String applicationId) async {
    final openDetail = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _PreviewSheet(store: widget.store, applicationId: applicationId),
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
      return ListView(
        key: const ValueKey('S02'),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, AppSpacing.xl),
        children: [
          _Header(
            onAdd: widget.store.canAddApplication
                ? widget.navigation.openAdd
                : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          _SearchRow(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            onClear: () => setState(_searchController.clear),
            onFilter: _openFilterSheet,
            filterActive: _sources.isNotEmpty || _sort != BoardSort.newest,
          ),
          const SizedBox(height: 6),
          _StatusPills(
            selected: _statusFilter,
            total: all.length,
            counts: counts,
            onSelected: (status) => setState(() => _statusFilter = status),
          ),
          const SizedBox(height: 8),
          _SummaryCard(
            total: all.length,
            counts: counts,
            sort: _sort,
            onSort: (sort) => setState(() => _sort = sort),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_query.isNotEmpty) ...[
            Text(
              '${visible.length} hasil untuk "$_query"',
              key: const ValueKey('board-result-count'),
              style: _jakarta(12, FontWeight.w400, AppColors.gray),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (all.isEmpty)
            const EmptyState(message: 'Belum ada lamaran.')
          else if (visible.isEmpty)
            _NoMatch(onReset: _resetSearch)
          else
            for (final (index, app) in visible.indexed)
              _BoardApplicationCard(
                key: ValueKey('application-${app.id}'),
                application: app,
                first: index == 0,
                last: index == visible.length - 1,
                agenda: _highlightAgenda(
                  widget.store.agendasFor(app.id),
                  widget.store.referenceInstantUtc,
                ),
                onTap: () => _openPreview(app.id),
              ),
        ],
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

/// Distribution bar/legend colors per Figma 173:1869. Test/Psikotes uses a
/// distinct orange in the bar only, so it is distinguishable from Screening.
Color _barColor(RecruitmentStatus status) => status == RecruitmentStatus.test
    ? const Color(0xFFC2410C)
    : status.foreground;

class _Header extends StatelessWidget {
  const _Header({required this.onAdd});
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => DestinationHeader(
    title: 'Board Lamaran',
    subtitle: 'Pencarian dan status seleksi',
    action: Tooltip(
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
          color: onAdd == null ? AppColors.border : AppColors.primary,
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
                color: onAdd == null ? AppColors.gray : AppColors.white,
                size: 22,
              ),
            ),
          ),
        ),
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
      borderSide: const BorderSide(color: AppColors.controlOutline),
    );
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('board-search'),
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: _jakarta(13, FontWeight.w400, AppColors.navy),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppColors.white,
              hintText: 'Cari perusahaan atau posisi...',
              hintStyle: AppTypography.body.copyWith(color: AppColors.muted),
              prefixIcon: const Icon(
                Icons.search,
                size: 18,
                color: AppColors.gray,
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
                        decoration: const BoxDecoration(
                          color: AppColors.border,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 14,
                          color: AppColors.navy,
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
                borderSide: const BorderSide(
                  color: AppColors.primaryDark,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Tooltip(
          message: 'Filter & Urutkan',
          child: Material(
            color: filterActive ? AppColors.primaryLight : AppColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button),
              side: BorderSide(
                color: filterActive ? AppColors.primary : AppColors.border,
              ),
            ),
            child: InkWell(
              key: const ValueKey('board-filter'),
              borderRadius: BorderRadius.circular(AppRadius.button),
              onTap: onFilter,
              child: const SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: Icon(Icons.tune, size: 20, color: AppColors.navy),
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          constraints.maxWidth <= 360 &&
          MediaQuery.textScalerOf(context).scale(12) <= 15;
      final stackCounts = compact && constraints.maxWidth <= 300;
      final filters = [
        _option(null, 'Semua', total, compact, stackCounts),
        for (final status in RecruitmentStatus.values)
          _option(
            status,
            status.label,
            counts[status] ?? 0,
            compact,
            stackCounts,
          ),
      ];
      if (!compact) return Wrap(spacing: 4, children: filters);
      return Column(
        children: [
          Row(
            children: [
              for (final (i, width) in [20, 20, 26, 34].indexed)
                Expanded(flex: width, child: filters[i]),
            ],
          ),
          Row(
            children: [
              for (final filter in filters.skip(4)) Expanded(child: filter),
            ],
          ),
        ],
      );
    },
  );

  Widget _option(
    RecruitmentStatus? status,
    String label,
    int count,
    bool compact,
    bool stackCount,
  ) => _HitArea(
    key: ValueKey('board-pill-${status?.name ?? 'all'}'),
    onTap: () => onSelected(status),
    child: _Pill(
      label: label,
      count: count,
      active: selected == status,
      onTap: () => onSelected(status),
      compact: compact,
      stackCount: stackCount,
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    required this.compact,
    required this.stackCount,
  });
  final String label;
  final int count;
  final bool active;
  final bool compact;
  final bool stackCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = active ? AppColors.primaryDark : AppColors.gray;
    final statusLabel = Text(
      label,
      textAlign: TextAlign.center,
      style: _jakarta(
        compact ? 11 : 12,
        active ? FontWeight.w700 : FontWeight.w600,
        foreground,
      ),
    );
    final statusCount = Text(
      '$count',
      style: AppTypography.caption.copyWith(
        color: foreground,
        fontSize: compact ? 11 : null,
      ),
    );
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active ? AppColors.primaryLight : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(
            color: active ? AppColors.primaryDark : AppColors.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.button),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 2 : 5,
                vertical: 6,
              ),
              child: stackCount
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [statusLabel, statusCount],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: statusLabel),
                        SizedBox(width: compact ? 2 : 4),
                        statusCount,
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
    required this.counts,
    required this.sort,
    required this.onSort,
  });
  final int total;
  final Map<RecruitmentStatus, int> counts;
  final BoardSort sort;
  final ValueChanged<BoardSort> onSort;

  int _count(RecruitmentStatus status) => counts[status] ?? 0;

  @override
  Widget build(BuildContext context) {
    // Definisi sementara (perlu konfirmasi Ziyaad): menunggu respons = Applied;
    // sedang diproses = Screening + Test/Psikotes + Interview.
    final inProcess =
        _count(RecruitmentStatus.screening) +
        _count(RecruitmentStatus.test) +
        _count(RecruitmentStatus.interview);
    final waiting = _count(RecruitmentStatus.applied);
    return Container(
      key: const ValueKey('board-summary'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        border: Border.all(color: AppColors.accentBorder),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$total lamaran tercatat',
                      key: const ValueKey('board-total'),
                      style: AppTypography.section,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$inProcess sedang diproses · $waiting menunggu respons',
                      style: _jakarta(12, FontWeight.w400, AppColors.gray),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              PopupMenuButton<BoardSort>(
                key: const ValueKey('board-sort'),
                tooltip: 'Urutkan',
                initialValue: sort,
                onSelected: onSort,
                itemBuilder: (_) => [
                  for (final option in BoardSort.values)
                    PopupMenuItem(value: option, child: Text(option.label)),
                ],
                child: SizedBox(
                  height: kMinInteractiveDimension,
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 36,
                        maxWidth: 120,
                      ),
                      padding: const EdgeInsets.only(left: 12, right: 10),
                      decoration: const ShapeDecoration(
                        color: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(
                            Radius.circular(AppRadius.button),
                          ),
                          side: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              sort.label,
                              overflow: TextOverflow.ellipsis,
                              style: _jakarta(
                                12,
                                FontWeight.w700,
                                AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down,
                            size: 14,
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            _DistributionBar(counts: counts, total: total),
          ],
        ],
      ),
    );
  }
}

class _DistributionBar extends StatelessWidget {
  const _DistributionBar({required this.counts, required this.total});
  final Map<RecruitmentStatus, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final segments = [
      for (final status in RecruitmentStatus.values)
        if ((counts[status] ?? 0) > 0) status,
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: Container(
        height: 7,
        color: AppColors.border,
        child: total == 0
            ? null
            : Row(
                children: [
                  for (var i = 0; i < segments.length; i++) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: counts[segments[i]]!,
                      child: ColoredBox(
                        color: _barColor(segments[i]),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _BoardApplicationCard extends StatelessWidget {
  const _BoardApplicationCard({
    super.key,
    required this.application,
    required this.agenda,
    required this.onTap,
    required this.first,
    required this.last,
  });
  final Application application;
  final Agenda? agenda;
  final VoidCallback onTap;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final company = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CompanyMark(application.company),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(application.company, style: AppTypography.section),
              Text(application.position, style: AppTypography.body),
            ],
          ),
        ),
      ],
    );
    final location = Text(
      '${application.location} · ${application.workType.label}',
      style: AppTypography.caption.copyWith(color: AppColors.gray),
    );
    final status = _CardStatusChip(status: application.status);
    final date = Text(
      _formatDate(application.appliedAt),
      style: AppTypography.caption.copyWith(color: AppColors.gray),
    );
    final radius = BorderRadius.vertical(
      top: first ? const Radius.circular(AppRadius.card) : Radius.zero,
      bottom: last ? const Radius.circular(AppRadius.card) : Radius.zero,
    );
    return Material(
      color: AppColors.white,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: last
                ? null
                : const Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= AppLayout.twoColumnWidth &&
                        MediaQuery.textScalerOf(context).scale(14) <= 21) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: company),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(flex: 3, child: location),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: status,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: date,
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        company,
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [status, location, date],
                        ),
                      ],
                    );
                  },
                ),
                if (agenda != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_outlined,
                        size: 16,
                        color: AppColors.primaryDark,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          _formatAgenda(agenda!),
                          style: AppTypography.label.copyWith(
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardStatusChip extends StatelessWidget {
  const _CardStatusChip({required this.status});
  final RecruitmentStatus status;

  @override
  Widget build(BuildContext context) =>
      StatusChip(status: status, showDot: true);
}
