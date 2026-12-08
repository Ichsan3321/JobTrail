import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_layout.dart';
import '../../widgets/app_task_overlay.dart';
import '../../data/jobtrail_repository.dart';
import '../../data/jobtrail_store.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';
import 'agenda_action_gate.dart';
import 'schedule_agenda_card.dart';
import 'schedule_format.dart';

/// Opens the S05 "Tambah Agenda Seleksi" sheet (Figma `334:4369`).
/// Returns the saved agenda ID, or null when cancelled. In backend mode the ID
/// can belong to a write the server confirmed while the snapshot is still
/// stale; the caller reveals it only once a later read contains it.
///
/// Only fields that exist on [Agenda] are shown. Figma's Nama agenda, waktu
/// selesai, Mode pelaksanaan and Pengingat are deferred until the shared model
/// gains them (decision on PR #4).
Future<String?> showAddAgendaSheet(
  BuildContext context, {
  required JobTrailStore store,
  DateTime? initialDate,
  String? initialApplicationId,
}) async => (await _showAgendaSheet(
  context,
  AddAgendaSheet(
    store: store,
    initialDate: initialDate,
    initialApplicationId: initialApplicationId,
  ),
))?.id;

/// A saved agenda. [revision] is the server receipt revision (null in mock
/// mode); the snapshot shows the saved version once its revision reaches it.
typedef AgendaSaved = ({String id, int? revision});

/// Opens the same sheet in edit mode (W13-024): prefilled from [agenda], the
/// ID never changes and the update is sent as `SaveMode.update` with
/// [expectedRevision]. The caller reads [expectedRevision] with
/// `store.agendaRevision(agenda.id)` when the user opens the intent; the sheet
/// replaces it only when the user explicitly resolves a revision conflict.
Future<AgendaSaved?> showEditAgendaSheet(
  BuildContext context, {
  required JobTrailStore store,
  required Agenda agenda,
  required int? expectedRevision,
}) => _showAgendaSheet(
  context,
  AddAgendaSheet(
    store: store,
    editing: agenda,
    expectedRevision: expectedRevision,
  ),
);

Future<AgendaSaved?> _showAgendaSheet(
  BuildContext context,
  AddAgendaSheet sheet,
) {
  final task = GlobalKey<_AddAgendaSheetState>();
  return showAppTask<AgendaSaved>(
    context,
    canDismiss: () {
      if (task.currentState case final state?) {
        unawaited(state._handlePop(false));
      }
      return false;
    },
    builder: (_, _) => AddAgendaSheet(
      key: task,
      store: sheet.store,
      initialDate: sheet.initialDate,
      initialApplicationId: sheet.initialApplicationId,
      editing: sheet.editing,
      expectedRevision: sheet.expectedRevision,
    ),
  );
}

/// Agenda can only be planned for applications in an active selection stage
/// (Figma helper text on "Lamaran terkait").
const agendaEligibleStatuses = {
  RecruitmentStatus.screening,
  RecruitmentStatus.test,
  RecruitmentStatus.interview,
};

bool canStartAgendaCreate(JobTrailStore store) =>
    store.allowsLocalWrites ||
    (store.isConnected &&
        store.hasSnapshot &&
        !store.isRefreshing &&
        !store.isMutating &&
        (store.phase == StorePhase.ready || store.phase == StorePhase.empty));

class AddAgendaSheet extends StatefulWidget {
  const AddAgendaSheet({
    super.key,
    required this.store,
    this.initialDate,
    this.initialApplicationId,
    this.editing,
    this.expectedRevision,
  });
  final JobTrailStore store;
  final DateTime? initialDate;
  final String? initialApplicationId;

  /// Agenda being edited (as read when the intent opened), or null for create.
  final Agenda? editing;

  /// Revision captured with [editing]; null in mock mode or before the
  /// revision migration (backend edit then stays gated).
  final int? expectedRevision;

  @override
  State<AddAgendaSheet> createState() => _AddAgendaSheetState();
}

class _AddAgendaSheetState extends State<AddAgendaSheet> {
  AppPalette get _palette => AppPalette.of(context);

  TextStyle _text(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
    String family = AppTypography.bodyFamily,
  }) => TextStyle(
    fontFamily: family,
    fontSize: size,
    color: color ?? _palette.textPrimary,
    fontWeight: weight,
  );

  final _formKey = GlobalKey<FormState>();
  final _dateFieldKey = GlobalKey<FormFieldState<void>>();
  final _location = TextEditingController();
  final _notes = TextEditingController();

  late final String? _initialAppId;
  // A prefill outside the supported range is ignored (JT-BUG-012).
  late final DateTime? _initialDate =
      widget.initialDate != null &&
          ScheduleFormat.isInRange(widget.initialDate!)
      ? widget.initialDate
      : null;
  late String? _appId;
  late DateTime? _date = _initialDate;
  AgendaType? _type;
  TimeOfDay? _time;
  bool _submitted = false;
  bool _showDiscard = false;
  bool _pickerOpen = false;
  String? _error;

  /// Create intent: one ID per payload, allocated on the first submit.
  String? _agendaId;

  /// Payload whose server outcome is unknown. While set, the form is locked
  /// and a retry resends this exact immutable agenda (same ID and payload).
  Agenda? _pending;

  /// True while the last reconciling read failed: whether [_pending] reached
  /// the server is unknown, so only a read ("Muat ulang") is offered until a
  /// fresh snapshot shows the ID (saved) or proves it absent (resend allowed).
  bool _needsReload = false;

  /// ID of a create the server confirmed (receipt received) that the current
  /// snapshot does not show yet. Recovery is read-only: it is never resent.
  String? _confirmedId;

  /// A fresh read no longer contains [_confirmedId]; nothing is resent.
  bool _confirmedGone = false;

  bool _saving = false;
  bool _reloading = false;

  /// Set once the sheet asked its route to close, so a second activation in
  /// the same frame (double submit) cannot save or pop again.
  bool _closing = false;

  // ---- Edit mode (W13-024) ----

  /// Version the edit draft is compared against: the agenda as read when the
  /// intent opened, replaced only by an explicit conflict resolution.
  late Agenda? _baseline = widget.editing;

  /// Revision sent as `expectedRevision`. Captured by the caller when the
  /// sheet opened; never refreshed silently from a newer snapshot.
  late int? _expectedRevision = widget.expectedRevision;

  /// Receipt revision of a confirmed update (snapshot shows it once reached).
  int? _confirmedRevision;

  /// JT002: the server holds a newer version. The draft is kept but locked
  /// until the user loads the server version or keeps the draft.
  bool _conflict = false;

  /// The agenda left the snapshot; nothing can be saved under its ID.
  bool _agendaGone = false;

  /// Rebuilds the dropdown (its value is only read on creation) when the
  /// draft is replaced by the server version.
  int _draftGeneration = 0;

  JobTrailStore get store => widget.store;
  Agenda? get _editing => widget.editing;
  bool get _isEdit => _editing != null;
  bool get _locked =>
      _saving ||
      _reloading ||
      _pending != null ||
      _confirmedId != null ||
      _conflict ||
      _agendaGone;

  bool get _hasFreshRead => store.hasCurrentAgendaSnapshot;

  /// A pending intent may be resent only after a successful read proved its
  /// ID absent; a store in error state has no such proof. An edit conflict
  /// can only be reviewed against a fresh read.
  bool get _mustReload =>
      _confirmedId != null ||
      (_pending != null && (_needsReload || store.phase == StorePhase.error)) ||
      (_conflict && !_hasFreshRead) ||
      (_isEdit && _pending != null);

  List<Application> get _eligible =>
      store.applications.where((a) => _isEligible(a.id)).toList()
        ..sort((a, b) => a.company.compareTo(b.company));

  bool _isEligible(String? id) {
    final app = id == null ? null : store.applicationById(id);
    return app != null &&
        (agendaEligibleStatuses.contains(app.status) ||
            (_isEdit && id == store.agendaById(_editing!.id)?.applicationId));
  }

  @override
  void initState() {
    super.initState();
    final editing = _editing;
    final requested = editing?.applicationId ?? widget.initialApplicationId;
    _initialAppId = _isEligible(requested) ? requested : null;
    _appId = _initialAppId;
    if (editing != null) _applyAgenda(editing);
    store.addListener(_onStore);
  }

  /// A new snapshot may drop the selected parent: clear only that choice
  /// and say why (never a write); every other draft field stays intact.
  /// While an intent pins the payload ([_locked]) its parent is kept; the
  /// intent's own reconciliation decides (see [_discardIntent]).
  void _onStore() {
    if (!mounted) return;
    setState(() {
      if (_isEdit &&
          !_locked &&
          (store.allowsLocalWrites || _hasFreshRead) &&
          store.agendaById(_editing!.id) == null) {
        _agendaGone = true;
        _error = _agendaMissing;
      }
      if (!_locked && _appId != null && !_isEligible(_appId)) {
        _appId = null;
        _error = _parentMissing;
      }
    });
  }

  static TimeOfDay _timeOf(Agenda agenda) {
    final civil = agenda.scheduledAt.toUtc().add(const Duration(hours: 7));
    return TimeOfDay(hour: civil.hour, minute: civil.minute);
  }

  /// Fills the form from [agenda] (its WIB civil date and start time).
  void _applyAgenda(Agenda agenda) {
    _appId = _eligible.any((a) => a.id == agenda.applicationId)
        ? agenda.applicationId
        : null;
    _type = agenda.type;
    _date = AppDates.wibDate(agenda.scheduledAt);
    _time = _timeOf(agenda);
    _location.text = agenda.locationOrLink;
    _notes.text = agenda.notes;
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _dirty {
    final base = _baseline;
    if (base == null) {
      return _appId != _initialAppId ||
          _type != null ||
          _date != _initialDate ||
          _time != null ||
          _location.text.trim().isNotEmpty ||
          _notes.text.trim().isNotEmpty;
    }
    return _appId != base.applicationId ||
        _type != base.type ||
        _date != AppDates.wibDate(base.scheduledAt) ||
        _time != _timeOf(base) ||
        _location.text.trim() != base.locationOrLink ||
        _notes.text.trim() != base.notes;
  }

  /// Pops this sheet once, only while it is still the current route.
  void _close([AgendaSaved? result]) {
    if (_closing || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    Navigator.of(context).pop(result);
  }

  Future<void> _handlePop(bool didPop) async {
    if (didPop || _saving || _closing || _pickerOpen) return;
    if (_showDiscard) {
      setState(() => _showDiscard = false);
      return;
    }
    if (_confirmedId == null && !_agendaGone && _dirty) {
      setState(() => _showDiscard = true);
      return;
    }
    _finishDismissal();
  }

  void _finishDismissal() {
    if (!mounted ||
        _saving ||
        _closing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final confirmed = _confirmedId;
    // A closed uncertain or confirmed task reconciles through a read only.
    if ((_pending != null || confirmed != null) && !store.isRefreshing) {
      unawaited(store.refresh());
    }
    _close(
      confirmed == null ? null : (id: confirmed, revision: _confirmedRevision),
    );
  }

  Widget _discardStep() => AppTaskLayout(
    key: const ValueKey('agenda-discard-dialog'),
    title: _isEdit ? 'Buang perubahan?' : 'Buang agenda ini?',
    onDismiss: () => setState(() => _showDiscard = false),
    body: Text(
      _pending != null
          ? 'Status penyimpanan agenda ini belum pasti. Jika ditutup, '
                'periksa daftar jadwal setelah data dimuat ulang.'
          : _isEdit
          ? 'Perubahan pada agenda ini belum disimpan dan akan hilang.'
          : 'Data yang sudah diisi belum disimpan dan akan hilang.',
      style: _palette.typography.body,
    ),
    footer: Wrap(
      alignment: WrapAlignment.end,
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        TextButton(
          key: const ValueKey('agenda-discard-keep'),
          onPressed: () => setState(() => _showDiscard = false),
          child: const Text('Lanjut mengisi'),
        ),
        TextButton(
          key: const ValueKey('agenda-discard-confirm'),
          onPressed: _finishDismissal,
          style: TextButton.styleFrom(foregroundColor: _palette.error),
          child: const Text('Buang'),
        ),
      ],
    ),
  );

  // Native pickers retain calendar keyboard input and time-entry validation.
  // Hide this task surface while the picker owns focus and keep the same
  // scrim and mounted draft under its transparent route.
  Future<T?> _openPicker<T>(Future<T?> Function() show) async {
    if (_locked || _pickerOpen) return null;
    setState(() => _pickerOpen = true);
    try {
      return await show();
    } finally {
      if (mounted) setState(() => _pickerOpen = false);
    }
  }

  void _revalidate() {
    if (_submitted) {
      _formKey.currentState?.validate();
    } else if (_date != null && _appId != null) {
      // Date-vs-appliedAt conflict is shown as soon as both are known.
      _dateFieldKey.currentState?.validate();
    }
  }

  void _setApp(String? id) {
    setState(() {
      _appId = id;
      _error = null;
    });
    _revalidate();
  }

  Future<void> _pickDate() async {
    // Always clamped so showDatePicker's initialDate assertion cannot fire.
    final initial = ScheduleFormat.clampToRange(_date ?? store.referenceDate);
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final picked = await _openPicker(
      () => showDatePicker(
        context: context,
        barrierColor: Colors.transparent,
        initialDate: local(initial),
        firstDate: local(ScheduleFormat.firstDate),
        lastDate: local(ScheduleFormat.lastDate),
        helpText: 'Pilih tanggal agenda',
        cancelText: 'Batal',
        confirmText: 'Pilih',
        fieldLabelText: 'Tanggal',
        fieldHintText: 'dd/mm/yyyy',
        errorFormatText: 'Format tanggal tidak valid',
        errorInvalidText: 'Tanggal di luar rentang',
      ),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _date = AppDates.date(picked.year, picked.month, picked.day);
      _error = null;
    });
    _revalidate();
  }

  Future<void> _pickTime() async {
    final picked = await _openPicker(
      () => showTimePicker(
        context: context,
        barrierColor: Colors.transparent,
        initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
        initialEntryMode: TimePickerEntryMode.input,
        helpText: 'Jam mulai (WIB)',
        cancelText: 'Batal',
        confirmText: 'Pilih',
        hourLabelText: 'Jam',
        minuteLabelText: 'Menit',
        errorInvalidText: 'Masukkan jam yang valid',
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _time = picked;
      _error = null;
    });
    _revalidate();
  }

  String? _validateDate() {
    final date = _date;
    if (date == null) return 'Tanggal wajib diisi';
    if (!ScheduleFormat.isInRange(date)) {
      return 'Tanggal harus antara '
          '${ScheduleFormat.dayMonthYear(ScheduleFormat.firstDate)} dan '
          '${ScheduleFormat.dayMonthYear(ScheduleFormat.lastDate)}';
    }
    final app = _appId == null ? null : store.applicationById(_appId!);
    if (app != null && date.isBefore(app.appliedAt)) {
      return 'Tanggal tidak boleh sebelum tanggal lamaran '
          '(${ScheduleFormat.dayMonthYear(app.appliedAt)})';
    }
    return null;
  }

  static const _parentMissing =
      'Lamaran terkait sudah tidak tersedia. Pilih lamaran lain.';
  static const _outcomeUnknown =
      'Status penyimpanan belum pasti. Ketuk "Kirim ulang" untuk mengirim '
      'agenda yang sama; agenda tidak akan tergandakan.';
  static const _reloadNeeded =
      'Status penyimpanan belum pasti dan data terbaru belum termuat. Ketuk '
      '"Muat ulang" untuk memeriksa apakah agenda sudah tersimpan.';
  static const _confirmedStale =
      'Agenda tersimpan di server, tetapi data terbaru belum termuat. Ketuk '
      '"Muat ulang" untuk menampilkannya.';
  static const _confirmedNotVisible =
      'Agenda tersimpan, tetapi belum terlihat di data terbaru. Agenda tidak '
      'dikirim ulang; ketuk "Muat ulang" untuk memeriksa lagi.';
  // JT004: the client ID is not this account's record (an identical retry on
  // an own row replays instead), so nothing was saved under this intent.
  static const _createConflict =
      'Agenda belum tersimpan. Ketuk Simpan untuk mencoba lagi.';

  // Edit (W13-024).
  static const _agendaMissing =
      'Agenda ini sudah tidak tersedia. Tutup lalu periksa daftar jadwal.';
  static const _editGated =
      'Ubah agenda belum tersedia untuk data server. Tidak ada yang dikirim.';
  static const _editReloadNeeded =
      'Status penyimpanan perubahan belum pasti dan data terbaru belum '
      'termuat. Ketuk "Muat ulang" untuk memeriksa; perubahan tidak dikirim '
      'ulang otomatis.';
  static const _editNotApplied =
      'Perubahan belum tersimpan di server. Periksa draft lalu ketuk Simpan '
      'Perubahan untuk mengirimnya lagi.';
  static const _editConfirmedStale =
      'Perubahan tersimpan di server, tetapi data terbaru belum termuat. '
      'Ketuk "Muat ulang" untuk menampilkannya.';
  static const _editConfirmedMissing =
      'Perubahan sempat tersimpan, tetapi agenda tidak ada pada data terbaru. '
      'Perubahan tidak dikirim ulang; periksa jadwal Anda.';
  static const _conflictText =
      'Agenda ini telah diubah di tempat lain sejak Anda membukanya, jadi '
      'perubahan Anda belum disimpan. Draft Anda tetap ada. Tinjau versi '
      'terbaru di bawah, lalu pilih salah satu.';
  static const _conflictNeedsRead =
      'Agenda ini telah diubah di tempat lain dan versi terbaru belum '
      'termuat. Draft Anda tetap ada. Ketuk "Muat ulang" untuk meninjaunya.';
  static const _keptDraft =
      'Draft Anda dipertahankan dan akan menggantikan versi terbaru saat '
      'Anda mengetuk Simpan Perubahan.';

  Future<void> _save() async {
    if (!(ModalRoute.of(context)?.isCurrent ?? false) ||
        _saving ||
        _reloading ||
        _closing ||
        _confirmedId != null ||
        _conflict ||
        _agendaGone) {
      return;
    }
    // An edit with an unknown outcome is decided by a read, never resent.
    if (_isEdit && _pending != null) return;
    var agenda = _pending;
    if (agenda == null) {
      setState(() => _submitted = true);
      if (!_formKey.currentState!.validate()) return;
      final time = _time!;
      final baseline = _baseline;
      final currentTime =
          baseline != null &&
              _date == AppDates.wibDate(baseline.scheduledAt) &&
              time == _timeOf(baseline)
          ? baseline.scheduledAt
          : ScheduleFormat.parseWib(_date!, time.hour, time.minute);
      agenda = Agenda(
        // Edit keeps the original ID; create allocates one per intent.
        id: _editing?.id ?? (_agendaId ??= store.nextAgendaId()),
        applicationId: _appId!,
        type: _type!,
        scheduledAt: currentTime,
        locationOrLink: _location.text.trim(),
        notes: _notes.text.trim(),
      );
    }
    if (_isEdit) {
      if (store.isConnected) {
        await _saveEditRemote(agenda);
      } else {
        _saveEditLocal(agenda);
      }
    } else if (store.isConnected) {
      await _saveRemote(agenda);
    } else {
      _saveLocal(agenda);
    }
  }

  /// Mock edit: in-memory, same ID. Upsert would resurrect an agenda that was
  /// deleted (or cascaded with its application) meanwhile, so check first.
  void _saveEditLocal(Agenda draft) {
    if (!store.allowsLocalWrites) {
      setState(() => _error = _editGated);
      return;
    }
    if (store.agendaById(draft.id) == null) {
      _markGone();
      return;
    }
    _saveLocal(draft);
  }

  /// Backend edit: `saveAgendaRemote(…, SaveMode.update)` with the revision
  /// captured when the intent opened. Gated by [AgendaActionGate].
  Future<void> _saveEditRemote(Agenda draft) async {
    final revision = _expectedRevision;
    if (!AgendaActionGate.remoteApproved || revision == null || revision <= 0) {
      setState(() => _error = _editGated);
      return;
    }
    if (!_hasFreshRead) return;
    if (store.agendaById(draft.id) == null) {
      _markGone();
      return;
    }
    if (!AgendaActionGate.canChange(store, draft.id)) return;
    if (!_isEligible(draft.applicationId)) {
      setState(() => _error = _parentMissing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    var reloadConfirmed = false;
    try {
      final result = await store.saveAgendaRemote(
        draft,
        SaveMode.update,
        expectedRevision: revision,
      );
      if (!mounted) return;
      _confirmedRevision = result.receipt.revision;
      _confirmedId = result.receipt.id;
      if (result.snapshotCurrent && _confirmedVisible(result.receipt.id)) {
        _finishSaved(result.receipt.id);
      } else {
        _error = _editConfirmedStale;
        reloadConfirmed = true;
      }
    } on RepositoryFailure catch (failure) {
      if (!mounted) return;
      _handleEditFailure(draft, failure);
    } catch (_) {
      if (!mounted) return;
      _handleEditFailure(
        draft,
        const RepositoryFailure(
          RepositoryIssue.unexpected,
          writeOutcomeUnknown: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (reloadConfirmed && mounted) await _reload();
  }

  void _handleEditFailure(Agenda draft, RepositoryFailure failure) {
    final gone = _hasFreshRead && store.agendaById(draft.id) == null;
    switch (failure.issue) {
      case RepositoryIssue.busy:
        // Nothing was sent; the draft and its revision stay as they are.
        setState(() => _error = failure.issue.message);
      case RepositoryIssue.revisionConflict:
        // The store reconciled before rethrowing; the server kept its row.
        gone ? _markGone() : setState(_enterConflict);
      case RepositoryIssue.unavailable:
        if (gone) {
          _markGone();
        } else if (_hasFreshRead &&
            store.applicationById(draft.applicationId) == null) {
          setState(() => _error = _parentMissing);
        } else {
          setState(() => _error = failure.issue.message);
        }
      case _
          when failure.writeOutcomeUnknown ||
              failure.issue == RepositoryIssue.network:
        // Lock the draft until a read decides. The store re-reads only for
        // an unknown outcome; a plain network failure proves nothing.
        _pending = draft;
        if (failure.writeOutcomeUnknown && _hasFreshRead) {
          _reconcileEdit();
        } else {
          setState(() {
            _needsReload = true;
            _error = _editReloadNeeded;
          });
        }
      default:
        setState(() => _error = failure.issue.message);
    }
  }

  void _enterConflict() {
    _conflict = true;
    _error = _hasFreshRead ? _conflictText : _conflictNeedsRead;
  }

  void _markGone() => setState(() {
    _agendaGone = true;
    _pending = null;
    _needsReload = false;
    _conflict = false;
    _error = _agendaMissing;
  });

  static bool _samePayload(Agenda a, Agenda b) =>
      a.applicationId == b.applicationId &&
      a.type == b.type &&
      a.scheduledAt.isAtSameMomentAs(b.scheduledAt) &&
      a.locationOrLink.trim() == b.locationOrLink.trim() &&
      a.notes == b.notes;

  /// Whether the snapshot already shows the confirmed save of [id]. For an
  /// edit the old version is in the snapshot too, so the revision decides.
  bool _confirmedVisible(String id) {
    final agenda = store.agendaById(id);
    final ready = _isEdit ? _hasFreshRead : canStartAgendaCreate(store);
    if (!ready ||
        agenda == null ||
        store.applicationById(agenda.applicationId) == null) {
      return false;
    }
    if (!_isEdit) return true;
    final min = _confirmedRevision ?? (_expectedRevision ?? 0) + 1;
    return (agenda.revision ?? 0) >= min;
  }

  /// Edit decisions after a read. Only a fresh snapshot decides anything.
  void _reconcileEdit() {
    if (!_hasFreshRead ||
        store.agendaMutationPending(_editing!.id) && _confirmedId == null) {
      setState(() {
        _needsReload = _pending != null;
        _error = _confirmedId != null
            ? _editConfirmedStale
            : _conflict
            ? _conflictNeedsRead
            : store.failure?.issue.message ?? _editReloadNeeded;
      });
      return;
    }
    final id = _editing!.id;
    final current = store.agendaById(id);
    final confirmed = _confirmedId;
    if (confirmed != null) {
      if (_confirmedVisible(confirmed)) {
        _finishSaved(confirmed);
      } else {
        setState(() {
          _confirmedGone = current == null;
          _error = current == null
              ? _editConfirmedMissing
              : _editConfirmedStale;
        });
      }
      return;
    }
    if (current == null) {
      _markGone();
      return;
    }
    final draft = _pending;
    if (draft != null) {
      if (store.agendaRevision(id) == _expectedRevision) {
        // The server still holds the captured revision: nothing applied. A
        // user-driven resend with that same revision is safe.
        setState(() {
          _pending = null;
          _needsReload = false;
          _error = _editNotApplied;
        });
      } else if (current.revision == (_expectedRevision ?? 0) + 1 &&
          _samePayload(current, draft)) {
        _confirmedRevision = current.revision;
        _finishSaved(id);
      } else {
        setState(() {
          _pending = null;
          _needsReload = false;
          _enterConflict();
        });
      }
      return;
    }
    if (_conflict) setState(_enterConflict);
  }

  /// Conflict choice 1: replace the draft with the server version and capture
  /// its revision (the user approved a new intent).
  void _useServerVersion() {
    if (!_hasFreshRead) return;
    final server = store.agendaById(_editing!.id);
    if (server == null) {
      _markGone();
      return;
    }
    setState(() {
      _baseline = server;
      _expectedRevision = store.agendaRevision(server.id);
      _applyAgenda(server);
      _conflict = false;
      _submitted = false;
      _error = null;
      _draftGeneration++;
    });
  }

  /// Conflict choice 2: keep the draft and capture the server revision, so
  /// the next explicit "Simpan Perubahan" replaces the newer version.
  void _keepDraft() {
    if (!_hasFreshRead) return;
    final server = store.agendaById(_editing!.id);
    if (server == null) {
      _markGone();
      return;
    }
    setState(() {
      _baseline = server;
      _expectedRevision = store.agendaRevision(server.id);
      _conflict = false;
      _error = _keptDraft;
    });
  }

  /// Mock mode: in-memory store, synchronous.
  void _saveLocal(Agenda agenda) {
    // A second activation in the same frame lands here after the first pop.
    if (_closing || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    try {
      store.saveAgenda(agenda);
      _close((id: agenda.id, revision: null));
    } on StateError {
      setState(() => _error = _parentMissing);
    } on ArgumentError catch (e) {
      setState(
        () => _error = 'Agenda tidak dapat disimpan. ${e.message ?? ''}'.trim(),
      );
    }
  }

  /// Backend mode: `saveAgendaRemote` with an explicit create, then the
  /// receipt. The same immutable [agenda] is resent while the outcome of an
  /// earlier attempt is unknown, so the server can replay it idempotently.
  Future<void> _saveRemote(Agenda agenda) async {
    if (!canStartAgendaCreate(store)) return;
    if (_pending != null) {
      // Resend only with proof of absence from a fresh snapshot.
      if (_mustReload) return;
      if (store.agendaById(agenda.id) != null) {
        _settleConfirmed(agenda.id);
        return;
      }
    }
    if (!_isEligible(agenda.applicationId)) {
      _discardIntent(_parentMissing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    var reloadConfirmed = false;
    try {
      final result = await store.saveAgendaRemote(agenda, SaveMode.create);
      if (!mounted) return;
      _pending = null;
      _needsReload = false;
      if (result.snapshotCurrent) {
        // A current snapshot does not guarantee it holds the receipt's ID.
        _settleConfirmed(result.receipt.id);
      } else {
        // Committed on the server: never resend it, only read again.
        _confirmedId = result.receipt.id;
        _error = _confirmedStale;
        reloadConfirmed = true;
      }
    } on RepositoryFailure catch (failure) {
      if (!mounted) return;
      _handleFailure(agenda, failure);
    } catch (_) {
      if (!mounted) return;
      _handleFailure(
        agenda,
        const RepositoryFailure(
          RepositoryIssue.unexpected,
          writeOutcomeUnknown: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    // One automatic read for a confirmed write; later reads are user-driven.
    if (reloadConfirmed && mounted) await _reload();
  }

  /// "Muat ulang": a read-only recovery. It refreshes the snapshot and never
  /// writes; the result decides whether the intent is saved or resendable.
  Future<void> _reload() async {
    if (_saving || _reloading || _closing) return;
    setState(() => _reloading = true);
    try {
      await store.refresh();
    } finally {
      if (mounted) setState(() => _reloading = false);
    }
    if (mounted) _reconcileIntent();
  }

  void _reconcileIntent() {
    if (_isEdit) {
      _reconcileEdit();
      return;
    }
    final id = _confirmedId ?? _pending?.id;
    if (id == null) return;
    if (!canStartAgendaCreate(store)) {
      setState(() {
        _needsReload = _pending != null;
        _confirmedGone = false;
        _error = _confirmedId != null
            ? _confirmedStale
            : store.failure?.issue.message ?? _reloadNeeded;
      });
      return;
    }
    if (_confirmedId != null || store.agendaById(id) != null) {
      _settleConfirmed(id);
    } else if (!_isEligible(_pending!.applicationId)) {
      // The intent is absent and its parent is no longer eligible. Keep the
      // draft fields and let the user choose a valid parent for a new intent.
      _discardIntent(_parentMissing);
    } else {
      // Proven absent by a fresh read: resending the same intent is safe.
      setState(() {
        _needsReload = false;
        _error = _outcomeUnknown;
      });
    }
  }

  void _handleFailure(Agenda agenda, RepositoryFailure failure) {
    // The store reconciled before rethrowing an ambiguous write; a committed
    // create is visible in the snapshot by its client ID.
    if (failure.writeOutcomeUnknown && canStartAgendaCreate(store)) {
      if (store.agendaById(agenda.id) != null) {
        _settleConfirmed(agenda.id);
        return;
      }
      if (!_isEligible(agenda.applicationId)) {
        _discardIntent(_parentMissing);
        return;
      }
    }
    switch (failure.issue) {
      case RepositoryIssue.busy:
        // Nothing was sent; keep the current intent as it is.
        setState(() => _error = failure.issue.message);
      case _
          when failure.writeOutcomeUnknown ||
              failure.issue == RepositoryIssue.network:
        // Retrying a create with the original ID and payload is safe, but
        // only after a successful read proved the ID absent.
        final failedRead =
            failure.writeOutcomeUnknown &&
            (store.phase == StorePhase.error || !store.hasSnapshot);
        setState(() {
          _pending = agenda;
          _needsReload = failedRead;
          _error = failedRead ? _reloadNeeded : _outcomeUnknown;
        });
      case RepositoryIssue.unavailable:
        _discardIntent(_parentMissing);
      case RepositoryIssue.createConflict:
        _discardIntent(_createConflict);
      default:
        _discardIntent(failure.issue.message);
    }
  }

  /// A definitive rejection: nothing was stored under this intent, so the
  /// user may edit and the next submit becomes a new intent with a new ID.
  void _discardIntent(String message) => setState(() {
    _pending = null;
    _needsReload = false;
    _agendaId = null;
    if (!_isEligible(_appId)) _appId = null;
    _error = message;
  });

  /// The agenda [id] is on the server (receipt, or found by a read). The
  /// sheet completes only when the current snapshot shows it under a parent
  /// that is visible too; otherwise it stays open in an explicit "saved but
  /// not visible yet" state whose only recovery is a read.
  void _settleConfirmed(String id) {
    if (_confirmedVisible(id)) {
      _finishSaved(id);
      return;
    }
    final readFailed = !canStartAgendaCreate(store);
    setState(() {
      _pending = null;
      _needsReload = false;
      _confirmedId = id;
      _confirmedGone = !readFailed;
      _error = readFailed ? _confirmedStale : _confirmedNotVisible;
    });
  }

  /// The agenda is on the server. The sheet only closes while it is the
  /// current route; otherwise closing it later returns the same ID. Saved
  /// feedback belongs to the schedule screen, which checks its own ownership.
  void _finishSaved(String id) {
    setState(() {
      _pending = null;
      _needsReload = false;
      _confirmedId = id;
      _error = null;
    });
    _close((id: id, revision: _confirmedRevision));
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < AppLayout.tablet;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Visibility(
          visible: !_showDiscard && !_pickerOpen,
          maintainState: true,
          // Keep the form layout offstage so selection and validation state
          // survive its replacement by confirmation or a native picker.
          child: Column(
            key: const ValueKey('add-agenda-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isMobile)
                ExcludeSemantics(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: AppSpacing.xs),
                      width: AppSpacing.xl,
                      height: AppRadius.line,
                      decoration: BoxDecoration(
                        color: _palette.border,
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  0,
                ),
                child: _header(),
              ),
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('add-agenda-scroll'),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _submitted
                        ? AutovalidateMode.always
                        : AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _applicationField(),
                        const SizedBox(height: 14),
                        _typeField(),
                        const SizedBox(height: 14),
                        _dateTimeRow(),
                        const SizedBox(height: 14),
                        _labelled(
                          'Tautan meeting / lokasi',
                          required: true,
                          TextFormField(
                            key: const ValueKey('agenda-location'),
                            controller: _location,
                            readOnly: _locked,
                            textInputAction: TextInputAction.next,
                            style: _text(14),
                            decoration: _decoration(
                              hint: 'Google Meet / alamat kantor',
                              prefix: Icons.link,
                            ),
                            validator: (value) => (value ?? '').trim().isEmpty
                                ? 'Tautan atau lokasi wajib diisi'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _labelled(
                          'Catatan',
                          TextFormField(
                            key: const ValueKey('agenda-notes'),
                            controller: _notes,
                            readOnly: _locked,
                            minLines: 2,
                            maxLines: 4,
                            style: _text(14),
                            decoration: _decoration(
                              hint: 'Opsional, mis. bawa portofolio',
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          _errorBanner(_error!),
                        ],
                        // Rebuilds on the store: a failed read shows recovery.
                        ListenableBuilder(
                          listenable: store,
                          builder: (context, _) => _showReload
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: _reloadButton(),
                                )
                              : _conflict && _hasFreshRead
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: _conflictReview(),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: _palette.border)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: _actions(),
                ),
              ),
            ],
          ),
        ),
        if (_showDiscard) _discardStep(),
      ],
    );
  }

  Widget _header() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                _isEdit ? 'Ubah Agenda Seleksi' : 'Tambah Agenda Seleksi',
                style: _text(
                  18,
                  weight: FontWeight.w700,
                  family: AppTypography.headingFamily,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Pilih lamaran untuk agenda tes atau wawancara.',
              style: _text(12, color: _palette.gray),
            ),
          ],
        ),
      ),
      IconButton(
        key: const ValueKey('agenda-close'),
        tooltip: 'Tutup',
        onPressed: _saving || _closing
            ? null
            : () => Navigator.maybePop(context),
        style: IconButton.styleFrom(
          backgroundColor: _palette.background,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(Icons.close, size: 20, color: _palette.navy),
      ),
    ],
  );

  InputDecoration _decoration({
    String? hint,
    IconData? prefix,
    IconData? suffix,
    String? errorText,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: _text(14, color: _palette.gray),
    errorText: errorText,
    errorMaxLines: 3,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    prefixIcon: prefix == null
        ? null
        : Icon(prefix, size: 18, color: _palette.gray),
    suffixIcon: suffix == null
        ? null
        : Icon(suffix, size: 18, color: _palette.navy),
    // Tighter than the default 48 px so picker values have room (393 px).
    suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      borderSide: BorderSide(color: _palette.primary, width: 1.5),
    ),
  );

  /// Visible label above the field; merged into the field's semantics node so
  /// screen readers announce "Tanggal, wajib" with the control.
  Widget _labelled(String label, Widget field, {bool required = false}) =>
      MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: required ? '$label, wajib' : label,
              excludeSemantics: true,
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (required)
                      TextSpan(
                        text: ' *',
                        style: TextStyle(
                          color: RecruitmentStatus.rejected.foreground,
                        ),
                      ),
                  ],
                ),
                style: _text(12, weight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            field,
          ],
        ),
      );

  Widget _applicationField() {
    final eligible = _eligible;
    // A pinned (locked) payload keeps showing its parent while it exists.
    final pinned = _locked && _appId != null && !_isEligible(_appId)
        ? store.applicationById(_appId!)
        : null;
    final options = [...eligible, ?pinned];
    // Never hand the dropdown a value its items lack (snapshot just changed).
    final value = options.any((a) => a.id == _appId) ? _appId : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _labelled(
          'Lamaran terkait',
          required: true,
          DropdownButtonFormField<String>(
            key: _draftGeneration == 0
                ? const ValueKey('agenda-application')
                : ValueKey('agenda-application-$_draftGeneration'),
            // A changed initialValue resets the field (didUpdateWidget), so a
            // parent cleared by a new snapshot is cleared in the form as well.
            initialValue: value,
            isExpanded: true,
            style: _text(14),
            icon: Icon(Icons.keyboard_arrow_down, color: _palette.navy),
            decoration: _decoration(
              hint: 'Pilih lamaran',
              prefix: Icons.work_outline,
            ),
            items: [
              for (final app in options)
                DropdownMenuItem(
                  value: app.id,
                  child: Text(
                    '${app.company} — ${app.position}',
                    overflow: TextOverflow.ellipsis,
                    style: _text(14),
                  ),
                ),
            ],
            onChanged: eligible.isEmpty || _locked ? null : _setApp,
            validator: (value) =>
                value == null ? 'Pilih lamaran terkait' : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          eligible.isEmpty
              ? 'Belum ada lamaran berstatus Screening, Test/Psikotes, atau '
                    'Interview. Ubah status lamaran terlebih dahulu.'
              : 'Hanya lamaran berstatus Screening, Test/Psikotes, atau '
                    'Interview yang dapat dipilih.',
          key: const ValueKey('agenda-application-helper'),
          style: _text(11, color: _palette.gray),
        ),
      ],
    );
  }

  Widget _typeField() => FormField<void>(
    validator: (_) => _type == null ? 'Pilih jenis agenda' : null,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Jenis agenda, wajib',
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              text: 'Jenis agenda',
              children: [
                TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: RecruitmentStatus.rejected.foreground,
                  ),
                ),
              ],
            ),
            style: _text(12, weight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, type) in AgendaType.values.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xs),
              Expanded(child: _typeOption(type)),
            ],
          ],
        ),
        if (field.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 14),
            child: Text(
              field.errorText!,
              style: _text(12, color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
  );

  Widget _typeOption(AgendaType type) {
    final selected = _type == type;
    final foreground = ScheduleAgendaCard.typeForeground(context, type);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: 'Jenis agenda ${type.label}',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? ScheduleAgendaCard.typeBackground(context, type)
            : _palette.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(
            color: selected ? foreground : _palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('agenda-type-${type.name}'),
          onTap: _locked
              ? null
              : () {
                  setState(() {
                    _type = type;
                    _error = null;
                  });
                  _revalidate();
                },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(Icons.circle, size: 6, color: foreground),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      type.label,
                      textAlign: TextAlign.center,
                      style: _text(
                        14,
                        color: selected ? foreground : _palette.gray,
                        weight: FontWeight.w700,
                      ),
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

  Widget _pickerField({
    required Key key,
    GlobalKey<FormFieldState<void>>? fieldKey,
    required String label,
    required String? value,
    String? semanticValue,
    required String placeholder,
    required IconData icon,
    required VoidCallback onTap,
    required FormFieldValidator<void> validator,
  }) => FormField<void>(
    key: fieldKey,
    validator: validator,
    builder: (field) => _labelled(
      label,
      required: true,
      Semantics(
        button: true,
        value: semanticValue ?? value ?? 'belum dipilih',
        child: InkWell(
          key: key,
          onTap: _locked ? null : onTap,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: InputDecorator(
            isEmpty: value == null,
            decoration: _decoration(
              hint: placeholder,
              suffix: icon,
              errorText: field.errorText,
            ),
            child: value == null
                ? null
                : Text(
                    value,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: _text(14),
                  ),
          ),
        ),
      ),
    ),
  );

  Widget _dateTimeRow() {
    final time = _time;
    final dateField = _pickerField(
      key: const ValueKey('agenda-date'),
      fieldKey: _dateFieldKey,
      label: 'Tanggal',
      value: _date == null
          ? null
          : ScheduleFormat.fieldDate(_date!, store.referenceDate),
      semanticValue: _date == null ? null : ScheduleFormat.longDate(_date!),
      placeholder: 'Pilih tanggal',
      icon: Icons.calendar_today_outlined,
      onTap: _pickDate,
      validator: (_) => _validateDate(),
    );
    final timeField = _pickerField(
      key: const ValueKey('agenda-time'),
      label: 'Jam mulai',
      value: time == null
          ? null
          : '${time.hour.toString().padLeft(2, '0')}.'
                '${time.minute.toString().padLeft(2, '0')} WIB',
      placeholder: 'Pilih jam',
      icon: Icons.schedule,
      onTap: _pickTime,
      validator: (_) => _time == null ? 'Jam mulai wajib diisi' : null,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
        final stacked = constraints.maxWidth < 330 || scale > 1.4;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [dateField, const SizedBox(height: 14), timeField],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: dateField),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: timeField),
          ],
        );
      },
    );
  }

  /// Read-only recovery is offered while a pending intent lacks proof of
  /// absence, or a confirmed write is not yet visible in the snapshot.
  bool get _showReload {
    final confirmed = _confirmedId;
    if (confirmed != null) {
      return (!_isEdit || !_confirmedGone) && !_confirmedVisible(confirmed);
    }
    return _mustReload;
  }

  /// JT002 review: the server version next to the kept draft, and two
  /// explicit choices. Neither sends anything.
  Widget _conflictReview() {
    final server = store.agendaById(_editing!.id);
    if (server == null) return const SizedBox.shrink();
    final app = store.applicationById(server.applicationId);
    final date = AppDates.wibDate(server.scheduledAt);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
    );
    return Column(
      key: const ValueKey('agenda-conflict'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('agenda-conflict-server'),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: _palette.background,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: _palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Versi terbaru di server',
                style: _text(12, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  server.type.label,
                  if (app != null) app.company,
                  '${ScheduleFormat.shortDayMonth(date)}, '
                      '${ScheduleFormat.timeWib(server.scheduledAt)} WIB',
                  server.locationOrLink,
                ].join(' · '),
                style: _text(12, color: _palette.gray),
              ),
              if (server.notes.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Catatan: ${server.notes}',
                  style: _text(12, color: _palette.gray),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('agenda-conflict-use-server'),
                onPressed: _useServerVersion,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: _palette.primaryDark,
                  side: BorderSide(color: _palette.border),
                  shape: shape,
                ),
                child: _actionLabel('Muat versi server', _palette.primaryDark),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('agenda-conflict-keep-draft'),
                onPressed: _keepDraft,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: _palette.navy,
                  side: BorderSide(color: _palette.border),
                  shape: shape,
                ),
                child: _actionLabel('Pakai draft saya', _palette.navy),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _reloadButton() => OutlinedButton.icon(
    key: const ValueKey('agenda-reload'),
    onPressed: _saving || _reloading || store.isRefreshing ? null : _reload,
    icon: _reloading
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.refresh, size: 18),
    label: Text(
      _reloading ? 'Memuat ulang…' : 'Muat ulang',
      style: _text(14, color: _palette.primaryDark, weight: FontWeight.w700),
    ),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(44, 44),
      foregroundColor: _palette.primaryDark,
      side: BorderSide(color: _palette.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
    ),
  );

  Widget _errorBanner(String message) {
    // A confirmed write is good news that is only waiting for a read.
    final info = _confirmedId != null;
    final foreground = info
        ? _palette.primaryDark
        : RecruitmentStatus.rejected.foreground;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey(
          !info
              ? 'agenda-error'
              : _confirmedGone
              ? 'agenda-saved-not-visible'
              : 'agenda-saved-stale',
        ),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: info
              ? _palette.primaryLight
              : RecruitmentStatus.rejected.background,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              info ? Icons.cloud_done_outlined : Icons.error_outline,
              size: 18,
              color: foreground,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                message,
                style: _text(12, color: foreground, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One-line label; scaleDown only kicks in as a last-resort guard (very
  /// narrow width or large text scale), never at 320+ px with scale 1.
  Widget _actionLabel(String text, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.center,
      style: _text(15, color: color, weight: FontWeight.w700),
    ),
  );

  Widget _actions() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
    );
    const padding = EdgeInsets.symmetric(horizontal: 12);
    return Row(
      children: [
        // Simpan gets the larger share (2:3) so its longer label fits.
        Expanded(
          flex: 2,
          child: OutlinedButton(
            key: const ValueKey('agenda-cancel'),
            onPressed: _saving || _closing
                ? null
                : () => Navigator.maybePop(context),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 48),
              padding: padding,
              foregroundColor: _palette.navy,
              side: BorderSide(color: _palette.border),
              shape: shape,
            ),
            child: _actionLabel(
              _confirmedId != null ? 'Tutup' : 'Batal',
              _palette.navy,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 3,
          // Rebuilds on store.isMutating so another write blocks a submit.
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => FilledButton(
              key: const ValueKey('agenda-save'),
              onPressed:
                  _eligible.isEmpty ||
                      _saving ||
                      _reloading ||
                      _closing ||
                      _confirmedId != null ||
                      _conflict ||
                      _agendaGone ||
                      _mustReload ||
                      !canStartAgendaCreate(store) ||
                      (_isEdit &&
                          store.isConnected &&
                          (!AgendaActionGate.canChange(store, _editing!.id) ||
                              (_expectedRevision ?? 0) <= 0))
                  ? null
                  : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size(44, 48),
                padding: padding,
                backgroundColor: _palette.primary,
                shape: shape,
              ),
              child: _saving
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _palette.gray,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: _actionLabel('Menyimpan…', _palette.gray),
                        ),
                      ],
                    )
                  : _actionLabel(
                      _confirmedId != null
                          ? 'Tersimpan'
                          : _isEdit
                          ? 'Simpan Perubahan'
                          : _pending != null
                          ? 'Kirim ulang'
                          : 'Simpan Agenda',
                      _palette.onPrimary,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
