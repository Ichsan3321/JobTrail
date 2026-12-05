import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/mock_data.dart';
import 'package:jobtrail/models/agenda.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';
import 'package:jobtrail/screens/auth/auth_provider.dart';

import '../test/support/fake_jobtrail_repository.dart';

/// Standalone offline entry point. The production entry point does not import it.
void main() {
  final query = Uri.base.queryParameters;
  final provider = OfflineAuth(
    view: query['view'] ?? 'login',
    longText: query['long'] == '1',
  );
  runApp(
    JobTrailApp(
      authProvider: provider,
      disposeSessionProvider: true,
      repositoryFactory: (_) =>
          demoRepository(provider.view, longText: provider.longText),
    ),
  );
}

class OfflineAuth implements GoogleOAuthProvider {
  OfflineAuth({
    required this.view,
    this.longText = false,
    this.alternateAccount = false,
  }) {
    _session = switch (view) {
      'home' || 'loading' || 'empty' || 'error' || 'cached-error' => _signedIn,
      'recovery' => AuthSession.recovery(
        'offline-nara',
        DateTime.now().add(const Duration(hours: 1)),
      ),
      'invalid' => const AuthSession.signedOut(issue: AuthIssue.invalidLink),
      'session-error' => const AuthSession.error(AuthIssue.network),
      _ => const AuthSession.signedOut(),
    };
  }

  final String view;
  final bool longText;
  final bool alternateAccount;
  final _sessions = StreamController<AuthSession>.broadcast();
  late AuthSession _session;

  AuthSession get _signedIn => AuthSession.authenticated(
    'offline-nara',
    DateTime.now().add(const Duration(hours: 1)),
    sessionId: 'fictional-local-session',
    displayName: longText
        ? 'Nara Azzahra Kartika Maharani Putri Adiprasetya'
        : 'Nara',
    email: longText
        ? 'nara.azzahra.kartika.maharani.putri.adiprasetya@example.invalid'
        : 'nara@example.invalid',
  );

  void _emit(AuthSession value) {
    _session = value;
    if (!_sessions.isClosed) _sessions.add(value);
  }

  @override
  Stream<AuthSession> get sessionChanges => _sessions.stream;

  @override
  Future<AuthSession> readSession() async {
    if (view == 'splash') {
      await Future<void>.delayed(const Duration(seconds: 8));
    }
    return _session;
  }

  @override
  Future<bool> restoreSession() async =>
      _session.phase == AuthPhase.authenticated;

  @override
  bool get canSignInWithGoogle => view != 'google-unavailable';

  @override
  Future<void> signInWithGoogle() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (view == 'google-cancel') throw AuthIssue.googleCancelled;
    if (view == 'google-error') throw AuthIssue.googleFailed;
    _emit(_signedIn);
  }

  @override
  Future<void> signIn(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (view == 'invalid-login') throw AuthIssue.invalidCredentials;
    if (view == 'unconfirmed') throw AuthIssue.emailUnconfirmed;
    _emit(
      alternateAccount && email.toLowerCase() == 'raka@example.invalid'
          ? AuthSession.authenticated(
              'offline-raka',
              DateTime.now().add(const Duration(hours: 1)),
              sessionId: 'fictional-second-session',
              displayName: 'Raka',
              email: 'raka@example.invalid',
            )
          : _signedIn,
    );
  }

  @override
  Future<void> register(String name, String email, String password) async {}

  @override
  Future<void> sendReset(String email) async {}

  @override
  Future<void> resendVerification(String email) async {}

  @override
  Future<void> setPassword(String password) => signOut();

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    _emit(const AuthSession.signedOut());
  }

  @override
  void dispose() {
    unawaited(_sessions.close());
  }
}

FakeJobTrailRepository demoRepository(String view, {bool longText = false}) {
  var readCount = 0;
  return FakeJobTrailRepository(() async {
    readCount++;
    await Future<void>.delayed(
      Duration(
        milliseconds: readCount == 1 && view == 'loading'
            ? 6500
            : readCount == 1
            ? 350
            : 1600,
      ),
    );
    if ((view == 'error' && readCount == 1) ||
        (view == 'cached-error' && readCount == 2)) {
      throw const RepositoryFailure(RepositoryIssue.network);
    }
    return demoSnapshot(empty: view == 'empty', longText: longText);
  });
}

JobTrailSnapshot demoSnapshot({bool empty = false, bool longText = false}) {
  final records = [
    (
      'lentera',
      'Lentera Tech',
      'Frontend Developer Intern',
      18,
      RecruitmentStatus.applied,
    ),
    (
      'nusa',
      'Nusa Digital',
      'UI/UX Designer Intern',
      16,
      RecruitmentStatus.interview,
    ),
    (
      'studio',
      'Studio Reka',
      'Product Design Intern',
      14,
      RecruitmentStatus.test,
    ),
    (
      'arunika',
      'Arunika Finance',
      'Business Analyst Intern',
      11,
      RecruitmentStatus.screening,
    ),
    (
      'aksara',
      'Aksara Data',
      'Data Analyst Intern',
      10,
      RecruitmentStatus.offering,
    ),
    (
      'ruang',
      'Ruang Media',
      'Content Strategist Intern',
      7,
      RecruitmentStatus.applied,
    ),
    (
      'sagara',
      'Sagara Labs',
      'Quality Assurance Intern',
      5,
      RecruitmentStatus.screening,
    ),
    (
      'cakra',
      'Cakra Studio',
      'Research Assistant Intern',
      2,
      RecruitmentStatus.rejected,
    ),
  ];
  final applications = [
    if (!empty)
      for (final (id, company, position, day, status) in records)
        Application(
          id: id,
          company: longText && id == 'nusa'
              ? 'Nusa Digital Solusi Teknologi dan Riset Nusantara'
              : company,
          position: longText && id == 'nusa'
              ? 'User Experience Research and Service Design Internship Program'
              : position,
          source: 'Situs perusahaan',
          appliedAt: DateTime.utc(2026, 11, day),
          status: status,
          location: 'Jakarta',
          workType: WorkType.hybrid,
        ),
  ];
  return JobTrailSnapshot(
    referenceDate: DateTime.utc(2026, 11, 19),
    referenceInstantUtc: DateTime.utc(2026, 11, 19, 2),
    applications: applications,
    agendas: [
      if (!empty) ...[
        Agenda(
          id: 'nusa-interview',
          applicationId: 'nusa',
          type: AgendaType.interview,
          scheduledAt: DateTime.utc(2026, 11, 20, 3),
          locationOrLink: 'Google Meet (demo)',
        ),
        Agenda(
          id: 'studio-test',
          applicationId: 'studio',
          type: AgendaType.test,
          scheduledAt: DateTime.utc(2026, 11, 21, 6),
          locationOrLink: 'Tautan dikirim lewat email',
        ),
      ],
    ],
    documents: empty ? [] : MockData.documents,
    history: [
      for (final app in applications)
        StatusHistory(
          id: '${app.id}-status',
          applicationId: app.id,
          status: app.status,
          changedAt: app.appliedAt.add(const Duration(hours: 4)),
        ),
    ],
    applicationRevisions: {for (final app in applications) app.id: 1},
  );
}
