part of 'supabase_jobtrail_repository.dart';

typedef _PdfPointer = ({String generation, int size, String sha256});

typedef _PdfCatalogEntry = ({_PdfPointer pointer, int revision});

class _PdfIntent {
  _PdfIntent(this.document, this.mode, this.selection, this.expectedRevision)
    : id = newRecordId(),
      digest = sha256.convert(selection.bytes).toString();

  final String id;
  final AppDocument document;
  final SaveMode mode;
  final PdfSelection selection;
  final int? expectedRevision;
  final String digest;
  bool reservationConfirmed = false;

  WireObject get reservation {
    final metadata = JobTrailWire.document(document, mode);
    return {
      'p_operation': id,
      'p_document': metadata['p_id'],
      'p_expected_revision': expectedRevision,
      'p_title': metadata['p_title'],
      'p_category': metadata['p_category'],
      'p_file_name': selection.name,
      'p_version': metadata['p_version'],
      'p_notes': metadata['p_notes'],
      'p_sha256': digest,
      'p_bytes': selection.bytes.length,
    };
  }
}

/// The metadata repository stays unchanged when the sandbox capability is off.
class SupabaseDocumentPdfRepository extends SupabaseJobTrailRepository
    implements RecoverableDocumentPdfRepository {
  SupabaseDocumentPdfRepository(
    super._rpc, {
    required super.isActive,
    super.isSameSession,
    super.onDispose,
    required this._transport,
  });

  final DocumentPdfTransport _transport;
  Map<String, _PdfCatalogEntry> _catalog = const {};
  final _pending = <String, _PdfIntent>{};
  var _catalogEpoch = 0;
  bool _writing = false;

  @override
  PendingPdfOperation? get pendingPdfOperation {
    if (_disposed || !_isActive() || _pending.isEmpty) return null;
    final intent = _pending.values.single;
    return (
      operationId: intent.id,
      targetDocumentId: intent.mode == SaveMode.update
          ? intent.document.id
          : null,
      draft: intent.document,
      selection: intent.selection,
    );
  }

  @override
  Future<JobTrailSnapshot> loadSnapshot() {
    final epoch = ++_catalogEpoch;
    return _call('pdf_snapshot', () => const {}, (raw) {
      final snapshot = _decodeSnapshot(raw);
      final documents = {for (final item in snapshot.documents) item.id: item};
      final catalog = <String, _PdfCatalogEntry>{};
      for (final row in JobTrailWire.rows(
        JobTrailWire.object(raw),
        'pdf_files',
      )) {
        final id = JobTrailWire.uuid(row['document_id']);
        final revision = JobTrailWire.positiveInt(row['revision']);
        if (catalog.containsKey(id) || documents[id]?.revision != revision) {
          throw const FormatException('PDF pointer does not match snapshot');
        }
        catalog[id] = (pointer: _pointer(row), revision: revision);
      }
      if (epoch == _catalogEpoch) _catalog = Map.unmodifiable(catalog);
      return snapshot;
    }, write: false);
  }

  static _PdfPointer _pointer(WireObject row) {
    final size = JobTrailWire.positiveInt(row['bytes']);
    final digest = JobTrailWire.text(row['sha256']);
    if (size > PdfSelection.maxBytes ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
      throw const FormatException('invalid file attestation');
    }
    return (
      generation: JobTrailWire.uuid(row['generation']),
      size: size,
      sha256: digest,
    );
  }

  @override
  DocumentFile? fileFor(AppDocument document) {
    if (_disposed || !_isActive()) return null;
    final entry = _catalog[document.id];
    if (entry == null || entry.revision != document.revision) return null;
    return (
      documentId: document.id,
      generation: entry.pointer.generation,
      name: document.fileName,
      size: entry.pointer.size,
    );
  }

  Future<_PdfPointer?> _readPointer(String id) => _call(
    'pdf_current',
    () => {'p_document': JobTrailWire.uuid(id)},
    (raw) => raw == null ? null : _pointer(JobTrailWire.object(raw)),
    write: false,
  );

  @override
  Future<Uint8List> readFile(DocumentFile file) async {
    _checkScope();
    final expected = _catalog[file.documentId]?.pointer;
    if (expected == null ||
        expected.generation != file.generation ||
        expected.size != file.size) {
      throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
    }
    final bytes = await _transport.read(file.documentId);
    _checkScope();
    if (bytes.length != expected.size ||
        sha256.convert(bytes).toString() != expected.sha256 ||
        await _readPointer(file.documentId) != expected ||
        _catalog[file.documentId]?.pointer != expected) {
      throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
    }
    _checkScope();
    return bytes.asUnmodifiableView();
  }

  @override
  Future<DocumentReceipt> savePdf(
    AppDocument document,
    SaveMode mode,
    PdfSelection selection, {
    int? expectedRevision,
  }) async {
    _checkScope();
    if (_writing || _pending.isNotEmpty) {
      throw const RepositoryFailure(RepositoryIssue.busy);
    }
    final bytes = selection.bytes;
    if (bytes.length < 5 ||
        bytes.length > PdfSelection.maxBytes ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-' ||
        !selection.name.toLowerCase().endsWith('.pdf') ||
        (mode == SaveMode.create
            ? expectedRevision != null
            : (expectedRevision ?? 0) < 1)) {
      throw const RepositoryFailure(RepositoryIssue.validation);
    }
    final intent = _PdfIntent(document, mode, selection, expectedRevision);
    _pending[intent.id] = intent;
    return _run(intent, () async {
      await _reserve(intent);
      return _advance(intent, 'pending_upload');
    });
  }

  Future<void> _reserve(_PdfIntent intent) =>
      _call('pdf_reserve', () => intent.reservation, (raw) {
        final result = JobTrailWire.object(raw);
        _matchingId(result['operation_id'], intent.id);
        JobTrailWire.instant(result['expires_at']);
        intent.reservationConfirmed = true;
      });

  Future<WireObject?> _operation(_PdfIntent intent) => _call(
    'pdf_operation',
    () => {'p_operation': intent.id},
    (raw) => raw == null ? null : JobTrailWire.object(raw),
    write: false,
  );

  Future<WireObject> _finalize(_PdfIntent intent) => _call(
    'pdf_finalize',
    () => {'p_operation': intent.id},
    JobTrailWire.object,
  );

  _PdfIntent _intent(String operationId) {
    _checkScope();
    final intent = _pending[operationId];
    if (intent == null) {
      throw const RepositoryFailure(RepositoryIssue.unavailable);
    }
    return intent;
  }

  RepositoryFailure _terminalFailure(Object? code) =>
      RepositoryFailure(switch (code) {
        'invalid_pdf' || 'expired' => RepositoryIssue.validation,
        'JT001' => RepositoryIssue.unavailable,
        'JT002' => RepositoryIssue.revisionConflict,
        'JT004' => RepositoryIssue.createConflict,
        'candidate_changed' => RepositoryIssue.documentUnavailable,
        _ => RepositoryIssue.unexpected,
      });

  DocumentReceipt _receipt(
    WireObject row,
    _PdfIntent intent, {
    required bool replayed,
  }) {
    try {
      final revision = JobTrailWire.positiveInt(row['revision']);
      if (revision != (intent.expectedRevision ?? 0) + 1) {
        throw const FormatException('binary receipt revision');
      }
      JobTrailWire.uuid(row['generation']);
      return (
        id: _matchingId(row['document_id'], intent.document.id),
        revision: revision,
        updatedAt: JobTrailWire.instant(row['updated_at']),
        replayed: replayed,
      );
    } on FormatException {
      throw PdfOperationUncertain(intent.id, RepositoryIssue.unexpected);
    }
  }

  @override
  Future<PdfOperationCheck> checkPdfOperation(String operationId) async {
    final intent = _intent(operationId);
    if (_writing) throw const RepositoryFailure(RepositoryIssue.busy);
    final current = await _operation(intent);
    _checkScope();
    switch (current?['state']) {
      case 'committed':
        final receipt = _receipt(current!, intent, replayed: true);
        _pending.remove(intent.id);
        return (receipt: receipt, canResume: false);
      case 'failed':
      case 'expired':
        _pending.remove(intent.id);
        throw _terminalFailure(current?['code'] ?? 'expired');
      case 'pending_upload':
      case 'uploaded':
      case 'validated':
        return (receipt: null, canResume: true);
      case null:
        return (receipt: null, canResume: !intent.reservationConfirmed);
      default:
        throw PdfOperationUncertain(intent.id, RepositoryIssue.unexpected);
    }
  }

  @override
  Future<DocumentReceipt> resumePdfOperation(String operationId) {
    final intent = _intent(operationId);
    if (_writing) throw const RepositoryFailure(RepositoryIssue.busy);
    return _run(intent, () async {
      // Explicit retry still checks the journal before another dispatch.
      final latest = await _operation(intent);
      switch (latest?['state']) {
        case 'committed':
          return _receipt(latest!, intent, replayed: true);
        case 'failed':
        case 'expired':
          throw _terminalFailure(latest?['code'] ?? 'expired');
        case 'pending_upload':
        case 'uploaded':
        case 'validated':
          return _advance(intent, latest!['state'] as String);
        case null:
          if (!intent.reservationConfirmed) {
            await _reserve(intent); // Same immutable reservation only.
            return _advance(intent, 'pending_upload');
          }
      }
      throw PdfOperationUncertain(intent.id, RepositoryIssue.unexpected);
    });
  }

  Future<DocumentReceipt> _advance(_PdfIntent intent, String state) async {
    if (state != 'validated') {
      _checkScope();
      try {
        await _transport.stage(intent.id, intent.selection.bytes);
      } on RepositoryFailure catch (error) {
        // Even validation/timeout responses may race with authoritative state.
        // Recovery always starts with the read-only operation RPC.
        throw PdfOperationUncertain(intent.id, error.issue);
      }
      _checkScope();
    }
    final result = await _finalize(intent);
    return switch (result['state']) {
      'committed' => _receipt(result, intent, replayed: false),
      'failed' => throw _terminalFailure(result['code']),
      _ => throw PdfOperationUncertain(intent.id, RepositoryIssue.unexpected),
    };
  }

  Future<DocumentReceipt> _run(
    _PdfIntent intent,
    Future<DocumentReceipt> Function() action,
  ) async {
    _writing = true;
    try {
      final receipt = await action();
      _checkScope();
      _pending.remove(intent.id);
      return receipt;
    } on PdfOperationUncertain {
      rethrow;
    } on RepositoryFailure catch (error) {
      if (error.writeOutcomeUnknown ||
          error.issue == RepositoryIssue.network ||
          error.issue == RepositoryIssue.authentication ||
          error.issue == RepositoryIssue.forbidden ||
          error.issue == RepositoryIssue.busy) {
        throw PdfOperationUncertain(intent.id, error.issue);
      }
      _pending.remove(intent.id);
      rethrow;
    } finally {
      _writing = false;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    super.dispose();
    _transport.close();
    _catalog = const {};
    _pending.clear();
  }
}
