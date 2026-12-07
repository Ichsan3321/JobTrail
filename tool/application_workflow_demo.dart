import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jobtrail/models/app_document.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/models/agenda.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';

import 'offline_document_repository.dart';
import 'frozen_v2_fixture.dart';
import 'auth_home_demo.dart' show OfflineAuth, demoSnapshot;

/// A local entry point exercising the real routes with account-scoped fixtures.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final query = Uri.base.queryParameters;
  final view = query['view'] ?? 'login';
  final longText = query['long'] == '1';
  final useFrozenFixture = query['fixture'] == 'figma';
  final sampleFiles = <String, PdfSelection>{};
  for (final (id, name) in [
    ('doc-cv', 'cv-nara.pdf'),
    ('doc-portfolio', 'portofolio-riset.pdf'),
  ]) {
    try {
      final data = await rootBundle.load('fixtures/$name');
      sampleFiles[id] = PdfSelection(
        name,
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } on FlutterError {
      // The demo still works without seeded attachments.
    }
  }
  final scenario = _WorkflowFixture(
    query['write'],
    seed: useFrozenFixture && view != 'empty'
        ? frozenV2Snapshot()
        : demoSnapshot(empty: view == 'empty', longText: longText),
    useFrozenFixture: useFrozenFixture,
    view: view,
    longText: longText,
    sampleFiles: useFrozenFixture ? const {} : sampleFiles,
    fileScenario: query['files'],
  );
  runApp(
    JobTrailApp(
      authProvider: OfflineAuth(
        view: view,
        longText: longText,
        alternateAccount: true,
      ),
      repositoryFactory: (userId) => scenario.newRepository(userId),
      disposeSessionProvider: true,
    ),
  );
}

class _WorkflowFixture {
  _WorkflowFixture(
    this._firstWrite, {
    required this.seed,
    required this.view,
    required this.longText,
    required this.sampleFiles,
    required this.useFrozenFixture,
    this.fileScenario,
  });

  final JobTrailSnapshot seed;
  final String view;
  final bool longText;
  final String? _firstWrite;
  final Map<String, PdfSelection> sampleFiles;
  final String? fileScenario;
  final bool useFrozenFixture;

  OfflineDocumentRepository newRepository(String userId) {
    final alternate = userId != 'offline-nara';
    final applications = {
      for (final app in alternate ? const <Application>[] : seed.applications)
        app.id: app.id == 'nusa'
            ? Application(
                id: app.id,
                company: app.company,
                position: app.position,
                source: app.source,
                appliedAt: app.appliedAt,
                status: app.status,
                location: app.location,
                workType: app.workType,
                notes:
                    'Siapkan portofolio dan ringkasan riset sebelum wawancara.',
                documentIds: ['doc-cv'],
              )
            : app,
    };
    final revisions = {...seed.applicationRevisions};
    final history = [
      if (applications['nusa'] case final nusa?)
        StatusHistory(
          id: 'nusa-applied',
          applicationId: nusa.id,
          status: RecruitmentStatus.applied,
          changedAt: DateTime.utc(2026, 11, 16, 2),
        ),
      ...seed.history,
    ];
    final agendas = {
      for (final entry in seed.agendas)
        entry.id: Agenda(
          id: entry.id,
          applicationId: entry.applicationId,
          type: entry.type,
          scheduledAt: entry.scheduledAt,
          locationOrLink: longText && entry.id == 'nusa-interview'
              ? 'Ruang Rapat Nusantara, Gedung Kolaborasi Karier Lantai 12, Jakarta Selatan'
              : entry.locationOrLink,
          notes: entry.notes,
          revision: 1,
        ),
    };
    final agendaCreates = <String, Agenda>{};
    final createReceipts = <String, int>{};
    var readCount = 0;
    var writeFailure = _firstWrite;
    var failedReloads = 0;

    Future<void> beforeWrite() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    void record(Application application) {
      history.insert(
        0,
        StatusHistory(
          id: newRecordId(),
          applicationId: application.id,
          status: application.status,
          changedAt: seed.referenceInstantUtc,
        ),
      );
    }

    Application checkRevision(String id, int revision) {
      final application = applications[id];
      if (application == null || revisions[id] != revision) {
        throw const RepositoryFailure(RepositoryIssue.revisionConflict);
      }
      if (writeFailure == 'conflict') {
        writeFailure = null;
        revisions[id] = revision + 1;
        throw const RepositoryFailure(RepositoryIssue.revisionConflict);
      }
      return application;
    }

    Agenda atRevision(Agenda agenda, int revision) => Agenda(
      id: agenda.id,
      applicationId: agenda.applicationId,
      type: agenda.type,
      scheduledAt: agenda.scheduledAt,
      locationOrLink: agenda.locationOrLink,
      notes: agenda.notes,
      revision: revision,
    );

    void checkAgendaRevision(String id, int? expected) {
      final stored = agendas[id];
      if (stored == null) {
        throw const RepositoryFailure(RepositoryIssue.unavailable);
      }
      if (stored.revision != expected || writeFailure == 'conflict') {
        if (writeFailure == 'conflict') {
          writeFailure = null;
          agendas[id] = atRevision(stored, stored.revision! + 1);
        }
        throw const RepositoryFailure(RepositoryIssue.revisionConflict);
      }
    }

    void afterWrite() {
      if (writeFailure == 'receipt') {
        writeFailure = null;
        failedReloads = 1;
      } else if (writeFailure == 'uncertain') {
        writeFailure = null;
        throw const RepositoryFailure(
          RepositoryIssue.network,
          writeOutcomeUnknown: true,
        );
      }
    }

    late final OfflineDocumentRepository repository;
    repository =
        OfflineDocumentRepository(
            () async {
              readCount++;
              await Future<void>.delayed(
                Duration(
                  milliseconds: view == 'loading' && readCount == 1
                      ? 4500
                      : 240,
                ),
              );
              if (failedReloads > 0 || (view == 'error' && readCount == 1)) {
                if (failedReloads > 0) failedReloads--;
                throw const RepositoryFailure(RepositoryIssue.network);
              }
              return JobTrailSnapshot(
                referenceDate: seed.referenceDate,
                referenceInstantUtc: seed.referenceInstantUtc,
                applications: applications.values,
                agendas: agendas.values.where(
                  (agenda) => applications.containsKey(agenda.applicationId),
                ),
                documents: repository.publishDocuments(),
                history: history,
                applicationRevisions: revisions,
                hasEntityRevisions: true,
              );
            },
            documents: [
              if (!alternate) ...seed.documents,
              if (!alternate && view != 'empty' && !useFrozenFixture)
                AppDocument(
                  id: 'doc-legacy',
                  title: 'CV awal magang',
                  category: DocumentCategory.cvResume,
                  fileName: 'cv-awal.pdf',
                  version: '1.0',
                  updatedAt: seed.referenceDate.subtract(
                    const Duration(days: 9),
                  ),
                ),
              if (!alternate && fileScenario == 'errors')
                AppDocument(
                  id: 'doc-corrupt',
                  title: 'Dokumen rusak',
                  category: DocumentCategory.portfolio,
                  fileName: 'rusak.pdf',
                  version: '1.0',
                  updatedAt: seed.referenceDate,
                ),
            ],
            files: {
              if (!alternate) ...sampleFiles,
              if (!alternate && fileScenario == 'errors')
                'doc-corrupt': PdfSelection(
                  'rusak.pdf',
                  Uint8List.fromList('%PDF-1.7 broken'.codeUnits),
                ),
            },
            isLinked: (id) =>
                applications.values.any((app) => app.documentIds.contains(id)),
            failReplacement: fileScenario == 'fail-replace',
          )
          ..create = (id, draft) async {
            await beforeWrite();
            if (createReceipts[id] case final receipt?) {
              return (id: id, revision: receipt, replayed: true);
            }
            final application = Application.fromDraft(id, draft);
            applications[id] = application;
            revisions[id] = createReceipts[id] = 1;
            record(application);
            afterWrite();
            return (id: id, revision: 1, replayed: false);
          }
          ..applicationUpdate = (id, revision, draft) async {
            await beforeWrite();
            final previous = checkRevision(id, revision);
            final application = Application.fromDraft(id, draft);
            applications[id] = application;
            revisions[id] = revision + 1;
            if (application.status != previous.status) record(application);
            afterWrite();
            return (id: id, revision: revision + 1);
          }
          ..status = (id, revision, status) async {
            await beforeWrite();
            final previous = checkRevision(id, revision);
            final application = Application.fromDraft(
              id,
              previous.withStatus(status),
            );
            applications[id] = application;
            revisions[id] = revision + 1;
            if (status != previous.status) record(application);
            afterWrite();
            return (id: id, revision: revision + 1);
          }
          ..agendaSave = (agenda, mode, expected) async {
            await beforeWrite();
            if (!applications.containsKey(agenda.applicationId)) {
              throw const RepositoryFailure(RepositoryIssue.unavailable);
            }
            if (mode == SaveMode.create) {
              if (agendaCreates[agenda.id] case final existing?) {
                if (existing.applicationId != agenda.applicationId ||
                    existing.type != agenda.type ||
                    existing.scheduledAt != agenda.scheduledAt ||
                    existing.locationOrLink != agenda.locationOrLink ||
                    existing.notes != agenda.notes) {
                  throw const RepositoryFailure(RepositoryIssue.createConflict);
                }
                return (
                  id: agenda.id,
                  revision: existing.revision,
                  replayed: true,
                );
              }
              final created = atRevision(agenda, 1);
              agendas[agenda.id] = agendaCreates[agenda.id] = created;
              afterWrite();
              return (
                id: created.id,
                revision: created.revision,
                replayed: false,
              );
            }
            checkAgendaRevision(agenda.id, expected);
            final updated = atRevision(agenda, expected! + 1);
            agendas[updated.id] = updated;
            afterWrite();
            return (
              id: updated.id,
              revision: updated.revision,
              replayed: false,
            );
          }
          ..agendaDelete = (id, expected) async {
            await beforeWrite();
            checkAgendaRevision(id, expected);
            agendas.remove(id);
            afterWrite();
            return id;
          }
          ..applicationDelete = (id, revision) async {
            await beforeWrite();
            checkRevision(id, revision);
            applications.remove(id);
            revisions.remove(id);
            agendas.removeWhere((_, agenda) => agenda.applicationId == id);
            history.removeWhere((event) => event.applicationId == id);
            afterWrite();
            return id;
          };
    return repository;
  }
}
