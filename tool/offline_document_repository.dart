import 'package:flutter/foundation.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/models/app_document.dart';

import '../test/support/fake_jobtrail_repository.dart';

typedef _Attachment = ({DocumentFile file, Uint8List bytes});

/// In-memory binary and metadata transactions for a single demo session.
class OfflineDocumentRepository extends FakeJobTrailRepository
    implements DocumentBinaryRepository {
  OfflineDocumentRepository(
    super.read, {
    required Iterable<AppDocument> documents,
    required Map<String, PdfSelection> files,
    required this.isLinked,
    this.failReplacement = false,
  }) {
    for (final document in documents) {
      final pdf = files[document.id];
      _documents[document.id] = _atRevision(document, 1, pdf?.name);
      if (pdf != null) _files[document.id] = _attachment(document.id, pdf);
    }
  }

  final bool Function(String id) isLinked;
  bool failReplacement;
  final _documents = <String, AppDocument>{};
  final _files = <String, _Attachment>{};
  final _visibleFiles = <String, _Attachment>{};
  final _visibleDocuments = <String, AppDocument>{};
  final _creates = <String, AppDocument>{};

  List<AppDocument> publishDocuments() {
    _checkActive();
    _visibleFiles
      ..clear()
      ..addAll(_files);
    _visibleDocuments
      ..clear()
      ..addAll(_documents);
    return _documents.values.toList();
  }

  void _checkActive() {
    if (disposed) throw const RepositoryFailure(RepositoryIssue.authentication);
  }

  @override
  DocumentFile? fileFor(AppDocument document) {
    if (disposed || !identical(_visibleDocuments[document.id], document)) {
      return null;
    }
    return _visibleFiles[document.id]?.file;
  }

  @override
  Future<Uint8List> readFile(DocumentFile file) async {
    _checkActive();
    final attachment = _visibleFiles[file.documentId];
    if (attachment == null || attachment.file != file) {
      throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
    }
    return attachment.bytes;
  }

  @override
  Future<DocumentReceipt> savePdf(
    AppDocument document,
    SaveMode mode,
    PdfSelection selection, {
    int? expectedRevision,
  }) async {
    _checkActive();
    if (selection.bytes.length > PdfSelection.maxBytes ||
        selection.bytes.length < 5 ||
        !listEquals(selection.bytes.sublist(0, 5), const [
          37,
          80,
          68,
          70,
          45,
        ])) {
      throw const RepositoryFailure(RepositoryIssue.validation);
    }
    if (mode == SaveMode.create) {
      final previous = _creates[document.id];
      if (previous != null) {
        final attachment = _files[document.id];
        if (!_sameMetadata(previous, document) ||
            attachment?.file.name != selection.name ||
            !listEquals(attachment?.bytes, selection.bytes)) {
          throw const RepositoryFailure(RepositoryIssue.createConflict);
        }
        return _receipt(previous, replayed: true);
      }
    } else {
      _checkRevision(document.id, expectedRevision);
      if (failReplacement) {
        failReplacement = false;
        throw const RepositoryFailure(RepositoryIssue.unexpected);
      }
    }
    final updated = _atRevision(
      document,
      (expectedRevision ?? 0) + 1,
      selection.name,
    );
    _documents[document.id] = updated;
    _files[document.id] = _attachment(document.id, selection);
    if (mode == SaveMode.create) {
      _creates[document.id] = updated;
    }
    return _receipt(updated);
  }

  @override
  Future<DocumentReceipt> saveDocument(
    AppDocument document,
    SaveMode mode, {
    int? expectedRevision,
  }) async {
    _checkActive();
    if (mode == SaveMode.create) {
      throw const RepositoryFailure(RepositoryIssue.validation);
    }
    _checkRevision(document.id, expectedRevision);
    final updated = _atRevision(
      document,
      expectedRevision! + 1,
      _files[document.id]?.file.name,
    );
    _documents[document.id] = updated;
    return _receipt(updated);
  }

  @override
  Future<String> deleteDocument(String id, int expectedRevision) async {
    _checkActive();
    _checkRevision(id, expectedRevision);
    if (isLinked(id)) {
      throw const RepositoryFailure(RepositoryIssue.documentInUse);
    }
    _documents.remove(id);
    _files.remove(id);
    return id;
  }

  void _checkRevision(String id, int? expected) {
    final current = _documents[id];
    if (current == null) {
      throw const RepositoryFailure(RepositoryIssue.documentUnavailable);
    }
    if (expected == null || current.revision != expected) {
      throw const RepositoryFailure(RepositoryIssue.revisionConflict);
    }
  }

  @override
  void dispose() {
    _documents.clear();
    _files.clear();
    _visibleDocuments.clear();
    _visibleFiles.clear();
    _creates.clear();
    super.dispose();
  }
}

_Attachment _attachment(String id, PdfSelection selection) => (
  file: (
    documentId: id,
    generation: newRecordId(),
    name: selection.name,
    size: selection.bytes.length,
  ),
  bytes: selection.bytes,
);

AppDocument _atRevision(AppDocument doc, int revision, String? name) =>
    AppDocument(
      id: doc.id,
      title: doc.title,
      category: doc.category,
      fileName: name ?? doc.fileName,
      version: doc.version,
      notes: doc.notes,
      updatedAt: doc.updatedAt,
      revision: revision,
    );

DocumentReceipt _receipt(AppDocument doc, {bool replayed = false}) => (
  id: doc.id,
  revision: doc.revision,
  updatedAt: doc.updatedAt,
  replayed: replayed,
);

bool _sameMetadata(AppDocument a, AppDocument b) =>
    a.title == b.title &&
    a.category == b.category &&
    a.fileName == b.fileName &&
    a.version == b.version &&
    a.notes == b.notes;
