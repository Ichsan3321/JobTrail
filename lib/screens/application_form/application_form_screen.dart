import 'package:flutter/material.dart';

import '../../core/constants/app_dates.dart';
import '../../core/constants/app_tokens.dart';
import '../../core/routes/app_navigation.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_palette.dart';
import '../../widgets/app_interactive_surface.dart';
import '../../widgets/app_task_overlay.dart';
import '../../data/company_directory.dart';
import '../../data/jobtrail_repository.dart';
import 'company_directory_field.dart';
import '../../data/jobtrail_store.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/app_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/input_field.dart';
import '../../widgets/status_chip.dart';

/// S04 Add/Edit Application. Uses the shared JobTrailStore and navigation.
/// The form owns only transient UI state; it does not create another store.
class ApplicationFormScreen extends StatefulWidget {
  const ApplicationFormScreen({
    super.key,
    required this.store,
    required this.navigation,
    this.applicationId,
    this.ownsNavigation,
    this.onConnectedSaved,
    this.companyDirectory,
  });

  final JobTrailStore store;
  final AppNavigation navigation;
  final String? applicationId;
  final bool Function()? ownsNavigation;
  final ValueChanged<String>? onConnectedSaved;
  final CompanyDirectory? companyDirectory;

  @override
  State<ApplicationFormScreen> createState() => _ApplicationFormScreenState();
}

enum _CreateSnapshotState { unseen, observed, removed }

class _ApplicationFormScreenState extends State<ApplicationFormScreen> {
  AppPalette get _palette => AppPalette.of(context);
  Color get _navy => _palette.navy;
  Color get _gray => _palette.gray;
  Color get _primary => _palette.primary;
  Color get _primaryDark => _palette.primaryDark;
  Color get _primaryLight => _palette.primaryLight;
  Color get _background => _palette.background;
  Color get _border => _palette.border;

  ColorScheme get _colors => Theme.of(context).colorScheme;

  static const _months = <String>[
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

  String _dateLabel(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  static const _sources = <String>[
    'LinkedIn',
    'Glints',
    'Kalibrr',
    'Jobstreet',
    'Situs perusahaan',
    'Website perusahaan',
    'Referral',
    'Job fair kampus',
    'Lainnya',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _company;
  String? _companyId;
  late final TextEditingController _position;
  late final TextEditingController _location;
  late final TextEditingController _salary;
  late final TextEditingController _notes;

  late DateTime _appliedAt;
  late RecruitmentStatus _status;
  late WorkType _workType;
  late String _source;
  late List<String> _documentIds;

  bool _dirty = false;
  bool _allowPop = false;
  bool _saving = false;
  bool _submissionCommitted = false;
  bool _sourceInvalid = false;

  // Captured when edit opens. Never silently replace with a newer revision.
  int? _editExpectedRevision;
  bool _hadEditingRecord = false;
  String? _editingCompany;
  bool _editNeedsReview = false;
  bool _editOutcomeUnknown = false;
  ApplicationDraft? _submittedEditDraft;
  String? _committedEditId;
  int? _committedEditRevision;

  // Backend create: one immutable ID+draft per intent, even after timeout.
  ApplicationCreation? _createIntent;
  bool _createOutcomeUnknown = false;
  _CreateSnapshotState _createSnapshotState = _CreateSnapshotState.unseen;
  String? _committedCreateId;
  // A completed write can wait for this form to own its route again.
  String? _pendingNavigationId;

  // A confirmed receipt is not a guarantee that its record still exists.
  // These states only permit an explicit exit without saved-ID completion.
  bool _confirmedRecordMissing = false;
  bool _matchingServerStateUnconfirmed = false;
  bool get _safeExitAvailable =>
      _confirmedRecordMissing ||
      _matchingServerStateUnconfirmed ||
      !_ownsNavigation;

  bool get _isEditing => widget.applicationId != null;
  bool get _ownsNavigation => widget.ownsNavigation?.call() ?? true;
  bool get _canUseRoute => _routeCurrent && _ownsNavigation;

  bool get _routeCurrent {
    if (!mounted) return false;
    final route = ModalRoute.of(context);
    final owner = Navigator.maybeOf(context);
    return route != null &&
        route.isCurrent &&
        owner != null &&
        identical(widget.navigation.navigatorKey.currentState, owner);
  }

  bool get _formLocked =>
      _saving ||
      !_ownsNavigation ||
      _submissionCommitted ||
      (widget.store.isConnected && _createIntent != null) ||
      _editNeedsReview;

  bool get _canSubmit {
    final store = widget.store;
    if (_isEditing) {
      return store.canEditApplication(widget.applicationId!) &&
          (!store.isConnected || _editExpectedRevision != null);
    }
    // A retry of an ambiguous create can first repair a failed snapshot. It
    // still needs a usable snapshot and the same route before dispatch.
    return store.canAddApplication ||
        (_createOutcomeUnknown &&
            store.phase == StorePhase.error &&
            !store.isMutating &&
            !store.isRefreshing);
  }

  @override
  void initState() {
    super.initState();
    final app = _isEditing
        ? widget.store.applicationById(widget.applicationId!)
        : null;
    _hadEditingRecord = app != null;
    _editingCompany = app?.company;
    _editExpectedRevision = _isEditing && widget.store.isConnected
        ? widget.store.applicationRevision(widget.applicationId!)
        : null;
    _company = TextEditingController(text: app?.company ?? '');
    _companyId = app?.companyId;
    _position = TextEditingController(text: app?.position ?? '');
    _location = TextEditingController(text: app?.location ?? '');
    _salary = TextEditingController(text: app?.salary?.toString() ?? '');
    _notes = TextEditingController(text: app?.notes ?? '');
    _source = app?.source ?? '';
    _appliedAt = app?.appliedAt ?? widget.store.referenceDate;
    _status = app?.status ?? RecruitmentStatus.applied;
    _workType = app?.workType ?? WorkType.onSite;
    _documentIds = List.of(app?.documentIds ?? const <String>[]);
    if (widget.store.isConnected && !_isEditing) {
      widget.store.addListener(_observeCreateSnapshot);
    }

    for (final controller in [
      _company,
      _position,
      _location,
      _salary,
      _notes,
    ]) {
      controller.addListener(_markDirty);
    }
  }

  @override
  void dispose() {
    if (widget.store.isConnected && !_isEditing) {
      widget.store.removeListener(_observeCreateSnapshot);
    }
    for (final controller in [
      _company,
      _position,
      _location,
      _salary,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _observeCreateSnapshot() {
    final intent = _createIntent;
    final store = widget.store;
    if (intent == null ||
        !store.canWriteRemote ||
        _createSnapshotState == _CreateSnapshotState.removed) {
      return;
    }

    // Only a current server snapshot can establish that this exact ID existed
    // and then disappeared. A loading or failed read must not erase that fact.
    if (store.applicationById(intent.id) != null) {
      _createSnapshotState = _CreateSnapshotState.observed;
    } else if (_createSnapshotState == _CreateSnapshotState.observed) {
      _createSnapshotState = _CreateSnapshotState.removed;
    }
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty && !_safeExitAvailable) return true;
    final missing = _confirmedRecordMissing;
    final matchOnly = _matchingServerStateUnconfirmed;
    final committedWithoutHandoff = _submissionCommitted && !_ownsNavigation;
    return await showAppTask<bool>(
          context,
          placement: AppTaskPlacement.taskConfirmation,
          builder: (context, actions) => AppTaskLayout(
            key: const ValueKey('form-discard-task'),
            onDismiss: actions.dismiss,
            dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
            title: missing
                ? 'Lamaran tidak ada di snapshot terbaru'
                : matchOnly
                ? 'Edit belum terkonfirmasi'
                : committedWithoutHandoff
                ? 'Kembali dari formulir?'
                : 'Batalkan perubahan?',
            body: Text(
              missing
                  ? 'Server telah menerima permintaan simpan, tetapi ID '
                        'lamaran tidak ditemukan setelah pembaruan data. '
                        'Kembali tanpa membuka Board/Detail dan tanpa kirim ulang?'
                  : matchOnly
                  ? 'Data server sama dengan draft, tetapi form tidak menerima '
                        'confirmed receipt. Kembali tanpa menganggap edit berhasil?'
                  : committedWithoutHandoff
                  ? 'Server telah menerima perubahan. Anda dapat kembali '
                        'tanpa mengirim ulang.'
                  : _createOutcomeUnknown || _editOutcomeUnknown
                  ? 'Hasil kirim ke server belum pasti. Keluar tidak '
                        'membatalkan permintaan yang mungkin sudah diterima. '
                        'Yakin ingin meninggalkan draft?'
                  : 'Data yang belum disimpan akan hilang. Yakin ingin keluar?',
            ),
            footer: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                AppButton(
                  kind: AppButtonKind.secondary,
                  onPressed: () => actions.complete(false),
                  label: 'Lanjut mengisi',
                ),
                AppButton(
                  kind: AppButtonKind.destructive,
                  onPressed: () => actions.complete(true),
                  label: _safeExitAvailable
                      ? 'Kembali tanpa konfirmasi'
                      : 'Buang perubahan',
                ),
              ],
            ),
          ),
        ) ??
        false;
  }

  // A PopScope guard also catches the phone's system-back gesture/button.
  Future<void> _cancel() async {
    if (!_routeCurrent ||
        _allowPop ||
        _saving ||
        (_submissionCommitted && !_safeExitAvailable)) {
      return;
    }
    final approved = await _confirmDiscard();
    if (!approved ||
        !_routeCurrent ||
        _saving ||
        (_submissionCommitted && !_safeExitAvailable)) {
      return;
    }
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_routeCurrent) {
        // Use the owning Navigator, never a different top route.
        Navigator.of(context).pop<String>();
      } else if (mounted) {
        // PopScope permission is one-shot: do not leave the dirty form armed.
        setState(() => _allowPop = false);
      }
    });
  }

  Future<void> _pickDate() async {
    if (_formLocked) return;
    final reference = widget.store.referenceDate;
    final lastDate = DateTime(reference.year, reference.month, reference.day);
    final current = DateTime(_appliedAt.year, _appliedAt.month, _appliedAt.day);
    // Existing records may predate the default year 2000 lower bound.
    // A previously stored date beyond the demo anchor must not crash the picker.
    var firstYear = 2000;
    if (current.year < firstYear) firstYear = current.year;
    if (lastDate.year < firstYear) firstYear = lastDate.year;
    final firstDate = DateTime(firstYear);
    final initialDate = current.isAfter(lastDate) ? lastDate : current;
    final selected = await showDatePicker(
      context: context,
      helpText: 'Tanggal Melamar',
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: initialDate,
    );
    if (selected == null || !mounted || _formLocked) return;
    setState(() {
      _appliedAt = AppDates.date(selected.year, selected.month, selected.day);
      _dirty = true;
    });
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi.' : null;

  String? _validateSalary(String? value) {
    final text = (value ?? '').trim();

    if (text.isEmpty) return null;

    if (!RegExp(r'^\d+$').hasMatch(text)) {
      return 'Masukkan nominal rupiah tanpa tanda baca.';
    }

    final amount = BigInt.tryParse(text);

    if (amount == null || amount > BigInt.parse('9007199254740991')) {
      return 'Nominal maksimal Rp9.007.199.254.740.991.';
    }

    return null;
  }

  // W13-019/020: remote writes must use receipts and snapshot reconciliation.
  Future<void> _save() async {
    if (!_canUseRoute ||
        !_canSubmit ||
        _saving ||
        _submissionCommitted ||
        _confirmedRecordMissing ||
        _allowPop ||
        _editNeedsReview) {
      return;
    }

    final ApplicationDraft draft;
    if (widget.store.isConnected && !_isEditing && _createIntent != null) {
      // Retry the identical payload after an ambiguous create failure.
      draft = _createIntent!.draft;
    } else {
      final formValid = _formKey.currentState?.validate() ?? false;
      setState(() => _sourceInvalid = _source.trim().isEmpty);
      if (!formValid || _sourceInvalid) return;
      final salaryText = _salary.text.trim();
      draft = ApplicationDraft(
        company: _company.text.trim(),
        companyId: widget.store.supportsCompanyIdentity ? _companyId : null,
        position: _position.text.trim(),
        source: _source.trim(),
        appliedAt: _appliedAt,
        status: _status,
        location: _location.text.trim(),
        workType: _workType,
        salary: salaryText.isEmpty ? null : int.parse(salaryText),
        notes: _notes.text.trim(),
        documentIds: List.of(_documentIds),
      );
    }

    setState(() => _saving = true);
    try {
      final String id;
      if (widget.store.isConnected) {
        if (_isEditing) {
          id = widget.applicationId!;
          _submittedEditDraft = draft;
          final result = await widget.store.updateApplicationRemote(
            id,
            _editExpectedRevision!,
            draft,
          );
          // Route coverage only blocks UI/navigation, not receipt capture.
          if (!mounted) return;
          if (result.receipt.id != id) {
            throw const RepositoryFailure(
              RepositoryIssue.unexpected,
              writeOutcomeUnknown: true,
            );
          }
          setState(() {
            _committedEditId = id;
            _committedEditRevision = result.receipt.revision;
            _submissionCommitted = true;
          });
          if (!result.snapshotCurrent || !_editReceiptVisible(id)) {
            if (result.snapshotCurrent &&
                widget.store.applicationById(id) == null) {
              setState(() => _confirmedRecordMissing = true);
              if (_routeCurrent) {
                _showError(
                  'Edit diterima server, tetapi ID hilang dari snapshot. '
                  'Pilih Batal untuk kembali tanpa konfirmasi.',
                );
              }
            } else {
              if (_routeCurrent) {
                _showError(
                  'Perubahan sudah diterima server, tetapi snapshot belum '
                  'memuat revisi terbaru. Tekan Muat ulang; jangan kirim ulang.',
                );
              }
            }
            return;
          }
        } else {
          final intent = _createIntent ??= ApplicationCreation(draft);
          // AbsorbPointer does not prevent key events in an already-focused field.
          FocusManager.instance.primaryFocus?.unfocus();
          if (widget.store.phase == StorePhase.error) {
            await widget.store.refresh();
            if (!_canUseRoute || !widget.store.canWriteRemote) {
              _showError(
                widget.store.failure?.issue.message ??
                    'Data server belum tersedia. Coba lagi.',
              );
              return;
            }
          }
          if (_createSnapshotState == _CreateSnapshotState.removed) {
            setState(() => _confirmedRecordMissing = true);
            _showError(
              'Lamaran sudah dihapus dari server. '
              'Pilih Batal untuk kembali tanpa mengirim ulang.',
            );
            return;
          }
          final result = await widget.store.createApplicationRemote(intent);
          // Preserve confirmed receipts while a temporary route covers S04.
          if (!mounted) return;
          if (result.receipt.id != intent.id) {
            throw const RepositoryFailure(
              RepositoryIssue.unexpected,
              writeOutcomeUnknown: true,
            );
          }
          id = result.receipt.id;
          setState(() {
            _committedCreateId = id;
            _submissionCommitted = true;
            _createOutcomeUnknown = false;
          });
          if (!result.snapshotCurrent ||
              widget.store.applicationById(id) == null) {
            if (result.snapshotCurrent &&
                widget.store.applicationById(id) == null) {
              setState(() => _confirmedRecordMissing = true);
              if (_routeCurrent) {
                _showError(
                  'Tambah diterima server, tetapi ID hilang dari snapshot. '
                  'Pilih Batal untuk kembali tanpa konfirmasi.',
                );
              }
            } else {
              if (_routeCurrent) {
                _showError(
                  'Lamaran sudah diterima server, tetapi data terbaru belum '
                  'tersedia. Tekan Muat ulang; jangan kirim ulang lamaran.',
                );
              }
            }
            return;
          }
        }
      } else if (_isEditing) {
        id = widget.applicationId!;
        widget.store.updateApplication(id, draft);
      } else {
        id = widget.store.addApplication(draft);
      }

      if (!mounted) return;
      if (!_canUseRoute) {
        // Keep completion available without issuing the mutation again.
        setState(() => _pendingNavigationId = id);
        return;
      }
      _completeNavigation(id);
    } on RepositoryFailure catch (error) {
      // A covering route suppresses feedback, but the mounted form still owns
      // the mutation outcome and must retain its recovery state.
      if (!mounted) return;
      final String message;
      if (widget.store.isConnected && _isEditing) {
        if (error.writeOutcomeUnknown ||
            error.issue == RepositoryIssue.revisionConflict ||
            error.issue == RepositoryIssue.unavailable ||
            error.issue == RepositoryIssue.documentUnavailable) {
          setState(() {
            _editNeedsReview = true;
            _editOutcomeUnknown = error.writeOutcomeUnknown;
          });
        }
        message = error.writeOutcomeUnknown
            ? 'Hasil edit belum pasti. Draft tetap aman. '
                  'Tekan Periksa server sebelum mencoba lagi.'
            : error.issue.message;
      } else {
        if (widget.store.isConnected) {
          if (error.writeOutcomeUnknown) {
            _createOutcomeUnknown = true;
          } else if (!_createOutcomeUnknown) {
            _createIntent = null;
            _createSnapshotState = _CreateSnapshotState.unseen;
          }
        }
        message = error.writeOutcomeUnknown
            ? 'Hasil simpan belum pasti. Draft dan ID dipertahankan. '
                  'Tekan Coba lagi saat koneksi pulih.'
            : error.issue.message;
      }
      if (_routeCurrent) _showError(message);
    } on ArgumentError catch (error) {
      if (_routeCurrent) {
        _showError(error.message?.toString() ?? error.toString());
      }
    } on StateError catch (error) {
      if (_routeCurrent) {
        _showError(error.message);
      }
    } catch (_) {
      if (!mounted) return;
      final String message;
      if (widget.store.isConnected && _isEditing) {
        setState(() {
          _editNeedsReview = true;
          _editOutcomeUnknown = true;
        });
        message =
            'Hasil edit belum pasti. Periksa server sebelum mencoba lagi.';
      } else if (widget.store.isConnected) {
        _createOutcomeUnknown = true;
        message =
            'Status penyimpanan belum pasti. Coba lagi dengan ID yang sama.';
      } else {
        message = 'Gagal menyimpan lamaran. Silakan coba lagi.';
      }
      if (_routeCurrent) _showError(message);
    } finally {
      if (mounted && !_allowPop) setState(() => _saving = false);
    }
  }

  bool _editReceiptVisible(String id) {
    final revision = widget.store.applicationRevision(id);
    return _committedEditId == id &&
        widget.store.applicationById(id) != null &&
        revision != null &&
        _committedEditRevision != null &&
        revision >= _committedEditRevision!;
  }

  bool get _hasCurrentSnapshot => widget.store.canWriteRemote;

  Future<void> _reloadCommittedWrite() async {
    final id = _committedCreateId ?? _committedEditId;
    if (id == null || _saving || _allowPop || !_canUseRoute) return;
    setState(() => _saving = true);
    try {
      await widget.store.refresh();
      if (!_canUseRoute) return;
      if (_hasCurrentSnapshot && widget.store.applicationById(id) == null) {
        setState(() => _confirmedRecordMissing = true);
        _showError(
          'ID lamaran tidak ditemukan setelah refresh. '
          'Pilih Batal untuk kembali tanpa konfirmasi; jangan kirim ulang.',
        );
        return;
      }
      final isReady =
          _hasCurrentSnapshot &&
          (_committedEditId != null
              ? _editReceiptVisible(id)
              : widget.store.applicationById(id) != null);
      if (isReady) {
        _completeNavigation(id);
      } else {
        _showError(
          widget.store.failure?.issue.message ?? 'Data server belum terbarui. Tekan Muat ulang untuk mencoba lagi.',
        );
      }
    } catch (_) {
      if (_routeCurrent) {
        _showError('Belum bisa memuat data terbaru. Coba lagi.');
      }
    } finally {
      if (mounted && !_allowPop) setState(() => _saving = false);
    }
  }

  // On ambiguous edit / revision conflict, reconcile before ever retrying.
  Future<void> _reviewEditServer() async {
    if (!_isEditing || !_editNeedsReview || _saving || !_canUseRoute) return;
    final id = widget.applicationId!;
    setState(() => _saving = true);
    try {
      await widget.store.refresh();
      if (!_canUseRoute) return;
      final server = widget.store.applicationById(id);
      final revision = widget.store.applicationRevision(id);
      if (!_hasCurrentSnapshot || server == null || revision == null) {
        _showError(
          widget.store.failure?.issue.message ??
              'Versi server tidak tersedia. Draft tetap disimpan di form.',
        );
        return;
      }
      if (revision == _editExpectedRevision) {
        // No revision change in a refreshed snapshot: user may explicitly retry.
        setState(() {
          _editNeedsReview = false;
          _editOutcomeUnknown = false;
        });
        _showError(
          'Revisi server belum berubah. Tinjau draft lalu simpan ulang.',
        );
        return;
      }
      if (_submittedEditDraft != null &&
          _sameApplicationDraft(server, _submittedEditDraft!)) {
        // Identical payload is evidence of state, NOT a confirmed receipt.
        // It could be another actor's edit (including JT002 conflicts).
        setState(() => _matchingServerStateUnconfirmed = true);
        _showError(
          'Snapshot sama dengan draft, tetapi receipt edit tidak terkonfirmasi. '
          'Pilih Batal untuk kembali tanpa konfirmasi.',
        );
        return;
      }

      if (!mounted) {
        return;
      }
      final decision = await showAppTask<String>(
        context,
        builder: (context, actions) => AppTaskLayout(
          title: 'Versi server telah berubah',
          onDismiss: actions.dismiss,
          dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
          body: Text(
            'Draft Anda tetap ada. Revisi saat form dibuka: '
            '${_editExpectedRevision ?? '-'}, revisi server: $revision.\n\n'
            'Versi server: ${server.company} — ${server.position} '
            '(${server.source}).\n\n'
            'Memilih Simpan draft saya akan memakai revisi baru saat '
            'Anda menekan Simpan lagi, dan dapat menimpa perubahan server.',
          ),
          footer: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              TextButton(
                onPressed: actions.dismiss,
                child: const Text('Pertahankan draft'),
              ),
              OutlinedButton(
                onPressed: () => actions.complete('server'),
                child: const Text('Muat versi server'),
              ),
              FilledButton(
                onPressed: () => actions.complete('draft'),
                child: const Text('Simpan draft saya'),
              ),
            ],
          ),
        ),
      );
      if (!_canUseRoute) return;
      if (decision == 'server') {
        _company.text = server.company;
        _position.text = server.position;
        _location.text = server.location;
        _salary.text = server.salary?.toString() ?? '';
        _notes.text = server.notes;
        setState(() {
          _editingCompany = server.company;
          _companyId = server.companyId;
          _source = server.source;
          _appliedAt = server.appliedAt;
          _status = server.status;
          _workType = server.workType;
          _documentIds = List.of(server.documentIds);
          _editExpectedRevision = revision;
          _submittedEditDraft = null;
          _editNeedsReview = false;
          _editOutcomeUnknown = false;
          _matchingServerStateUnconfirmed = false;
          _dirty = false;
        });
      } else if (decision == 'draft') {
        // Explicit opt-in only; never silently swap the captured revision.
        setState(() {
          _editExpectedRevision = revision;
          _editNeedsReview = false;
          _editOutcomeUnknown = false;
          _matchingServerStateUnconfirmed = false;
        });
        _showError('Draft dipertahankan. Tekan Simpan Perubahan untuk lanjut.');
      }
    } catch (_) {
      if (_routeCurrent) {
        _showError('Gagal memeriksa server. Draft tetap ada.');
      }
    } finally {
      if (mounted && !_allowPop) setState(() => _saving = false);
    }
  }

  bool _sameApplicationDraft(Application app, ApplicationDraft draft) {
    final remoteIds = app.documentIds.toSet();
    final draftIds = draft.documentIds.toSet();
    return app.company == draft.company &&
        (!widget.store.supportsCompanyIdentity ||
            app.companyId == draft.companyId) &&
        app.position == draft.position &&
        app.source == draft.source &&
        app.appliedAt.year == draft.appliedAt.year &&
        app.appliedAt.month == draft.appliedAt.month &&
        app.appliedAt.day == draft.appliedAt.day &&
        app.status == draft.status &&
        app.location == draft.location &&
        app.workType == draft.workType &&
        app.salary == draft.salary &&
        app.notes == draft.notes &&
        remoteIds.length == draftIds.length &&
        remoteIds.containsAll(draftIds);
  }

  void _completeNavigation(String id) {
    if (!_canUseRoute) return;
    setState(() {
      _submissionCommitted = true;
      _pendingNavigationId = id;
      _confirmedRecordMissing = false;
      _allowPop = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_canUseRoute) {
        _finishNavigation(id);
      } else if (mounted) {
        // No foreign pop, no armed PopScope, no permanently busy footer.
        setState(() {
          _allowPop = false;
          _saving = false;
        });
      }
    });
  }

  void _finishNavigation(String id) {
    if (!_canUseRoute || !_submissionCommitted) return;
    final store = widget.store;
    final current = _hasCurrentSnapshot;
    final missing = current && store.applicationById(id) == null;
    if (store.isConnected &&
        (!current ||
            missing ||
            (_isEditing
                ? !_editReceiptVisible(id)
                : _committedCreateId != id))) {
      setState(() {
        _allowPop = false;
        _saving = false;
        _pendingNavigationId = null;
        _confirmedRecordMissing = missing;
      });
      _showError(
        missing
            ? 'ID lamaran tidak ditemukan. Kembali tanpa konfirmasi '
                  'atau tekan Muat ulang.'
            : 'Data server belum terbarui. Tekan Muat ulang sebelum kembali.',
      );
      return;
    }
    try {
      (widget.onConnectedSaved ?? widget.navigation.finishForm)(id);
    } catch (_) {
      if (!_canUseRoute) return;
      setState(() {
        _allowPop = false;
        _saving = false;
      });
      // Retry must not pop a newer route after the form loses ownership.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Lamaran tersimpan, tetapi gagal kembali.'),
          action: SnackBarAction(
            label: 'Coba lagi',
            onPressed: () {
              if (_routeCurrent) _completeNavigation(id);
            },
          ),
        ),
      );
    }
  }

  void _showError(String message) {
    if (!_canUseRoute) return;
    final colors = _colors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: colors.errorContainer,
        content: Text(
          message,
          style: TextStyle(color: colors.onErrorContainer),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(IconData icon, String hint) =>
      InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: _gray, fontSize: 13),
        prefixIcon: Icon(icon, size: 18, color: _gray),
        prefixIconConstraints: const BoxConstraints(minWidth: 43),
        filled: true,
        fillColor: _colors.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 13,
          horizontal: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: _border),
          borderRadius: BorderRadius.circular(14),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: _palette.focus, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        errorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: _colors.error),
          borderRadius: BorderRadius.circular(14),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderSide: BorderSide(color: _colors.error, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
      );

  Widget _fieldLabel(
    String label, {
    bool isRequired = false,
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(
      children: [
        Text(label, style: _palette.typography.label),
        if (isRequired)
          Text(' *', style: TextStyle(fontSize: 12, color: _colors.error)),
        if (optional)
          Text(' (Opsional)', style: TextStyle(fontSize: 12, color: _gray)),
      ],
    ),
  );

  Widget _textField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool isRequired = false,
    bool optional = false,
    FocusNode? focusNode,
    ValueChanged<String>? onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: _fieldLabel(label, isRequired: isRequired, optional: optional),
      ),
      Semantics(
        label: isRequired ? '$label, wajib diisi' : label,
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          readOnly: _formLocked,
          style: _palette.typography.body,
          textInputAction: TextInputAction.next,
          validator: isRequired ? _required : null,
          decoration: _inputDecoration(icon, hint),
        ),
      ),
    ],
  );

  Widget _card({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _colors.surfaceContainerLowest,
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _colors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: _colors.onPrimaryContainer),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _palette.typography.section),
                  Text(subtitle, style: _palette.typography.metadata),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );

  Widget _informationCard() => _card(
    icon: Icons.description_outlined,
    title: 'Informasi Lamaran',
    subtitle: 'Perusahaan, posisi, dan tahap seleksi',
    children: [
      CompanyDirectoryField(
        controller: _company,
        directory: widget.companyDirectory ?? BundledCompanyDirectory.instance,
        enabled: !_formLocked,
        selectedId: _companyId,
        onSelected: (companyId) {
          if (companyId == _companyId) return;
          setState(() {
            _companyId = companyId;
            _dirty = true;
          });
        },
        inputBuilder: (focusNode, onChanged, manual) => _textField(
          label: 'Nama Perusahaan',
          controller: _company,
          icon: manual ? Icons.business_outlined : Icons.search,
          hint: manual ? 'Nama perusahaan' : 'Cari nama perusahaan',
          isRequired: true,
          focusNode: focusNode,
          onChanged: onChanged,
        ),
      ),
      const SizedBox(height: 14),
      _textField(
        label: 'Posisi',
        controller: _position,
        icon: Icons.work_outline,
        hint: 'Contoh: Frontend Developer Intern',
        isRequired: true,
      ),
      const SizedBox(height: 14),
      _fieldLabel('Sumber Lowongan', isRequired: true),
      Wrap(
        spacing: 7,
        runSpacing: 8,
        children: [
          for (final source in {..._sources, if (_source.isNotEmpty) _source})
            ChoiceChip(
              label: Text(source),
              selected: _source == source,
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 12,
                color: _source == source ? _primaryDark : _gray,
                fontWeight: _source == source
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
              backgroundColor: _palette.surface,
              selectedColor: _primaryLight,
              side: BorderSide(color: _source == source ? _primary : _border),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onSelected: _formLocked
                  ? null
                  : (_) => setState(() {
                      _source = source;
                      _sourceInvalid = false;
                      _dirty = true;
                    }),
            ),
        ],
      ),
      if (_sourceInvalid)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Pilih sumber lowongan.',
            style: TextStyle(fontSize: 12, color: _colors.error),
          ),
        ),
      const SizedBox(height: 14),
      LayoutBuilder(
        builder: (context, constraints) {
          final stack =
              constraints.maxWidth < 260 ||
              MediaQuery.textScalerOf(context).scale(12) > 16;
          final width = stack
              ? constraints.maxWidth
              : (constraints.maxWidth - AppSpacing.sm) / 2;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _fieldLabel('Tanggal Melamar', isRequired: true),
                    AppInteractiveSurface(
                      key: const ValueKey('form-date-picker'),
                      onPressed: _formLocked ? null : _pickDate,
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 17,
                            color: _gray,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              _dateLabel(_appliedAt),
                              style: _palette.typography.strong,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _fieldLabel('Status', isRequired: true),
                    AppInteractiveSurface(
                      key: const ValueKey('form-status-picker'),
                      onPressed: _formLocked ? null : _pickStatus,
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Row(
                        children: [
                          Flexible(
                            child: StatusChip(status: _status, compact: true),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.expand_more, size: 16, color: _gray),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ],
  );

  Future<void> _pickStatus() async {
    final selected = await showAppTask<RecruitmentStatus>(
      context,
      builder: (context, actions) => AppTaskLayout(
        title: 'Pilih Status',
        onDismiss: actions.dismiss,
        dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final status in RecruitmentStatus.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: AppInteractiveSurface(
                  selected: status == _status,
                  onPressed: () => actions.complete(status),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: StatusChip(status: status, compact: true),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (selected == null || !_routeCurrent || _formLocked) return;
    setState(() {
      _status = selected;
      _dirty = true;
    });
  }

  void _selectWorkType(WorkType type) {
    if (_formLocked) return;
    setState(() {
      _workType = type;
      _dirty = true;
    });
  }

  Widget _workLocationCard() => _card(
    icon: Icons.location_on_outlined,
    title: 'Lokasi & Tipe Kerja',
    subtitle: 'Tempat kerja yang dilamar',
    children: [
      _textField(
        label: 'Kota / Lokasi',
        controller: _location,
        icon: Icons.place_outlined,
        hint: 'Contoh: Bandung',
        // Shared store requires location until the central contract changes.
        isRequired: true,
      ),
      const SizedBox(height: 14),
      _fieldLabel('Tipe Kerja', isRequired: true),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _background,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            for (final type in WorkType.values)
              Expanded(
                child: Semantics(
                  key: ValueKey('work-type-${type.name}'),
                  container: true,
                  button: true,
                  selected: _workType == type,
                  label: 'Tipe kerja ${type.label}',
                  onTap: _formLocked ? null : () => _selectWorkType(type),
                  child: InkWell(
                    excludeFromSemantics: true,
                    onTap: _formLocked ? null : () => _selectWorkType(type),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _workType == type
                            ? _palette.surface
                            : Colors.transparent,
                        border: _workType == type
                            ? Border.all(color: _border)
                            : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        type.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _workType == type ? _primaryDark : _gray,
                          fontSize: 13,
                          fontWeight: _workType == type
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _additionalCard() => _card(
    icon: Icons.notes_outlined,
    title: 'Informasi Tambahan',
    subtitle: 'Lengkapi informasi jika tersedia',
    children: [
      InputField(
        label: 'Gaji per bulan (Rp, opsional)',
        controller: _salary,
        keyboardType: TextInputType.number,
        validator: _validateSalary,
      ),
      const SizedBox(height: 12),
      InputField(label: 'Catatan (opsional)', controller: _notes, maxLines: 4),
      if (widget.store.documents.isNotEmpty) ...[
        const SizedBox(height: 14),
        _fieldLabel('Dokumen pendukung', optional: true),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final doc in widget.store.documents)
              FilterChip(
                label: Text(doc.title),
                selected: _documentIds.contains(doc.id),
                onSelected: _formLocked
                    ? null
                    : (selected) => setState(() {
                        if (selected) {
                          _documentIds.add(doc.id);
                        } else {
                          _documentIds.remove(doc.id);
                        }
                        _dirty = true;
                      }),
              ),
          ],
        ),
      ],
    ],
  );

  Widget _footer() => DecoratedBox(
    decoration: BoxDecoration(
      color: _palette.surface,
      border: Border(top: BorderSide(color: _border)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppContentWidth(
            maxWidth: 1024,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Row(
                    children: [
                      Flexible(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: AppControl.target,
                            foregroundColor: _navy,
                            backgroundColor: _palette.surface,
                            textStyle: _palette.typography.strong.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            side: BorderSide(color: _border),
                          ),
                          onPressed:
                              _saving ||
                                  (_submissionCommitted && !_safeExitAvailable)
                              ? null
                              : _cancel,
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        flex: 3,
                        child: AppButton(
                          label: _pendingNavigationId != null
                              ? 'Lanjut'
                              : (_committedCreateId != null ||
                                    _committedEditId != null)
                              ? 'Muat ulang'
                              : _editNeedsReview
                              ? 'Periksa server'
                              : _createOutcomeUnknown
                              ? 'Coba lagi'
                              : (_isEditing
                                    ? 'Simpan Perubahan'
                                    : 'Simpan Lamaran'),
                          loadingLabel: _saving ? 'Menyimpan...' : null,
                          onPressed:
                              _saving ||
                                  _allowPop ||
                                  !_canUseRoute ||
                                  (_confirmedRecordMissing &&
                                      _createOutcomeUnknown)
                              ? null
                              : _pendingNavigationId != null
                              ? () => _completeNavigation(_pendingNavigationId!)
                              : (_committedCreateId != null ||
                                    _committedEditId != null)
                              ? _reloadCommittedWrite
                              : _editNeedsReview
                              ? _reviewEditServer
                              : _canSubmit
                              ? _save
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // After a remote conflict/deletion, keep the already-open draft visible.
    if (_isEditing &&
        !_hadEditingRecord &&
        widget.store.applicationById(widget.applicationId!) == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Lamaran')),
        body: const SafeArea(
          child: EmptyState(
            message: 'Lamaran tidak ditemukan. Silakan kembali.',
          ),
        ),
      );
    }

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _cancel();
      },
      child: Scaffold(
        key: const ValueKey('S04'),
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _palette.surface,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: MediaQuery.textScalerOf(context).scale(20) > 25
              ? MediaQuery.textScalerOf(context).scale(48)
              : 60,
          automaticallyImplyLeading: false,
          titleSpacing: 0,
          title: AppContentWidth(
            maxWidth: 1024,
            child: Row(
              children: [
                Tooltip(
                  message: 'Kembali',
                  // The tooltip is visual only: label the icon inside the button
                  // so Chrome announces the actionable control as "Kembali".
                  excludeFromSemantics: true,
                  child: OutlinedButton(
                    onPressed:
                        (_saving ||
                            (_submissionCommitted && !_safeExitAvailable))
                        ? null
                        : _cancel,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      maximumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      side: BorderSide(color: _border),
                      backgroundColor: _palette.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Icon(
                      Icons.arrow_back,
                      color: _navy,
                      size: 20,
                      semanticLabel: 'Kembali',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditing ? 'Edit Lamaran' : 'Tambah Lamaran',
                        style: _palette.typography.section,
                      ),
                      Text(
                        _isEditing
                            ? 'Perbarui informasi lamaran'
                            : 'Catat lamaran kerja atau magang baru',
                        style: _palette.typography.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: ExcludeFocus(
            excluding: _formLocked,
            child: AbsorbPointer(
              absorbing: _formLocked,
              child: Form(
                key: _formKey,
                child: AppContentWidth(
                  maxWidth: 1024,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final information = _informationCard();
                      final remaining = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _workLocationCard(),
                          const SizedBox(height: AppSpacing.sm),
                          _additionalCard(),
                        ],
                      );
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isEditing)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: Text(
                                  _editingCompany ?? 'Edit lamaran',
                                  style: _palette.typography.section,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '*',
                                      style: TextStyle(color: _colors.error),
                                    ),
                                    const TextSpan(text: ' wajib diisi'),
                                  ],
                                ),
                                style: _palette.typography.label,
                              ),
                            ),
                            if (wide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: information),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(child: remaining),
                                ],
                              )
                            else ...[
                              information,
                              const SizedBox(height: AppSpacing.sm),
                              remaining,
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: _footer(),
          ),
        ),
      ),
    );
  }
}
