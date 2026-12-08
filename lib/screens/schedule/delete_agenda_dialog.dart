import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_layout.dart';
import '../../widgets/app_task_overlay.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';
import 'agenda_action_gate.dart';
import 'schedule_format.dart';

/// W13-024 "Hapus agenda" confirmation. Returns true once the agenda is
/// deleted (mock) or the server confirmed the delete (backend).
///
/// [expectedRevision] must be read with `store.agendaRevision(id)` by the
/// caller *before* this dialog is shown; it is sent unchanged and never
/// replaced by a newer snapshot revision. A newer revision is only captured
/// when the user opens a new delete intent.
Future<bool> showDeleteAgendaDialog(
  BuildContext context, {
  required JobTrailStore store,
  required Agenda agenda,
  required int? expectedRevision,
}) async {
  final task = GlobalKey<_DeleteAgendaDialogState>();
  return await showAppTask<bool>(
        context,
        placement: AppTaskPlacement.taskConfirmation,
        canDismiss: () {
          task.currentState?._dismiss();
          return false;
        },
        builder: (_, _) => DeleteAgendaDialog(
          key: task,
          store: store,
          agenda: agenda,
          expectedRevision: expectedRevision,
        ),
      ) ??
      false;
}

enum _Stage {
  /// Waiting for the user's confirmation (or a safe retry).
  confirm,

  /// Outcome unknown and no fresh read yet: only "Muat ulang" (read-only).
  needsRead,

  /// Server confirmed the delete; the snapshot has not caught up.
  confirmedStale,

  /// JT002: the agenda changed after the dialog opened. Nothing is deleted.
  conflict,

  /// The agenda (or its parent) is gone. Nothing to delete.
  gone,

  /// Backend actions are gated; nothing was sent.
  gated,
}

class DeleteAgendaDialog extends StatefulWidget {
  const DeleteAgendaDialog({
    super.key,
    required this.store,
    required this.agenda,
    required this.expectedRevision,
  });
  final JobTrailStore store;

  /// The agenda as it was when the intent opened.
  final Agenda agenda;
  final int? expectedRevision;

  @override
  State<DeleteAgendaDialog> createState() => _DeleteAgendaDialogState();
}

class _DeleteAgendaDialogState extends State<DeleteAgendaDialog> {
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

  _Stage _stage = _Stage.confirm;
  String? _message;
  bool _deleting = false;
  bool _reloading = false;

  /// Set once the dialog asked to close, so a second activation in the same
  /// frame cannot delete or pop again (it would pop the page underneath).
  bool _closing = false;
  bool _settled = false;

  JobTrailStore get store => widget.store;
  String get _id => widget.agenda.id;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (_stage == _Stage.confirm &&
        !_deleting &&
        !_closing &&
        _hasFreshRead &&
        store.agendaById(_id) == null) {
      _show(_Stage.gone, _goneText);
    }
  }

  static const _goneText = 'Agenda sudah tidak tersedia.';
  static const _gatedText =
      'Hapus agenda belum tersedia untuk data server. Tidak ada yang dikirim.';
  static const _conflictText =
      'Agenda telah diubah sejak dialog ini dibuka, jadi agenda tidak '
      'dihapus. Tinjau versi terbaru, lalu buka Hapus lagi bila tetap ingin '
      'menghapusnya.';
  static const _needsReadText =
      'Status penghapusan belum pasti dan data terbaru belum termuat. Ketuk '
      '"Muat ulang" untuk memeriksa; agenda tidak dihapus ulang otomatis.';
  static const _notDeletedText =
      'Agenda belum terhapus. Ketuk Hapus untuk mencoba lagi.';
  static const _confirmedStaleText =
      'Agenda sudah dihapus di server, tetapi data terbaru belum termuat. '
      'Ketuk "Muat ulang" untuk memperbarui jadwal.';

  void _close(bool deleted) {
    if (_closing || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    Navigator.of(context).pop(deleted);
  }

  void _show(_Stage stage, String? message) => setState(() {
    _stage = stage;
    _message = message;
  });

  Future<void> _confirm() async {
    if (_deleting ||
        _reloading ||
        _closing ||
        _stage != _Stage.confirm ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    if (store.allowsLocalWrites) {
      _deleteLocal();
      return;
    }
    final revision = widget.expectedRevision;
    if (!AgendaActionGate.remoteApproved || revision == null || revision <= 0) {
      _show(_Stage.gated, _gatedText);
      return;
    }
    if (!_hasFreshRead) return;
    // A successful read already shows it gone: nothing to send.
    if (store.agendaById(_id) == null) {
      _show(_Stage.gone, _goneText);
      return;
    }
    if (!AgendaActionGate.canChange(store, _id)) return;
    setState(() {
      _deleting = true;
      _message = null;
    });
    var readConfirmed = false;
    try {
      final result = await store.deleteAgendaRemote(_id, revision);
      if (!mounted) return;
      if (result.snapshotCurrent &&
          _hasFreshRead &&
          store.agendaById(_id) == null) {
        _settle();
        return;
      }
      // Committed: from here on recovery only reads, it never resends.
      _show(_Stage.confirmedStale, _confirmedStaleText);
      readConfirmed = true;
    } on RepositoryFailure catch (failure) {
      if (!mounted) return;
      _handleFailure(failure);
    } catch (_) {
      if (!mounted) return;
      _handleFailure(
        const RepositoryFailure(
          RepositoryIssue.unexpected,
          writeOutcomeUnknown: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
    if (readConfirmed && mounted) await _reload();
  }

  void _deleteLocal() {
    try {
      store.deleteAgenda(_id);
      _close(true);
    } on StateError {
      _show(_Stage.gone, _goneText);
    }
  }

  void _handleFailure(RepositoryFailure failure) {
    switch (failure.issue) {
      case RepositoryIssue.busy:
        // Nothing was sent; the same intent may be confirmed again.
        _show(_Stage.confirm, failure.issue.message);
      case RepositoryIssue.revisionConflict:
        // The store reconciled; the server kept the agenda.
        if (_hasFreshRead && store.agendaById(_id) == null) {
          _show(_Stage.gone, _goneText);
        } else {
          _show(_Stage.conflict, _conflictText);
        }
      case RepositoryIssue.unavailable:
        _show(_Stage.gone, _goneText);
      case _
          when failure.writeOutcomeUnknown ||
              failure.issue == RepositoryIssue.network:
        // The store re-reads only for an unknown outcome; a plain network
        // failure leaves the pre-delete snapshot, which proves nothing.
        if (failure.writeOutcomeUnknown &&
            _hasFreshRead &&
            !store.agendaMutationPending(_id)) {
          _reconcile();
        } else {
          _show(_Stage.needsRead, _needsReadText);
        }
      default:
        _show(_Stage.confirm, failure.issue.message);
    }
  }

  bool get _hasFreshRead => store.hasCurrentAgendaSnapshot;

  /// "Muat ulang": read-only. It never sends the delete again.
  Future<void> _reload() async {
    if (_deleting || _reloading || _closing || store.isMutating) return;
    setState(() => _reloading = true);
    try {
      await store.refresh();
    } finally {
      if (mounted) setState(() => _reloading = false);
    }
    if (!mounted) return;
    if (!_hasFreshRead) {
      _show(
        _stage,
        _stage == _Stage.confirmedStale
            ? _confirmedStaleText
            : store.failure?.issue.message ?? _needsReadText,
      );
      return;
    }
    _reconcile();
  }

  /// Decides from a fresh snapshot only.
  void _reconcile() {
    final current = store.agendaById(_id);
    if (current == null) {
      _settle();
      return;
    }
    if (_stage == _Stage.confirmedStale) return;
    if (store.agendaMutationPending(_id)) return;
    if (store.agendaRevision(_id) == widget.expectedRevision) {
      // The server still holds the revision we captured: not deleted, and a
      // retry with that same revision is safe (the server re-checks it).
      _show(_Stage.confirm, _notDeletedText);
    } else {
      _show(_Stage.conflict, _conflictText);
    }
  }

  void _settle() {
    _settled = true;
    _show(_Stage.confirmedStale, null);
    _close(true);
  }

  bool get _needsReconcileOnClose =>
      !_settled &&
      (_stage == _Stage.needsRead || _stage == _Stage.confirmedStale);

  void _dismiss() {
    if (_deleting || _reloading) return;
    if (_needsReconcileOnClose && !store.isRefreshing) store.refresh();
    _close(_settled);
  }

  String _describe(Agenda agenda) {
    final company = store.applicationById(agenda.applicationId)?.company;
    final when =
        '${ScheduleFormat.shortDayMonth(AppDates.wibDate(agenda.scheduledAt))}'
        ', ${ScheduleFormat.timeWib(agenda.scheduledAt)} WIB';
    return [agenda.type.label, ?company, when].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final danger = RecruitmentStatus.rejected.foreground;
    final busy = _deleting || _reloading;
    final server = _stage == _Stage.conflict ? store.agendaById(_id) : null;
    return AppTaskLayout(
      key: const ValueKey('agenda-delete-dialog'),
      title: 'Hapus agenda ini?',
      onDismiss: _dismiss,
      dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_describe(widget.agenda)} akan dihapus dari jadwal. '
            'Lamaran terkait tidak ikut terhapus.',
            style: _text(14, color: _palette.gray),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _banner(_message!),
          ],
          if (server != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Versi terbaru: ${_describe(server)} · '
              '${server.locationOrLink}',
              key: const ValueKey('agenda-delete-server-version'),
              style: _text(12, weight: FontWeight.w600),
            ),
          ],
        ],
      ),
      footer: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          TextButton(
            key: const ValueKey('agenda-delete-cancel'),
            onPressed: busy ? null : _dismiss,
            child: Text(_stage == _Stage.confirm ? 'Batal' : 'Tutup'),
          ),
          if (_needsReconcileOnClose)
            ListenableBuilder(
              listenable: store,
              builder: (context, _) => TextButton(
                key: const ValueKey('agenda-delete-reload'),
                onPressed: busy || store.isRefreshing || store.isMutating
                    ? null
                    : _reload,
                child: Text(_reloading ? 'Memuat ulang…' : 'Muat ulang'),
              ),
            )
          else if (_stage == _Stage.confirm)
            ListenableBuilder(
              listenable: store,
              builder: (context, _) => TextButton(
                key: const ValueKey('agenda-delete-confirm'),
                onPressed:
                    busy ||
                        (!store.allowsLocalWrites &&
                            (!AgendaActionGate.canChange(store, _id) ||
                                (widget.expectedRevision ?? 0) <= 0))
                    ? null
                    : _confirm,
                style: TextButton.styleFrom(foregroundColor: danger),
                child: Text(_deleting ? 'Menghapus…' : 'Hapus'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _banner(String message) {
    final info = _stage == _Stage.confirmedStale;
    final foreground = info
        ? _palette.primaryDark
        : RecruitmentStatus.rejected.foreground;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('agenda-delete-message'),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: info
              ? _palette.primaryLight
              : RecruitmentStatus.rejected.background,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Text(
          message,
          style: _text(12, color: foreground, weight: FontWeight.w600),
        ),
      ),
    );
  }
}
