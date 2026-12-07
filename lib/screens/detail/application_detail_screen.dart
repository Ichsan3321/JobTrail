import 'package:flutter/material.dart';

import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_palette.dart';
import '../../core/routes/app_navigation.dart';
import '../../core/theme/app_layout.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/app_task_overlay.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../models/status_history.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import '../schedule/add_agenda_sheet.dart';
import '../documents/document_preview_sheet.dart';

class ApplicationDetailScreen extends StatefulWidget {
  const ApplicationDetailScreen({
    super.key,
    required this.store,
    required this.navigation,
    required this.applicationId,
  });

  final JobTrailStore store;
  final AppNavigation navigation;
  final String applicationId;

  @override
  State<ApplicationDetailScreen> createState() =>
      _ApplicationDetailScreenState();
}

class _ApplicationDetailScreenState extends State<ApplicationDetailScreen> {
  JobTrailStore get store => widget.store;
  String get applicationId => widget.applicationId;

  ModalRoute<dynamic>? _route;
  bool _actionInProgress = false;
  String? _confirmedDeletionId;
  ApplicationReceipt? _statusReceiptAwaitingSnapshot;
  RecruitmentStatus? _statusDraft;
  String? _deferredMessage;

  bool get _canMutate =>
      !store.isMutating &&
      !store.isRefreshing &&
      (store.phase == StorePhase.ready || store.phase == StorePhase.empty);

  // The protected navigator and store are replaced together on account change.
  bool _ownsSession(JobTrailStore actionStore) =>
      mounted && identical(store, actionStore);

  bool _ownsRoute(JobTrailStore actionStore, String id) =>
      _ownsSession(actionStore) &&
      applicationId == id &&
      _route?.isActive == true;

  bool get _isVisible => _route?.isCurrent == true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (!_isVisible ||
        (_deferredMessage == null && _confirmedDeletionId == null)) {
      return;
    }
    final actionStore = store;
    final id = applicationId;
    // Route changes are reported during build. Defer UI effects until the frame
    // ends and check ownership again in case the route changed meanwhile.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_ownsRoute(actionStore, id) || !_isVisible) return;
      if (_deferredMessage case final message?) _showMessage(message);
      _finishDeletion();
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_actionInProgress || !_canMutate) return;
    setState(() => _actionInProgress = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final application = store.applicationById(applicationId);
      return Scaffold(
        key: const ValueKey('S03'),
        body: SafeArea(
          child: Column(
            children: [
              ColoredBox(
                color: AppPalette.of(context).white,
                child: AppContentWidth(
                  child: _DetailHeader(
                    showEdit: application != null,
                    onEdit:
                        !_actionInProgress &&
                            store.canEditApplication(applicationId)
                        ? () => widget.navigation.openEdit(applicationId)
                        : null,
                  ),
                ),
              ),
              if (store.phase == StorePhase.error)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          store.failure?.issue.message ??
                              RepositoryIssue.unexpected.message,
                        ),
                      ),
                      TextButton(
                        onPressed: store.isRefreshing || _actionInProgress
                            ? null
                            : _refreshSnapshot,
                        child: const Text('Muat ulang'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: application != null
                    ? _buildDetails(context, application)
                    : store.phase == StorePhase.loading && !store.hasSnapshot
                    ? const _DetailLoading()
                    : store.phase == StorePhase.error && !store.hasSnapshot
                    ? const SizedBox.shrink()
                    : const EmptyState(
                        message: 'Lamaran tidak ditemukan. Silakan kembali.',
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: application == null
            ? null
            : _DetailActions(
                onChangeStatus: _actionInProgress || !_canMutate
                    ? null
                    : () => _runAction(() => _changeStatus(application)),
              ),
      );
    },
  );

  Future<void> _changeStatus(Application application) async {
    final actionStore = store;
    final id = application.id;
    final revision = actionStore.applicationRevision(id);
    final status = await showAppTask<RecruitmentStatus>(
      context,
      builder: (_, actions) => _StatusSheet(
        application: application,
        initialStatus: _statusDraft ?? application.status,
        actions: actions,
      ),
    );
    if (!_ownsRoute(actionStore, id) || !_isVisible) return;
    _statusDraft = null;
    if (status == null) return;

    const failureMessage = 'Status gagal diubah.';
    if (!_canSubmit(actionStore, id, revision, failureMessage)) return;
    try {
      if (revision == null) {
        actionStore.changeStatus(id, status);
        widget.navigation.markApplicationUpdated(id);
        return;
      }
      final result = await actionStore.changeStatusRemote(id, revision, status);
      if (!_ownsRoute(actionStore, result.receipt.id)) return;
      if (!result.snapshotCurrent) {
        _statusReceiptAwaitingSnapshot = result.receipt;
        await _refreshSnapshot();
      } else {
        widget.navigation.markApplicationUpdated(id);
      }
    } on RepositoryFailure catch (failure) {
      await _handleRemoteFailure(
        actionStore,
        id,
        failure,
        failureMessage,
        attemptedStatus: status,
      );
    } on ArgumentError {
      if (_ownsRoute(actionStore, id)) {
        _showMessage('$failureMessage ${RepositoryIssue.validation.message}');
      }
    } on StateError catch (error) {
      if (_ownsRoute(actionStore, id)) {
        _showMessage('$failureMessage ${error.message}');
      }
    }
  }

  Future<void> _deleteApplication(Application application) async {
    final actionStore = store;
    final id = application.id;
    final revision = actionStore.applicationRevision(id);
    final confirmed = await showAppTask<bool>(
      context,
      placement: AppTaskPlacement.taskConfirmation,
      dismissOnBackdrop: true,
      builder: (context, actions) => AppTaskLayout(
        key: const ValueKey('detail-delete-confirmation'),
        title: 'Hapus lamaran?',
        onDismiss: actions.dismiss,
        dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
        body: Text(
          'Lamaran ${application.company}, agenda, dan riwayat statusnya '
          'akan dihapus dari Board. Dokumen bersama tetap tersedia.',
        ),
        footer: Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppButton(
              kind: AppButtonKind.secondary,
              label: 'Batal',
              onPressed: () => actions.complete(false),
            ),
            AppButton(
              kind: AppButtonKind.destructive,
              label: 'Hapus Lamaran',
              onPressed: () => actions.complete(true),
            ),
          ],
        ),
      ),
    );
    if (!_ownsRoute(actionStore, id) || !_isVisible || confirmed != true) {
      return;
    }

    const failureMessage = 'Lamaran gagal dihapus.';
    if (!_canSubmit(actionStore, id, revision, failureMessage)) return;
    try {
      if (revision == null) {
        actionStore.deleteApplication(id);
        widget.navigation.showTab(AppTab.board);
        return;
      }
      final result = await actionStore.deleteApplicationRemote(id, revision);
      if (!_ownsRoute(actionStore, result.receipt)) return;
      _confirmedDeletionId = result.receipt;
      if (result.snapshotCurrent) {
        _finishDeletion();
      } else {
        await _refreshSnapshot();
      }
    } on RepositoryFailure catch (failure) {
      await _handleRemoteFailure(actionStore, id, failure, failureMessage);
    } on StateError catch (error) {
      if (_ownsRoute(actionStore, id)) {
        _showMessage('$failureMessage ${error.message}');
      }
    }
  }

  bool _canSubmit(
    JobTrailStore actionStore,
    String id,
    int? revision,
    String failureMessage,
  ) {
    if (actionStore.applicationById(id) == null ||
        (actionStore.isConnected && revision == null)) {
      _showMessage('$failureMessage ${RepositoryIssue.unavailable.message}');
      return false;
    }
    return true;
  }

  Future<void> _handleRemoteFailure(
    JobTrailStore actionStore,
    String id,
    RepositoryFailure failure,
    String failureMessage, {
    RecruitmentStatus? attemptedStatus,
  }) async {
    if (!_ownsRoute(actionStore, id) ||
        failure.issue == RepositoryIssue.authentication) {
      return;
    }
    if (failure.writeOutcomeUnknown) {
      _showMessage(
        'Hasil perubahan belum dapat dipastikan. Periksa data terbaru.',
      );
      // The store already attempted reconciliation before returning this failure.
      if (actionStore.phase == StorePhase.error) await _refreshSnapshot();
    } else if (failure.issue == RepositoryIssue.revisionConflict) {
      if (attemptedStatus != null) _statusDraft = attemptedStatus;
      final action = attemptedStatus == null
          ? 'menghapus lamaran'
          : 'memilih status ${attemptedStatus.label}';
      _showMessage(
        'Data lamaran telah berubah. Tinjau data terbaru sebelum $action.',
      );
    } else {
      _showMessage('$failureMessage ${failure.issue.message}');
    }
  }

  Future<void> _refreshSnapshot() async {
    final actionStore = store;
    final id = applicationId;
    if (!_ownsRoute(actionStore, id)) return;
    await actionStore.refresh();
    if (!_ownsRoute(actionStore, id)) return;
    if (actionStore.phase == StorePhase.error) {
      if (_statusReceiptAwaitingSnapshot?.id == id) {
        _showMessage(
          'Perubahan status diterima server. Data terbaru belum tersedia.',
        );
      } else if (_confirmedDeletionId == id) {
        _showMessage(
          'Penghapusan diterima server. Data terbaru belum tersedia.',
        );
      }
      return;
    }
    if (_statusReceiptAwaitingSnapshot?.id == id) {
      _statusReceiptAwaitingSnapshot = null;
      widget.navigation.markApplicationUpdated(id);
      _showMessage(
        'Perubahan status diterima server. Data telah dimuat ulang.',
      );
    }
    _finishDeletion();
  }

  void _finishDeletion() {
    if (!_isVisible || _confirmedDeletionId != applicationId || !_canMutate) {
      return;
    }
    _confirmedDeletionId = null;
    if (store.applicationById(applicationId) == null) {
      widget.navigation.showTab(AppTab.board);
    }
  }

  void _showMessage(String message) {
    if (!_isVisible) {
      _deferredMessage = message;
      return;
    }
    _deferredMessage = null;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildDetails(BuildContext context, Application application) {
    final agendas = store.agendasFor(applicationId);
    final upcomingAgenda = agendas
        .where(
          (agenda) => !agenda.scheduledAt.isBefore(store.referenceInstantUtc),
        )
        .firstOrNull;
    final identity = _ApplicationSummary(application: application);
    final agenda = _RelatedAgenda(
      agenda: upcomingAgenda ?? agendas.lastOrNull,
      upcoming: upcomingAgenda != null,
      onAdd:
          store.allowsLocalWrites &&
              agendaEligibleStatuses.contains(application.status)
          ? () => showAddAgendaSheet(
              context,
              store: store,
              initialApplicationId: applicationId,
            )
          : null,
      onOpen: () => widget.navigation.showTab(
        AppTab.schedule,
        applicationId: applicationId,
      ),
    );
    final timeline = _StatusTimeline(
      // Keep server event order, including events with equal timestamps.
      history: store.historyFor(applicationId),
      currentStatus: application.status,
    );
    final documents = _LinkedDocuments(application: application, store: store);
    final notes = _DetailCard(
      minHeight: 90,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(icon: Icons.notes_rounded, title: 'Catatan'),
          const SizedBox(height: AppSpacing.xs),
          Text(
            application.notes.trim().isEmpty
                ? 'Belum ada catatan.'
                : application.notes,
            style: AppPalette.of(context).typography.body
                .copyWith(color: AppPalette.of(context).gray),
          ),
        ],
      ),
    );
    final delete = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        key: const ValueKey('detail-delete'),
        style: TextButton.styleFrom(
          minimumSize: AppControl.target,
          foregroundColor: AppPalette.of(context).error,
        ),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Hapus Lamaran'),
        onPressed: _actionInProgress || !_canMutate
            ? null
            : () => _runAction(() => _deleteApplication(application)),
      ),
    );
    Widget sectionColumn(List<Widget> sections) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          sections[i],
        ],
      ],
    );
    return AppContentWidth(
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          key: const ValueKey('detail-scroll'),
          padding: const EdgeInsets.only(
            top: AppSpacing.xs,
            bottom: AppSpacing.lg,
          ),
          children: [
            if (constraints.maxWidth >= 880)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: sectionColumn([identity, timeline, notes, delete]),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(flex: 2, child: sectionColumn([agenda, documents])),
                ],
              )
            else
              sectionColumn([
                identity,
                agenda,
                timeline,
                documents,
                notes,
                delete,
              ]),
          ],
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({required this.showEdit, required this.onEdit});

  final bool showEdit;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          BackButton(style: _iconStyle(context)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Detail Lamaran',
              style: AppPalette.of(context).typography.section,
            ),
          ),
          if (showEdit) ...[
            const SizedBox(width: AppSpacing.xs),
            if (constraints.maxWidth >= 540 &&
                MediaQuery.textScalerOf(context).scale(14) <= 18)
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: const Text('Edit Lamaran'),
              )
            else
              IconButton.outlined(
                tooltip: 'Edit Lamaran',
                style: _iconStyle(context).copyWith(
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? Theme.of(context).disabledColor
                        : AppPalette.of(context).primary,
                  ),
                ),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
          ],
        ],
      ),
    ),
  );

  static ButtonStyle _iconStyle(BuildContext context) => IconButton.styleFrom(
    minimumSize: const Size(44, 44),
    iconSize: 20,
    backgroundColor: AppPalette.of(context).white,
    foregroundColor: AppPalette.of(context).navy,
    side: BorderSide(color: AppPalette.of(context).border),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
}

class _ApplicationSummary extends StatelessWidget {
  const _ApplicationSummary({required this.application});

  final Application application;

  @override
  Widget build(BuildContext context) {
    final status = _DottedStatusChip(
      chipKey: const ValueKey('detail-current-status'),
      status: application.status,
    );
    return _DetailCard(
      color: AppPalette.of(context).primaryLight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatAppliedDate(application.appliedAt),
                style: AppPalette.of(context).typography.label,
              ),
              status,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            application.company,
            key: const ValueKey('detail-company'),
            style: AppPalette.of(context).typography.heading,
          ),
          Text(application.position, style: AppPalette.of(context).typography.strong),
          Divider(height: 20, color: AppPalette.of(context).border),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackFields =
                  constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(14) > 18;
              final fieldWidth = stackFields
                  ? constraints.maxWidth
                  : (constraints.maxWidth - AppSpacing.sm) / 2;
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  _Metadata(
                    width: fieldWidth,
                    label: 'Sumber',
                    value: application.source,
                  ),
                  _Metadata(
                    width: fieldWidth,
                    label: 'Lokasi & tipe kerja',
                    value:
                        '${application.location} · ${application.workType.label}',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Gaji: ${_formatSalary(application.salary)}',
            style: AppPalette.of(context).typography.label
                .copyWith(fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  String _formatAppliedDate(DateTime date) {
    const months = [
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
    final day = date.day.toString().padLeft(2, '0');
    return '$day ${months[date.month - 1]} ${date.year}';
  }

  String _formatSalary(int? salary) {
    if (salary == null) return 'Belum dicatat';
    final digits = salary.toString();
    final amount = digits.replaceAllMapped(
      RegExp(r'(\d)(?=(?:\d{3})+$)'),
      (match) => '${match[1]}.',
    );
    return 'Rp$amount / bulan';
  }
}

class _LinkedDocuments extends StatelessWidget {
  const _LinkedDocuments({required this.application, required this.store});
  final Application application;
  final JobTrailStore store;

  @override
  Widget build(BuildContext context) => _DetailCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          icon: Icons.description_outlined,
          title: 'Dokumen dipakai',
        ),
        const SizedBox(height: AppSpacing.xs),
        if (application.documentIds.isEmpty)
          Text('Belum dicatat', style: AppPalette.of(context).typography.caption),
        for (final id in application.documentIds)
          if (store.documentById(id) case final document?)
            TextButton.icon(
              key: ValueKey('detail-document-$id'),
              onPressed: () =>
                  showDocumentPreview(context, store: store, documentId: id),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: Text('${document.title} · ${document.version}'),
            )
          else
            const Text('Dokumen tidak tersedia'),
      ],
    ),
  );
}

class _DetailLoading extends StatelessWidget {
  const _DetailLoading();

  @override
  Widget build(BuildContext context) => AppContentWidth(
    child: ListView(
      children: [
        AppSkeleton(
          label: 'Memuat detail lamaran',
          child: Column(
            children: [
              for (final height in [170.0, 94.0, 144.0, 84.0])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppSkeletonShape(
                    height: height,
                    radius: AppRadius.card,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Metadata extends StatelessWidget {
  const _Metadata({
    required this.width,
    required this.label,
    required this.value,
  });

  final double width;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppPalette.of(context).typography.label
              .copyWith(fontWeight: FontWeight.w400),
        ),
        Text(
          value,
          style: AppPalette.of(context).typography.body
              .copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _RelatedAgenda extends StatelessWidget {
  const _RelatedAgenda({
    required this.agenda,
    required this.upcoming,
    required this.onOpen,
    this.onAdd,
  });

  final Agenda? agenda;
  final bool upcoming;
  final VoidCallback onOpen;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final item = agenda;
    final foreground = item == null
        ? AppPalette.of(context).gray
        : item.type == AgendaType.interview
        ? AppPalette.of(context).statusInk(RecruitmentStatus.interview)
        : AppPalette.of(context).statusInk(RecruitmentStatus.test);
    final background = item == null
        ? AppPalette.of(context).statusContainer(RecruitmentStatus.applied)
        : item.type == AgendaType.interview
        ? AppPalette.of(context).statusContainer(RecruitmentStatus.interview)
        : AppPalette.of(context).peachTint;

    return _DetailCard(
      color: background,
      onTap: item == null ? null : onOpen,
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, size: 20, color: foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item == null || upcoming
                      ? 'Agenda berikutnya'
                      : 'Agenda Terkait',
                  style: AppPalette.of(context).typography.label
                      .copyWith(color: foreground),
                ),
                if (item == null && onAdd != null)
                  TextButton(
                    onPressed: onAdd,
                    child: const Text('Tambah Agenda'),
                  ),
                Text(
                  item?.type.label ?? 'Belum ada agenda',
                  style: AppPalette.of(context).typography.body
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  item == null
                      ? 'Agenda tes atau wawancara akan tampil di sini.'
                      : '${AppDates.formatWib(item.scheduledAt)} · ${item.locationOrLink}',
                  style: AppPalette.of(context).typography.label
                      .copyWith(fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
          if (item != null) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(Icons.chevron_right_rounded, color: foreground),
          ],
        ],
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.history, required this.currentStatus});

  final List<StatusHistory> history;
  final RecruitmentStatus currentStatus;

  @override
  Widget build(BuildContext context) => _DetailCard(
    minHeight: 176,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          icon: Icons.history_rounded,
          title: 'Riwayat Status',
        ),
        const SizedBox(height: AppSpacing.xs),
        if (history.isEmpty)
          Text(
            'Belum ada riwayat status.',
            style: AppPalette.of(context).typography.label,
          ),
        for (final (index, entry) in history.indexed)
          _TimelineEntry(
            entry: entry,
            first: index == 0,
            last: index == history.length - 1,
            current:
                index == history.length - 1 && entry.status == currentStatus,
          ),
      ],
    ),
  );
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.entry,
    required this.first,
    required this.last,
    required this.current,
  });

  final StatusHistory entry;
  final bool first;
  final bool last;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final foreground = current
        ? AppPalette.of(context).statusInk(entry.status)
        : AppPalette.of(context).gray;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: first ? 13 : 0,
                  bottom: last ? null : 0,
                  height: last ? (first ? 0 : 13) : null,
                  width: 1,
                  child: ColoredBox(color: AppPalette.of(context).border),
                ),
                Positioned(
                  top: 9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: foreground,
                      border: Border.all(color: AppPalette.of(context).white),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 10),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text.rich(
                    TextSpan(
                      text: '${entry.status.label}\n',
                      style: AppPalette.of(context).typography.label.copyWith(
                        color: current
                            ? foreground
                            : AppPalette.of(context).navy,
                        fontWeight: FontWeight.w700,
                      ),
                      children: [
                        TextSpan(
                          text: AppDates.formatWib(entry.changedAt),
                          style: AppPalette.of(context).typography.label
                              .copyWith(fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
                  if (current)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppPalette.of(context)
                            .statusContainer(entry.status),
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Text(
                          'Saat ini',
                          style: AppPalette.of(context).typography.label
                              .copyWith(color: foreground),
                        ),
                      ),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppPalette.of(context).primary),
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: Text(
          title,
          style: AppPalette.of(context).typography.body
              .copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.child,
    this.color,
    this.onTap,
    this.minHeight = 0,
  });

  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Material(
      color: color ?? AppPalette.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppPalette.of(context).border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    ),
  );
}

class _DottedStatusChip extends StatelessWidget {
  const _DottedStatusChip({required this.status, this.chipKey});

  final RecruitmentStatus status;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppPalette.of(context).statusContainer(status),
      borderRadius: BorderRadius.circular(AppRadius.chip),
    ),
    child: Stack(
      alignment: Alignment.centerLeft,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 7),
          child: StatusChip(key: chipKey, status: status),
        ),
        Positioned(
          left: 9,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppPalette.of(context).statusInk(status),
              shape: BoxShape.circle,
            ),
            child: const SizedBox.square(dimension: 5),
          ),
        ),
      ],
    ),
  );
}

class _DetailActions extends StatelessWidget {
  const _DetailActions({required this.onChangeStatus});

  final VoidCallback? onChangeStatus;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppPalette.of(context).white,
      border: Border(top: BorderSide(color: AppPalette.of(context).border)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppContentWidth(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox(
                  width: MediaQuery.sizeOf(context).width < AppLayout.tablet
                      ? double.infinity
                      : 240,
                  child: AppButton(
                    onPressed: onChangeStatus,
                    icon: Icons.expand_more_rounded,
                    label: 'Ubah Status',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StatusSheet extends StatefulWidget {
  const _StatusSheet({
    required this.application,
    required this.initialStatus,
    required this.actions,
  });

  final Application application;
  final RecruitmentStatus initialStatus;
  final AppTaskActions<RecruitmentStatus> actions;

  @override
  State<_StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends State<_StatusSheet> {
  late RecruitmentStatus _selected = widget.initialStatus;

  static const _descriptions = {
    RecruitmentStatus.applied: 'Sudah dikirim, belum ada respons',
    RecruitmentStatus.screening: 'Berkas ditinjau recruiter',
    RecruitmentStatus.test: 'Tes psikotes atau tes teknis',
    RecruitmentStatus.interview: 'Wawancara HR atau user',
    RecruitmentStatus.offering: 'Menerima penawaran kerja',
    RecruitmentStatus.rejected: 'Tidak lolos di tahap mana pun',
  };

  @override
  Widget build(BuildContext context) => AppTaskLayout(
    key: const ValueKey('detail-status-task'),
    title: 'Ubah Status Lamaran',
    onDismiss: widget.actions.dismiss,
    dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.application.company,
          style: AppPalette.of(context).typography.label,
        ),
        const SizedBox(height: AppSpacing.sm),
        RadioGroup<RecruitmentStatus>(
          groupValue: _selected,
          onChanged: (status) {
            if (status != null) setState(() => _selected = status);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final status in RecruitmentStatus.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Material(
                    clipBehavior: Clip.antiAlias,
                    color: status == _selected
                        ? AppPalette.of(context).primaryLight
                        : AppPalette.of(context).white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                      side: BorderSide(
                        color: status == _selected
                            ? AppPalette.of(context).primary
                            : AppPalette.of(context).border,
                      ),
                    ),
                    child: RadioListTile<RecruitmentStatus>(
                      key: ValueKey('status-option-${status.name}'),
                      value: status,
                      minTileHeight: 48,
                      minVerticalPadding: 6,
                      horizontalTitleGap: AppSpacing.xs,
                      controlAffinity: ListTileControlAffinity.trailing,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      title: LayoutBuilder(
                        builder: (context, constraints) {
                          final badge = _DottedStatusChip(status: status);
                          final description = Text(
                            _descriptions[status]!,
                            style: AppPalette.of(context).typography.label
                                .copyWith(fontWeight: FontWeight.w400),
                          );
                          if (constraints.maxWidth < 175 ||
                              MediaQuery.textScalerOf(context).scale(12) > 16) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [badge, description],
                            );
                          }
                          return Row(
                            children: [
                              badge,
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(child: description),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              Text(
                'Rejected bisa dipilih dari tahap mana pun. '
                'Offering menandai tawaran kerja.',
                style: AppPalette.of(context).typography.label,
              ),
            ],
          ),
        ),
      ],
    ),
    footer: AppButton(
      label: 'Simpan Status',
      onPressed: () => widget.actions.complete(_selected),
    ),
  );
}
