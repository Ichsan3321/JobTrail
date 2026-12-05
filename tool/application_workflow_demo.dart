import 'package:flutter/material.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';

import '../test/support/fake_jobtrail_repository.dart';
import 'auth_home_demo.dart' show OfflineAuth, demoSnapshot;

/// A local entry point exercising the real routes with account-scoped fixtures.
void main() {
  final query = Uri.base.queryParameters;
  final view = query['view'] ?? 'login';
  final longText = query['long'] == '1';
  final scenario = _WorkflowFixture(
    query['write'],
    seed: demoSnapshot(empty: view == 'empty', longText: longText),
    view: view,
  );
  runApp(
    JobTrailApp(
      authProvider: OfflineAuth(view: view, longText: longText),
      repositoryFactory: (_) => scenario.newRepository(),
      disposeSessionProvider: true,
    ),
  );
}

class _WorkflowFixture {
  _WorkflowFixture(this._firstWrite, {required this.seed, required this.view});

  final JobTrailSnapshot seed;
  final String view;
  final String? _firstWrite;

  FakeJobTrailRepository newRepository() {
    final applications = {
      for (final app in seed.applications)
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

    return FakeJobTrailRepository(() async {
        readCount++;
        await Future<void>.delayed(
          Duration(
            milliseconds: view == 'loading' && readCount == 1 ? 4500 : 240,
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
          agendas: seed.agendas.where(
            (agenda) => applications.containsKey(agenda.applicationId),
          ),
          documents: seed.documents,
          history: history,
          applicationRevisions: revisions,
          hasEntityRevisions: seed.hasEntityRevisions,
        );
      })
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
      ..applicationDelete = (id, revision) async {
        await beforeWrite();
        checkRevision(id, revision);
        applications.remove(id);
        revisions.remove(id);
        history.removeWhere((event) => event.applicationId == id);
        afterWrite();
        return id;
      };
  }
}
