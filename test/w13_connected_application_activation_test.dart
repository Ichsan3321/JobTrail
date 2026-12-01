import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';
import 'package:jobtrail/screens/application_form/application_form_screen.dart';
import 'package:jobtrail/screens/auth/auth_provider.dart';
import 'package:jobtrail/screens/detail/application_detail_screen.dart';
import 'package:jobtrail/widgets/app_button.dart';
import 'package:jobtrail/widgets/app_shell.dart';

import 'jobtrail_persistence_test.dart' show TestSession, failsWith, mount;
import 'support/fake_jobtrail_repository.dart';

const _target = '10000000-0000-4000-8000-000000000021';
const _other = '10000000-0000-4000-8000-000000000022';
const _company = 'Integration Studio';
const _updated = 'Persisted edit';
const _homeAdd = ValueKey('home-add');
const _boardAdd = ValueKey('board-add');
final _form = find.byType(ApplicationFormScreen);
final _detail = find.byType(ApplicationDetailScreen);
final _edit = find.byTooltip('Edit Lamaran');
final _editButton = find.ancestor(of: _edit, matching: find.byType(IconButton));

typedef _Create = ({String id, ApplicationDraft draft});
typedef _Update = ({String id, int revision, ApplicationDraft draft});

class _Repository extends FakeJobTrailRepository {
  _Repository({bool populated = false})
    : super(() => throw StateError('Read')) {
    read = snapshot;
    if (populated) insert(_target, _draft(), 7);
  }

  final applications = <String, Application>{};
  final revisions = <String, int>{};
  final initialHistory = <String, StatusHistory>{};
  final creates = <_Create>[];
  final updates = <_Update>[];
  FutureOr<ApplicationCreateReceipt> Function(_Create)? onCreate;
  FutureOr<ApplicationReceipt> Function(_Update)? onUpdate;

  void insert(String id, ApplicationDraft draft, int revision) {
    applications[id] = Application.fromDraft(id, draft);
    revisions[id] = revision;
  }

  JobTrailSnapshot snapshot() => JobTrailSnapshot(
    referenceDate: DateTime.utc(2026, 11, 24),
    referenceInstantUtc: DateTime.utc(2026, 11, 24, 2),
    applications: applications.values,
    agendas: const [],
    documents: const [],
    history: initialHistory.values,
    applicationRevisions: revisions,
  );

  ApplicationCreateReceipt commitCreate(_Create call) {
    insert(call.id, call.draft, 1);
    initialHistory[call.id] = StatusHistory(
      id: 'created-${call.id}',
      applicationId: call.id,
      status: call.draft.status,
      changedAt: DateTime.utc(2026, 11, 24, 2),
    );
    return (id: call.id, revision: 1, replayed: false);
  }

  ApplicationReceipt commitUpdate(_Update call) {
    if (revisions[call.id] != call.revision) {
      throw const RepositoryFailure(RepositoryIssue.revisionConflict);
    }
    final revision = call.revision + 1;
    insert(call.id, call.draft, revision);
    return (id: call.id, revision: revision);
  }

  @override
  Future<ApplicationCreateReceipt> createApplication(
    String id,
    ApplicationDraft draft,
  ) async {
    final call = (id: id, draft: draft);
    creates.add(call);
    return onCreate?.call(call) ?? commitCreate(call);
  }

  @override
  Future<ApplicationReceipt> updateApplication(
    String id,
    int revision,
    ApplicationDraft draft,
  ) async {
    final call = (id: id, revision: revision, draft: draft);
    updates.add(call);
    return onUpdate?.call(call) ?? commitUpdate(call);
  }
}

ApplicationDraft _draft([String company = _company]) => ApplicationDraft(
  company: company,
  position: 'Frontend Intern',
  source: 'LinkedIn',
  appliedAt: DateTime.utc(2026, 11, 24),
  status: RecruitmentStatus.applied,
  location: 'Bandung',
  workType: WorkType.onSite,
);

class _Session extends TestSession {
  String sessionId = 'application-session-a';
  Duration lifetime = const Duration(hours: 1);

  @override
  AuthSession signedIn(String owner) => AuthSession.authenticated(
    owner,
    DateTime.now().add(lifetime),
    sessionId: sessionId,
  );
}

AppNavigation _navigation(WidgetTester tester) =>
    tester.widget<AppShell>(find.byType(AppShell)).navigation;

Future<AppNavigation> _mount(
  WidgetTester tester,
  _Repository repository, {
  _Session? session,
  AccountRepositoryFactory? factory,
}) async {
  await mount(tester, session ?? _Session(), factory ?? (_) => repository);
  await tester.pumpAndSettle();
  return _navigation(tester);
}

Future<void> _add(
  WidgetTester tester, {
  AppTab tab = AppTab.home,
  String? boardQuery,
}) async {
  if (tab == AppTab.board) {
    await tester.tap(find.byKey(const ValueKey('nav-board')));
    await tester.pumpAndSettle();
  }
  if (boardQuery != null) {
    await tester.enterText(
      find.byKey(const ValueKey('board-search')),
      boardQuery,
    );
    await tester.pumpAndSettle();
  }
  final add = find.byKey(tab == AppTab.home ? _homeAdd : _boardAdd);
  await tester.ensureVisible(add);
  await tester.tap(add);
  await tester.pumpAndSettle();
  expect(tester.widget<ApplicationFormScreen>(_form).applicationId, isNull);
}

Future<void> _fill(WidgetTester tester) async {
  for (final (index, value) in [
    (0, _company),
    (1, 'Frontend Intern'),
    (2, 'Bandung'),
  ]) {
    final field = find.byType(TextFormField).at(index);
    await tester.ensureVisible(field);
    await tester.enterText(field, value);
    await tester.pump();
  }
  await tester.ensureVisible(find.text('LinkedIn'));
  await tester.tap(find.text('LinkedIn'));
  await tester.pumpAndSettle();
}

Future<ModalRoute<dynamic>> _openDetail(
  WidgetTester tester,
  AppNavigation navigation, [
  String id = _target,
]) async {
  unawaited(navigation.openDetail(id));
  await tester.pumpAndSettle();
  return ModalRoute.of(tester.element(_detail))!;
}

Future<void> _editTarget(WidgetTester tester) async {
  await tester.tap(_edit);
  await tester.pumpAndSettle();
  expect(tester.widget<ApplicationFormScreen>(_form).applicationId, _target);
  await tester.enterText(find.byType(TextFormField).first, _updated);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _safeExit(WidgetTester tester) async {
  await _tap(tester, 'Batal');
  await _tap(tester, 'Kembali tanpa konfirmasi');
}

void _expectBoard(
  AppNavigation navigation,
  _Repository repository,
  String id, {
  required int reads,
}) {
  expect(repository.reads, reads);
  expect(navigation.selectedTab, AppTab.board);
  expect(navigation.savedBoardApplicationId, id);
  expect(navigation.store.applicationRevision(id), 1);
  expect(navigation.store.applicationById(id)?.company, _company);
  expect(find.byKey(ValueKey('application-$id')).hitTestable(), findsOneWidget);
  expect(_form, findsNothing);
}

void main() {
  for (final tab in [AppTab.home, AppTab.board]) {
    testWidgets(
      'connected ${tab.name} Add persists and reveals the receipt ID',
      (tester) async {
        final repo = _Repository(populated: tab == AppTab.board);
        final nav = await _mount(tester, repo);
        expect(nav.store.allowsLocalWrites, isFalse);
        if (tab == AppTab.home) expect(nav.store.phase, StorePhase.empty);
        await _add(
          tester,
          tab: tab,
          boardQuery: tab == AppTab.board ? 'Excludes both records' : null,
        );
        await _fill(tester);
        final pending = Completer<ApplicationCreateReceipt>();
        repo.onCreate = (_) => pending.future;

        final submit = tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Simpan Lamaran'),
            )
            .onPressed!;
        submit();
        submit();
        await tester.pumpAndSettle();
        expect(repo.creates, hasLength(1));
        expect(repo.updates, isEmpty);
        expect(repo.reads, 1);
        expect(nav.store.isMutating, isTrue);
        expect(nav.store.applicationById(repo.creates.single.id), isNull);

        final call = repo.creates.single;
        pending.complete(repo.commitCreate(call));
        await tester.pumpAndSettle();
        expect(repo.creates, hasLength(1));
        _expectBoard(nav, repo, call.id, reads: 2);
        if (tab == AppTab.board) {
          expect(
            nav.store.applicationById(_target)?.company,
            call.draft.company,
          );
          expect(nav.savedBoardApplicationId, isNot(_target));
        }
      },
    );
  }

  testWidgets(
    'connected Edit returns to its original Detail with persisted revision',
    (tester) async {
      final repo = _Repository(populated: true)
        ..insert(_other, _draft('Other'), 2);
      final nav = await _mount(tester, repo);
      final original = await _openDetail(tester, nav);
      await _editTarget(tester);
      await _tap(tester, 'Simpan Perubahan');

      expect(repo.creates, isEmpty);
      expect(repo.updates.single.id, _target);
      expect(repo.updates.single.revision, 7);
      expect(repo.reads, 2);
      expect(nav.store.applicationRevision(_target), 8);
      expect(nav.store.applicationRevision(_other), 2);
      expect(ModalRoute.of(tester.element(_detail)), same(original));
      expect(
        tester.widget<ApplicationDetailScreen>(_detail).applicationId,
        _target,
      );
      expect(find.text(_updated), findsOneWidget);
      expect(nav.savedBoardApplicationId, isNull);
      nav.showTab(AppTab.board);
      await tester.pumpAndSettle();
      expect(find.text(_updated), findsOneWidget);
    },
  );

  testWidgets(
    'refresh, retained error and a pending mutation disable Add and Edit',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final repo = _Repository(populated: true);
      final nav = await _mount(tester, repo);
      final store = nav.store;
      final read = Completer<JobTrailSnapshot>();
      repo.read = () => read.future;
      final refresh = store.refresh();
      await tester.pump();
      final home = find.byKey(_homeAdd);
      await tester.ensureVisible(home);
      await tester.pump();
      expect(tester.widget<FloatingActionButton>(home).onPressed, isNull);
      expect(
        tester.getSemantics(home),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await nav.openAdd();

      nav.showTab(AppTab.board);
      await tester.pump();
      final board = find.byKey(_boardAdd);
      final surface = find
          .ancestor(of: board, matching: find.byType(Material))
          .first;
      expect(tester.widget<Material>(surface).color, AppColors.border);
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('Tambah Lamaran'))),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await nav.openAdd();

      await _openDetail(tester, nav);
      expect(tester.widget<IconButton>(_editButton).onPressed, isNull);
      expect(
        tester.getSemantics(_edit),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await nav.openEdit(_target);
      expect(_form, findsNothing);

      read.completeError(const RepositoryFailure(RepositoryIssue.network));
      await refresh;
      await tester.pumpAndSettle();
      expect(store.phase, StorePhase.error);
      expect(store.hasSnapshot, isTrue);
      expect(tester.widget<IconButton>(_editButton).onPressed, isNull);
      await nav.openEdit(_target);
      nav.showTab(AppTab.home);
      await tester.pumpAndSettle();
      expect(tester.widget<FloatingActionButton>(home).onPressed, isNull);
      await nav.openAdd();

      repo.read = repo.snapshot;
      await store.refresh();
      await tester.pumpAndSettle();
      final receipt = Completer<ApplicationReceipt>();
      repo.status = (_, _, _) => receipt.future;
      final pending = store.changeStatusRemote(
        _target,
        7,
        RecruitmentStatus.interview,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FloatingActionButton>(home).onPressed, isNull);
      await nav.openAdd();
      await _openDetail(tester, nav);
      expect(tester.widget<IconButton>(_editButton).onPressed, isNull);
      await nav.openEdit(_target);
      expect(_form, findsNothing);

      repo.insert(_target, _draft(), 8);
      receipt.complete((id: _target, revision: 8));
      await pending;
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(_editButton).onPressed, isNotNull);
      expect(repo.reads, 4);
      expect(repo.creates, isEmpty);
      expect(repo.updates, isEmpty);
      semantics.dispose();
    },
  );

  testWidgets(
    'direct route authorization requires the active shell or same Detail',
    (tester) async {
      final repo = _Repository(populated: true);
      final nav = await _mount(tester, repo);
      final navigator = nav.navigatorKey.currentState!;
      await nav.openEdit(_target);
      nav.showTab(AppTab.documents);
      await nav.openAdd();
      expect(navigator.canPop(), isFalse);

      nav.showTab(AppTab.board);
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(builder: (_) => const Text('Covering route')),
        ),
      );
      await tester.pumpAndSettle();
      await nav.openAdd();
      await nav.openEdit(_target);
      expect(find.text('Covering route'), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();

      await _openDetail(tester, nav);
      await nav.openAdd();
      await nav.openEdit(_other);
      expect(_form, findsNothing);
      repo.revisions.remove(_target);
      await nav.store.refresh();
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(_editButton).onPressed, isNull);
      await nav.openEdit(_target);
      expect(_form, findsNothing);
      expect(repo.reads, 2);
    },
  );

  testWidgets(
    'route opening and submit recheck a snapshot invalidated after the tap',
    (tester) async {
      final repo = _Repository();
      final nav = await _mount(tester, repo);
      final store = nav.store;
      final read = Completer<JobTrailSnapshot>();
      repo.read = () => read.future;
      final opening = nav.openAdd();
      final refresh = store.refresh();
      await tester.pumpAndSettle();
      await opening;
      expect(_form, findsNothing);
      expect(nav.navigatorKey.currentState!.canPop(), isFalse);
      read.complete(repo.snapshot());
      await refresh;
      await tester.pumpAndSettle();

      await _add(tester);
      await _fill(tester);
      final submit = tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Simpan Lamaran'),
          )
          .onPressed!;
      final second = Completer<JobTrailSnapshot>();
      repo.read = () => second.future;
      final refreshing = store.refresh();
      submit(); // The callback predates the rebuild, so dispatch must recheck.
      await tester.pumpAndSettle();
      expect(repo.creates, isEmpty);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Simpan Lamaran'),
            )
            .onPressed,
        isNull,
      );
      await expectLater(
        store.createApplicationRemote(ApplicationCreation(_draft())),
        failsWith(RepositoryIssue.busy),
      );
      second.complete(repo.snapshot());
      await refreshing;
      repo.read = repo.snapshot;
      await tester.pumpAndSettle();
      await _tap(tester, 'Simpan Lamaran');
      _expectBoard(nav, repo, repo.creates.single.id, reads: 4);
    },
  );

  testWidgets(
    'a matching record with a different ID cannot complete confirmed Add',
    (tester) async {
      final repo = _Repository(populated: true);
      final nav = await _mount(tester, repo);
      repo.onCreate = (call) => (id: call.id, revision: 1, replayed: false);
      await _add(tester);
      await _fill(tester);
      await _tap(tester, 'Simpan Lamaran');
      final id = repo.creates.single.id;
      expect(repo.reads, 2);
      expect(nav.store.applicationById(id), isNull);
      expect(nav.store.applicationById(_target)?.company, _company);
      expect(nav.savedBoardApplicationId, isNull);
      expect(_form, findsOneWidget);
      await _safeExit(tester);
      expect(_form, findsNothing);
      expect(nav.selectedTab, AppTab.home);
      expect(nav.savedBoardApplicationId, isNull);
      expect(repo.creates, hasLength(1));
      expect(repo.reads, 2);
    },
  );

  testWidgets(
    'a route result without a confirmed create cannot reveal a Board record',
    (tester) async {
      final repo = _Repository(populated: true);
      final nav = await _mount(tester, repo);
      await _add(tester);
      nav.navigatorKey.currentState!.pop<String>(_target);
      await tester.pumpAndSettle();

      expect(nav.store.applicationById(_target), isNotNull);
      expect(repo.creates, isEmpty);
      expect(repo.reads, 1);
      expect(nav.selectedTab, AppTab.home);
      expect(nav.savedBoardApplicationId, isNull);
    },
  );

  testWidgets(
    'ambiguous Add keeps its intent and waits for a confirmed replay',
    (tester) async {
      final repo = _Repository();
      final nav = await _mount(tester, repo);
      repo.onCreate = (call) {
        if (repo.creates.length == 1) {
          repo.commitCreate(call);
          throw const RepositoryFailure(
            RepositoryIssue.network,
            writeOutcomeUnknown: true,
          );
        }
        return (id: call.id, revision: 1, replayed: true);
      };
      await _add(tester);
      await _fill(tester);
      await _tap(tester, 'Simpan Lamaran');
      final first = repo.creates.single;
      expect(nav.store.applicationById(first.id), isNotNull);
      expect(nav.savedBoardApplicationId, isNull);
      expect(repo.reads, 2);
      expect(_form, findsOneWidget);

      await _tap(tester, 'Coba lagi');
      expect(repo.creates, hasLength(2));
      expect(repo.creates.last.id, first.id);
      expect(repo.creates.last.draft, same(first.draft));
      expect(repo.applications, hasLength(1));
      _expectBoard(nav, repo, first.id, reads: 3);
    },
  );

  for (final cachedError in [false, true]) {
    testWidgets(
      'ambiguous Add cannot recreate a previously observed ID (cached error=$cachedError)',
      (tester) async {
        final repo = _Repository();
        final nav = await _mount(tester, repo);
        repo.onCreate = (call) {
          final receipt = repo.commitCreate(call);
          if (repo.creates.length == 1) {
            throw const RepositoryFailure(
              RepositoryIssue.network,
              writeOutcomeUnknown: true,
            );
          }
          return receipt;
        };
        await _add(tester);
        await _fill(tester);
        await _tap(tester, 'Simpan Lamaran');
        final id = repo.creates.single.id;
        expect(nav.store.applicationById(id), isNotNull);
        expect(nav.store.historyFor(id), hasLength(1));
        expect(nav.savedBoardApplicationId, isNull);

        if (cachedError) {
          repo.read = () =>
              throw const RepositoryFailure(RepositoryIssue.network);
          await nav.store.refresh();
          await tester.pumpAndSettle();
          expect(nav.store.phase, StorePhase.error);
          expect(nav.store.applicationById(id), isNotNull);
          repo.read = repo.snapshot;
        }

        // Another session deletes the application and its initial history.
        repo.applications.remove(id);
        repo.revisions.remove(id);
        repo.initialHistory.remove(id);
        if (!cachedError) {
          await nav.store.refresh();
          await tester.pumpAndSettle();
          expect(nav.store.applicationById(id), isNull);
          expect(nav.store.historyFor(id), isEmpty);
        }

        expect(_form, findsOneWidget);
        expect(find.text('Coba lagi').hitTestable(), findsOneWidget);
        await _tap(tester, 'Coba lagi');

        expect(repo.creates, hasLength(1));
        expect(repo.applications, isEmpty);
        expect(repo.initialHistory, isEmpty);
        expect(nav.store.applicationById(id), isNull);
        expect(nav.store.historyFor(id), isEmpty);
        expect(nav.selectedTab, AppTab.home);
        expect(nav.savedBoardApplicationId, isNull);
        expect(_detail, findsNothing);
        expect(_form, findsOneWidget);
        final retry = find.widgetWithText(AppButton, 'Coba lagi');
        expect(tester.widget<AppButton>(retry).onPressed, isNull);
        await _safeExit(tester);
        expect(_form, findsNothing);
        expect(nav.selectedTab, AppTab.home);
        expect(nav.savedBoardApplicationId, isNull);
      },
    );
  }

  testWidgets(
    'confirmed Edit waits for the receipt revision and only reloads',
    (tester) async {
      final repo = _Repository(populated: true);
      final nav = await _mount(tester, repo);
      final original = await _openDetail(tester, nav);
      repo.onUpdate = (call) => (id: call.id, revision: 8);
      await _editTarget(tester);
      await _tap(tester, 'Simpan Perubahan');
      expect(repo.updates.single.revision, 7);
      expect(repo.reads, 2);
      expect(nav.store.applicationRevision(_target), 7);
      expect(_form, findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsNothing);

      repo.commitUpdate(repo.updates.single);
      await _tap(tester, 'Muat ulang');
      expect(repo.updates, hasLength(1));
      expect(repo.reads, 3);
      expect(nav.store.applicationRevision(_target), 8);
      expect(ModalRoute.of(tester.element(_detail)), same(original));
      expect(find.text(_updated), findsOneWidget);
    },
  );

  for (final conflict in [true, false]) {
    testWidgets(
      'unconfirmed Edit requires review even with matching fields (conflict=$conflict)',
      (tester) async {
        final repo = _Repository(populated: true);
        final nav = await _mount(tester, repo);
        final original = await _openDetail(tester, nav);
        await _editTarget(tester);
        if (conflict) {
          repo.insert(_target, _draft(_updated), 8);
          await nav.store.refresh();
        } else {
          repo.onUpdate = (call) {
            repo.commitUpdate(call);
            throw const RepositoryFailure(
              RepositoryIssue.network,
              writeOutcomeUnknown: true,
            );
          };
        }
        await tester.pumpAndSettle();
        await _tap(tester, 'Simpan Perubahan');
        expect(repo.updates.single.revision, 7);
        expect(nav.store.applicationRevision(_target), 8);
        expect(_form, findsOneWidget);

        await _tap(tester, 'Periksa server');
        expect(repo.reads, conflict ? 4 : 3);
        expect(_form, findsOneWidget);
        expect(find.text('Simpan Perubahan'), findsNothing);
        await _safeExit(tester);
        expect(repo.updates, hasLength(1));
        expect(ModalRoute.of(tester.element(_detail)), same(original));
        expect(nav.savedBoardApplicationId, isNull);
      },
    );
  }

  testWidgets(
    'a confirmed Add under temporary coverage can continue without replay',
    (tester) async {
      final repo = _Repository();
      final nav = await _mount(tester, repo);
      await _add(tester);
      await _fill(tester);
      final receipt = Completer<ApplicationCreateReceipt>();
      repo.onCreate = (_) => receipt.future;
      await _tap(tester, 'Simpan Lamaran');
      final navigator = nav.navigatorKey.currentState!;
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(builder: (_) => const Text('Temporary cover')),
        ),
      );
      await tester.pumpAndSettle();
      receipt.complete(repo.commitCreate(repo.creates.single));
      await tester.pumpAndSettle();
      expect(find.text('Temporary cover'), findsOneWidget);
      expect(nav.savedBoardApplicationId, isNull);
      expect(find.byType(SnackBar, skipOffstage: false), findsNothing);

      navigator.pop();
      await tester.pumpAndSettle();
      await _tap(tester, 'Lanjut');
      _expectBoard(nav, repo, repo.creates.single.id, reads: 2);
    },
  );

  testWidgets(
    'newer Detail invalidates a covered Edit even after the cover pops',
    (tester) async {
      final repo = _Repository(populated: true)
        ..insert(_other, _draft('Other'), 2);
      final nav = await _mount(tester, repo);
      final original = await _openDetail(tester, nav);
      await _editTarget(tester);
      final receipt = Completer<ApplicationReceipt>();
      repo.onUpdate = (_) => receipt.future;
      await _tap(tester, 'Simpan Perubahan');
      final covering = await _openDetail(tester, nav, _other);
      receipt.complete(repo.commitUpdate(repo.updates.single));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(tester.element(_detail)), same(covering));
      expect(find.text('Other'), findsOneWidget);
      expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
      expect(nav.store.applicationRevision(_target), 8);

      nav.back();
      await tester.pumpAndSettle();
      final next = find.widgetWithText(FilledButton, 'Lanjut');
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      await _safeExit(tester);
      expect(ModalRoute.of(tester.element(_detail)), same(original));
      expect(find.text(_updated), findsOneWidget);
      expect(repo.updates, hasLength(1));
      expect(repo.reads, 2);
    },
  );

  testWidgets('a newer tab keeps ownership when a confirmed Add finishes', (
    tester,
  ) async {
    final repo = _Repository();
    final nav = await _mount(tester, repo);
    await _add(tester);
    await _fill(tester);
    final receipt = Completer<ApplicationCreateReceipt>();
    repo.onCreate = (_) => receipt.future;
    await _tap(tester, 'Simpan Lamaran');
    nav.showTab(AppTab.documents);
    await tester.pumpAndSettle();
    receipt.complete(repo.commitCreate(repo.creates.single));
    await tester.pumpAndSettle();

    expect(repo.reads, 2);
    expect(nav.store.applicationById(repo.creates.single.id), isNotNull);
    expect(nav.selectedTab, AppTab.documents);
    expect(nav.savedBoardApplicationId, isNull);
    expect(_form, findsNothing);
    expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
  });

  testWidgets(
    'normal token refresh keeps the current form and its Board handoff',
    (tester) async {
      final session = _Session();
      final repo = _Repository();
      final nav = await _mount(tester, repo, session: session);
      await _add(tester);
      await _fill(tester);
      final receipt = Completer<ApplicationCreateReceipt>();
      repo.onCreate = (_) => receipt.future;
      await _tap(tester, 'Simpan Lamaran');

      session.lifetime = const Duration(hours: 2);
      session.changes.add(session.signedIn('owner-a'));
      await tester.pumpAndSettle();
      expect(_form, findsOneWidget);
      expect(repo.disposed, isFalse);
      expect(repo.reads, 1);
      receipt.complete(repo.commitCreate(repo.creates.single));
      await tester.pumpAndSettle();
      _expectBoard(nav, repo, repo.creates.single.id, reads: 2);
    },
  );

  for (final edit in [false, true]) {
    testWidgets(
      'same-session auth recovery reads a late receipt without resubmitting (edit=$edit)',
      (tester) async {
        final session = _Session();
        final repo = _Repository(populated: edit);
        final nav = await _mount(tester, repo, session: session);
        final pending = Completer<ApplicationReceipt>();
        if (edit) {
          await _openDetail(tester, nav);
          await _editTarget(tester);
          repo.onUpdate = (_) => pending.future;
        } else {
          await _add(tester);
          await _fill(tester);
          repo.onCreate = (_) async {
            final receipt = await pending.future;
            return (
              id: receipt.id,
              revision: receipt.revision,
              replayed: false,
            );
          };
        }
        await _tap(tester, edit ? 'Simpan Perubahan' : 'Simpan Lamaran');
        session.changes.add(
          AuthSession.error(
            AuthIssue.expired,
            retryIdentity: session.signedIn('owner-a').identity,
          ),
        );
        await tester.pumpAndSettle();
        expect(_form, findsNothing);
        expect(_detail, findsNothing);
        expect(nav.store.hasSnapshot, isFalse);

        await tester.tap(find.text('Coba lagi'));
        await tester.pump();
        expect(repo.reads, 1); // Resume waits for the in-flight write.
        final ApplicationReceipt receipt;
        if (edit) {
          receipt = repo.commitUpdate(repo.updates.single);
        } else {
          final created = repo.commitCreate(repo.creates.single);
          receipt = (id: created.id, revision: created.revision);
        }
        pending.complete(receipt);
        await tester.pumpAndSettle();

        expect(_navigation(tester), same(nav));
        expect(nav.store.applicationRevision(receipt.id), receipt.revision);
        expect(
          nav.store.applicationById(receipt.id)?.company,
          edit ? _updated : _company,
        );
        expect(repo.reads, 2);
        expect(repo.creates, hasLength(edit ? 0 : 1));
        expect(repo.updates, hasLength(edit ? 1 : 0));
        expect(nav.selectedTab, AppTab.home);
        expect(nav.savedBoardApplicationId, isNull);
        expect(_form, findsNothing);
        expect(_detail, findsNothing);
        expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
      },
    );
  }

  for (final destination in ['same user', 'different user', 'sign-out']) {
    testWidgets(
      'late Add receipt cannot affect $destination after session disposal',
      (tester) async {
        final session = _Session();
        final first = _Repository();
        final second = _Repository()..insert(_other, _draft('Replacement'), 5);
        final nav = await _mount(
          tester,
          first,
          session: session,
          factory: (_) =>
              session.sessionId == 'application-session-a' ? first : second,
        );
        await _add(tester);
        await _fill(tester);
        final receipt = Completer<ApplicationCreateReceipt>();
        first.onCreate = (_) => receipt.future;
        await _tap(tester, 'Simpan Lamaran');

        if (destination == 'sign-out') {
          session.changes.add(
            AuthSession.error(
              AuthIssue.expired,
              retryIdentity: session.signedIn('owner-a').identity,
            ),
          );
          await tester.pumpAndSettle();
          await _tap(tester, 'Keluar');
          expect(session.signOuts, 1);
        } else {
          session.sessionId = 'application-session-b';
          session.changes.add(
            session.signedIn(
              destination == 'same user' ? 'owner-a' : 'owner-b',
            ),
          );
          await tester.pumpAndSettle();
          _navigation(tester).showTab(AppTab.board);
        }
        expect(first.disposed, isTrue);
        final committed = first.commitCreate(first.creates.single);
        receipt.complete(committed);
        await tester.pumpAndSettle();

        expect(first.reads, 1);
        expect(first.creates, hasLength(1));
        expect(nav.store.applicationById(committed.id), isNull);
        expect(_form, findsNothing);
        expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
        if (destination == 'sign-out') {
          expect(find.byType(AppShell), findsNothing);
          expect(second.reads, 0);
        } else {
          final replacement = _navigation(tester);
          expect(replacement, isNot(same(nav)));
          expect(replacement.store.applicationById(committed.id), isNull);
          expect(replacement.store.applicationRevision(_other), 5);
          expect(replacement.selectedTab, AppTab.board);
          expect(replacement.savedBoardApplicationId, isNull);
          expect(second.reads, 1);
          expect(second.creates, isEmpty);
        }
      },
    );
  }
}
