part of 'board_screen.dart';

/// Applied filter state returned by the Filter & Urutkan sheet.
class _BoardFilter {
  const _BoardFilter({required this.sort, required this.sources});
  final BoardSort sort;
  final Set<String> sources;
}

/// Figma 173:3304 Sheet/Filter & Urutkan. Changes apply only on Terapkan.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initial,
    required this.sources,
    required this.actions,
  });
  final _BoardFilter initial;
  final List<String> sources;
  final AppTaskActions<_BoardFilter> actions;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late BoardSort _sort = widget.initial.sort;
  late Set<String> _sources = {...widget.initial.sources};

  void _toggleSource(String source) => setState(() {
    if (!_sources.remove(source)) _sources.add(source);
  });

  @override
  Widget build(BuildContext context) => AppTaskLayout(
    title: 'Filter & Urutkan',
    onDismiss: widget.actions.dismiss,
    dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Urutkan berdasarkan',
              style: _jakarta(13, FontWeight.w700, AppPalette.of(context).navy),
            ),
            for (final option in BoardSort.values) ...[
              const SizedBox(height: AppSpacing.xs),
              _SortOption(
                key: ValueKey('board-sheet-sort-${option.name}'),
                label: option.sheetLabel,
                selected: option == _sort,
                onTap: () => setState(() => _sort = option),
              ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sumber lowongan',
              style: _jakarta(13, FontWeight.w700, AppPalette.of(context).navy),
            ),
            const SizedBox(height: 10),
            if (widget.sources.isEmpty)
              Text(
                'Belum ada sumber lowongan tercatat.',
                style: _jakarta(
                  12,
                  FontWeight.w400,
                  AppPalette.of(context).gray,
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final source in widget.sources)
                    _HitArea(
                      key: ValueKey('board-sheet-source-$source'),
                      onTap: () => _toggleSource(source),
                      child: _SourceChip(
                        label: source,
                        selected: _sources.contains(source),
                        onTap: () => _toggleSource(source),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    ),
    footer: Row(
      children: [
        Expanded(
          child: AppButton(
            key: const ValueKey('board-sheet-reset'),
            label: 'Reset',
            kind: AppButtonKind.secondary,
            onPressed: () => setState(() {
              _sort = BoardSort.newest;
              _sources = {};
            }),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 2,
          child: AppButton(
            key: const ValueKey('board-sheet-apply'),
            label: 'Terapkan Filter',
            onPressed: () => widget.actions.complete(
              _BoardFilter(sort: _sort, sources: Set.unmodifiable(_sources)),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SortOption extends StatelessWidget {
  const _SortOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: Material(
      color: selected
          ? AppPalette.of(context).primaryLight
          : AppPalette.of(context).white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: BorderSide(
          color: selected
              ? AppPalette.of(context).primary
              : AppPalette.of(context).border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: _jakarta(
                    14,
                    FontWeight.w600,
                    AppPalette.of(context).navy,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 20,
                color: selected
                    ? AppPalette.of(context).primary
                    : AppPalette.of(context).border,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected
          ? AppPalette.of(context).primaryLight
          : AppPalette.of(context).white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? AppPalette.of(context).primary
              : AppPalette.of(context).border,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: _jakarta(
              13,
              FontWeight.w600,
              selected
                  ? AppPalette.of(context).primaryDark
                  : AppPalette.of(context).navy,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Figma 173:3582 Sheet/Pratinjau Lamaran. Pops `true` for Buka Detail.
class _PreviewSheet extends StatefulWidget {
  const _PreviewSheet({
    super.key,
    required this.store,
    required this.applicationId,
    required this.onDetail,
    this.onClose,
  });
  final JobTrailStore store;
  final String applicationId;
  final VoidCallback? onClose;
  final VoidCallback onDetail;

  @override
  State<_PreviewSheet> createState() => _PreviewSheetState();
}

class _PreviewSheetState extends State<_PreviewSheet> {
  String? _error;

  /// Last status-write failure, kept so its message can be recomputed once a
  /// retry brings the snapshot back to `ready`.
  RepositoryFailure? _failure;

  /// A status write was committed, but the snapshot did not reconcile yet.
  /// The notice text is derived from the store in [build] so it follows the
  /// refresh as it loads, fails, or succeeds.
  bool _committedAwaitingReload = false;

  /// True from opening the status picker until the write settles; blocks a
  /// second intent before the store's own `isMutating` flag is raised.
  bool _statusIntentOpen = false;

  JobTrailStore get _store => widget.store;

  /// Status writes are allowed locally (mock) or through the backend store.
  bool get _canChangeStatus => _store.allowsLocalWrites || _store.isConnected;

  /// Backend snapshot is current enough to base a revisioned write on.
  bool get _snapshotTrusted =>
      !_store.isConnected ||
      (_store.hasSnapshot && _store.phase == StorePhase.ready);

  /// Any reason the status action must not start (or dispatch) right now.
  bool get _storeBlocksStatus =>
      _store.isMutating || _store.isRefreshing || !_snapshotTrusted;

  bool get _statusBlocked => _statusIntentOpen || _storeBlocksStatus;

  Completer<RecruitmentStatus?>? _statusChoice;
  RecruitmentStatus? _initialStatus;

  bool backFromStatus() {
    if (_statusChoice == null) return true;
    _finishStatusChoice(null);
    return false;
  }

  void _finishStatusChoice(RecruitmentStatus? status) {
    final choice = _statusChoice;
    if (choice == null) return;
    setState(() => _statusChoice = null);
    choice.complete(status);
  }

  @override
  void dispose() {
    _statusChoice?.complete(null);
    super.dispose();
  }

  Future<RecruitmentStatus?> _pickStatus(RecruitmentStatus current) {
    if (widget.onClose == null) {
      return showAppTask<RecruitmentStatus>(
        context,
        builder: (_, actions) => _StatusPickerSheet(
          current: current,
          onDismiss: actions.dismiss,
          onSelected: actions.complete,
        ),
      );
    }
    final choice = Completer<RecruitmentStatus?>();
    setState(() {
      _statusChoice = choice;
      _initialStatus = current;
    });
    return choice.future;
  }

  Future<void> _changeStatus(Application app) async {
    if (_statusBlocked) return;
    // W13-011: capture the revision the user is looking at when the intent
    // opens; never swap in a newer one silently.
    final revision = _store.applicationRevision(app.id);
    final current = app.status;
    setState(() {
      _statusIntentOpen = true;
      _error = null;
      _failure = null;
      _committedAwaitingReload = false;
    });
    try {
      final status = await _pickStatus(current);
      // Route ownership: the preview must still be the active route (no
      // logout, account switch, or other route on top) before dispatching.
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      // Same status: nothing to write, so no duplicate history event.
      if (status == null || status == current) return;
      // The store may have gone stale, failed, or started another mutation
      // while the picker was open.
      if (_storeBlocksStatus) {
        setState(
          () => _error =
              'Data sedang dimuat atau belum terbaru. '
              'Coba lagi setelah data termuat.',
        );
        return;
      }
      if (_store.isConnected) {
        await _changeStatusRemote(app.id, revision, status);
      } else {
        _changeStatusLocal(app.id, status);
      }
    } finally {
      if (mounted) setState(() => _statusIntentOpen = false);
    }
  }

  void _changeStatusLocal(String id, RecruitmentStatus status) {
    try {
      _store.changeStatus(id, status);
    } on ArgumentError catch (error) {
      setState(() => _error = '${error.message}');
    } on StateError catch (error) {
      setState(() => _error = error.message);
    }
  }

  Future<void> _changeStatusRemote(
    String id,
    int? revision,
    RecruitmentStatus status,
  ) async {
    if (revision == null) {
      setState(() => _error = RepositoryIssue.unavailable.message);
      return;
    }
    try {
      final result = await _store.changeStatusRemote(id, revision, status);
      if (!mounted) return;
      if (!result.snapshotCurrent) {
        // Committed on the server, but the reconciling read failed: reload
        // (never write again) and let the notice follow the refresh.
        setState(() => _committedAwaitingReload = true);
        await _reload();
      }
    } on RepositoryFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = failure;
        _error = _statusFailureMessage(failure);
      });
    }
  }

  /// Refresh the snapshot; clears the committed notice once it is current.
  Future<void> _reload() async {
    await _store.refresh();
    if (!mounted) return;
    if (_store.phase == StorePhase.ready) {
      setState(() {
        _committedAwaitingReload = false;
        // The snapshot is current now: drop the "could not load" wording and
        // recompute the failure message against the reconciled data.
        final failure = _failure;
        if (failure != null) _error = _statusFailureMessage(failure);
      });
    }
  }

  /// Only claim the sheet shows the server's latest data when the store's
  /// reconciliation actually succeeded.
  String _statusFailureMessage(RepositoryFailure failure) {
    final reconciled = _store.phase == StorePhase.ready;
    if (failure.writeOutcomeUnknown) {
      return reconciled
          ? 'Perubahan status belum dapat dipastikan tersimpan. '
                'Periksa status terbaru di atas sebelum mencoba lagi.'
          : 'Perubahan status belum dapat dipastikan tersimpan dan data '
                'terbaru belum berhasil dimuat. Muat ulang sebelum mencoba lagi.';
    }
    if (failure.issue == RepositoryIssue.revisionConflict) {
      return reconciled
          ? '${failure.issue.message} '
                'Status di atas adalah versi terbaru dari server.'
          : 'Data telah berubah, tetapi versi terbaru belum berhasil dimuat. '
                'Muat ulang sebelum mencoba lagi.';
    }
    return failure.issue.message;
  }

  /// Notice for committed-but-unreconciled writes and for a stale snapshot.
  /// Returns null when nothing needs to be said.
  ({String text, bool canRetry})? get _reloadNotice {
    if (!_store.isConnected) return null;
    if (_store.isRefreshing) {
      return (
        text: _committedAwaitingReload
            ? 'Status tersimpan di server. Memuat ulang data…'
            : 'Memuat ulang data…',
        canRetry: false,
      );
    }
    if (_store.phase != StorePhase.error) return null;
    return (
      text: _committedAwaitingReload
          ? 'Status tersimpan di server, tetapi data belum termuat.'
          : 'Data belum terbaru. Muat ulang sebelum mengubah status.',
      canRetry: true,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      if (_statusChoice != null) {
        return _StatusPickerSheet(
          current: _initialStatus!,
          onDismiss: () => _finishStatusChoice(null),
          onSelected: _finishStatusChoice,
        );
      }
      final app = widget.store.applicationById(widget.applicationId);
      if (app == null) {
        return _PreviewLayout(
          onClose: widget.onClose,
          children: const [Text('Lamaran tidak ditemukan.')],
        );
      }
      final documents = [
        for (final id in app.documentIds)
          if (widget.store.documentById(id) case final doc?) doc.title,
      ];
      final now = widget.store.referenceInstantUtc;
      final agenda = _highlightAgenda(widget.store.agendasFor(app.id), now);
      final upcoming = agenda != null && _isUpcoming(agenda, now);
      return _PreviewLayout(
        onClose: widget.onClose,
        identity: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusChip(status: app.status, compact: true),
            const SizedBox(height: AppSpacing.sm),
            Text(
              app.company,
              key: const ValueKey('board-preview-company'),
              style: AppPalette.of(context).typography.section,
            ),
            Text(app.position, style: AppPalette.of(context).typography.body),
          ],
        ),
        footer: Row(
          children: [
            if (_canChangeStatus)
              Expanded(
                child: AppButton(
                  key: const ValueKey('board-preview-status'),
                  label: 'Ubah Status',
                  kind: AppButtonKind.secondary,
                  loadingLabel: _store.isMutating ? 'Menyimpan…' : null,
                  onPressed: _statusBlocked ? null : () => _changeStatus(app),
                ),
              ),
            if (_canChangeStatus) const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                key: const ValueKey('board-preview-detail'),
                label: 'Buka Detail',
                onPressed: widget.onDetail,
              ),
            ),
          ],
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppPalette.of(context).background,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoItem(
                      label: 'Tanggal melamar',
                      value: _formatDate(app.appliedAt),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _InfoItem(label: 'Sumber', value: app.source),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoItem(
                      label: 'Lokasi & tipe kerja',
                      value: '${app.location} · ${app.workType.label}',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _InfoItem(
                      label: 'Dokumen dipakai',
                      value: documents.isEmpty ? '-' : documents.join(', '),
                      accent: documents.isNotEmpty,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (agenda != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppPalette.of(context)
                    .statusContainer(RecruitmentStatus.interview),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 20,
                    color: AppPalette.of(context)
                        .statusInk(RecruitmentStatus.interview),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          upcoming ? 'Agenda berikutnya' : 'Agenda terakhir',
                          style: _jakarta(
                            11,
                            FontWeight.w700,
                            AppPalette.of(context)
                                .statusInk(RecruitmentStatus.interview),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatAgenda(agenda),
                          style: _jakarta(
                            13,
                            FontWeight.w700,
                            AppPalette.of(context).navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Catatan',
                style: _jakarta(
                  13,
                  FontWeight.w700,
                  AppPalette.of(context).navy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                app.notes.trim().isEmpty ? 'Belum ada catatan.' : app.notes,
                style: _jakarta(
                  13,
                  FontWeight.w400,
                  AppPalette.of(context).gray,
                ),
              ),
            ],
          ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                key: const ValueKey('board-preview-error'),
                style: _jakarta(
                  12,
                  FontWeight.w600,
                  AppPalette.of(context).statusInk(RecruitmentStatus.rejected),
                ),
              ),
            ),
          if (_reloadNotice case final notice?)
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      notice.text,
                      key: const ValueKey('board-preview-notice'),
                      style: _jakarta(
                        12,
                        FontWeight.w600,
                        AppPalette.of(context).gray,
                      ),
                    ),
                  ),
                ),
                if (notice.canRetry)
                  TextButton(
                    key: const ValueKey('board-preview-retry'),
                    onPressed: _reload,
                    child: const Text('Coba lagi'),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.label,
    required this.value,
    this.accent = false,
  });
  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: _jakarta(11, FontWeight.w400, AppPalette.of(context).gray),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: _jakarta(
            13,
            FontWeight.w700,
            accent
                ? AppPalette.of(context).primaryDark
                : AppPalette.of(context).navy,
          ),
        ),
      ],
    ),
  );
}

/// Status picker for the preview's Ubah Status. No S02 Figma frame exists for
/// this step; it reuses the sheet chrome and shared status colors.
class _PreviewLayout extends StatelessWidget {
  const _PreviewLayout({
    required this.onClose,
    required this.children,
    this.identity,
    this.footer,
  });
  final VoidCallback? onClose;
  final Widget? identity;
  final Widget? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final contents = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?identity,
        for (final child in children) ...[
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ],
    );
    if (onClose case final close?) {
      return AppTaskLayout(
        key: const ValueKey('board-preview'),
        title: 'Pratinjau Lamaran',
        onDismiss: close,
        dragHandle: true,
        body: contents,
        footer: footer,
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pratinjau Lamaran',
            style: AppPalette.of(context).typography.label
                .copyWith(color: AppPalette.of(context).gray),
          ),
          const SizedBox(height: AppSpacing.md),
          contents,
          if (footer case final actions?) ...[
            const SizedBox(height: AppSpacing.md),
            actions,
          ],
        ],
      ),
    );
  }
}

class _StatusPickerSheet extends StatelessWidget {
  const _StatusPickerSheet({
    required this.current,
    required this.onDismiss,
    required this.onSelected,
  });
  final RecruitmentStatus current;
  final VoidCallback onDismiss;
  final ValueChanged<RecruitmentStatus> onSelected;

  @override
  Widget build(BuildContext context) => AppTaskLayout(
    title: 'Ubah Status',
    onDismiss: onDismiss,
    dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final status in RecruitmentStatus.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _SortOption(
              key: ValueKey('board-status-${status.name}'),
              label: status.label,
              selected: status == current,
              onTap: () => onSelected(status),
            ),
          ),
      ],
    ),
  );
}

/// Figma 173:3813 Pencarian Kosong.
class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.onReset});
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('board-no-match'),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppPalette.of(context).border, width: 1.5),
    ),
    child: Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppPalette.of(context).primaryLight,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.search,
            size: 22,
            color: AppPalette.of(context).primary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tidak ada lamaran yang cocok',
          textAlign: TextAlign.center,
          style: _jakarta(15, FontWeight.w800, AppPalette.of(context).navy),
        ),
        const SizedBox(height: 4),
        Text(
          'Coba kata kunci lain atau ubah filter status.',
          textAlign: TextAlign.center,
          style: _jakarta(12, FontWeight.w400, AppPalette.of(context).gray),
        ),
        const SizedBox(height: AppSpacing.md),
        IntrinsicWidth(
          child: AppButton(
            key: const ValueKey('board-reset-search'),
            label: 'Reset Pencarian',
            onPressed: onReset,
          ),
        ),
      ],
    ),
  );
}
