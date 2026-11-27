import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/models/agenda.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/screens/schedule/add_agenda_sheet.dart';
import 'package:jobtrail/screens/schedule/agenda_action_gate.dart';
import 'package:jobtrail/screens/schedule/delete_agenda_dialog.dart';
import 'package:jobtrail/screens/schedule/schedule_screen.dart';

import 'support/fake_jobtrail_repository.dart';

// S05 W13-024: agenda "Ubah"/"Hapus" from the card's ⋮ menu with the entity
// revision contract (docs/ENTITY_REVISION_CONTRACT.md). Mock mode works end
// to end in memory. Backend mode stays gated by AgendaActionGate; the remote
// paths are exercised only by opening the gate's test-only override here.
// Scripted fake repository only: no network, no credentials, no hosted writes.
//
// Backend snapshot clock: reference date Tue 24 Nov 2026 WIB, instant
// 03.00 UTC == 10.00 WIB. The device clock is never used.

Finder _key(String key) => find.byKey(ValueKey(key));

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Application _app(
  String id,
  String company,
  RecruitmentStatus status,
  int appliedDay,
) => Application(
  id: id,
  company: company,
  position: 'Intern',
  source: 'LinkedIn',
  appliedAt: DateTime.utc(2026, 11, appliedDay),
  status: status,
  location: 'Surabaya',
  workType: WorkType.hybrid,
);

final _appA = _app('app-a', 'Sinar Data', RecruitmentStatus.interview, 10);
final _appB = _app('app-b', 'Kopi Teknologi', RecruitmentStatus.test, 12);

/// Wed 25 Nov 2026 10.00 WIB, server revision 2.
final _agendaA = Agenda(
  id: 'agenda-a',
  applicationId: 'app-a',
  type: AgendaType.interview,
  scheduledAt: DateTime.utc(2026, 11, 25, 3),
  locationOrLink: 'Google Meet',
  revision: 2,
);

typedef _SaveCall = ({Agenda agenda, SaveMode mode, int? expectedRevision});
typedef _DeleteCall = ({String id, int expectedRevision});

/// Server-like fake. Rows carry revisions; update/delete compare the
/// expected revision the way `jobtrail_save_agenda`/`jobtrail_delete_agenda`
/// do after 20261126000100_jobtrail_entity_revisions.sql: missing row → JT001,
/// stale revision → JT002, else apply and bump (update) or remove (delete).
class _ActionsRepo extends FakeJobTrailRepository {
  _ActionsRepo({List<Application>? apps, List<Agenda>? rows})
    : apps = apps ?? [_appA, _appB],
      rows = {
        for (final row in rows ?? [_agendaA]) row.id: row,
      },
      super(_unset) {
    read = current;
  }

  static JobTrailSnapshot _unset() => throw StateError('read not set');

  List<Application> apps;
  final Map<String, Agenda> rows;
  final saves = <_SaveCall>[];
  final deletes = <_DeleteCall>[];
  late FutureOr<AgendaReceipt> Function(Agenda, SaveMode, int?) onSave =
      commitUpdate;
  late FutureOr<String> Function(String, int) onDelete = commitDelete;

  JobTrailSnapshot current() => JobTrailSnapshot(
    referenceDate: DateTime.utc(2026, 11, 24),
    referenceInstantUtc: DateTime.utc(2026, 11, 24, 3),
    applications: apps,
    agendas: rows.values.toList(),
    documents: const [],
    history: const [],
    applicationRevisions: {for (final app in apps) app.id: 1},
  );

  static Agenda _with(Agenda a, {String? location, int? revision}) => Agenda(
    id: a.id,
    applicationId: a.applicationId,
    type: a.type,
    scheduledAt: a.scheduledAt,
    locationOrLink: location ?? a.locationOrLink,
    notes: a.notes,
    revision: revision ?? a.revision,
  );

  /// Another session changes the row on the server (revision + 1).
  void changeElsewhere(String id, String location) {
    final row = rows[id]!;
    rows[id] = _with(row, location: location, revision: row.revision! + 1);
  }

  AgendaReceipt commitUpdate(Agenda agenda, SaveMode mode, int? expected) {
    expect(mode, SaveMode.update);
    final row = rows[agenda.id];
    if (row == null || !apps.any((a) => a.id == agenda.applicationId)) {
      throw const RepositoryFailure(RepositoryIssue.unavailable);
    }
    if (expected != row.revision) {
      throw const RepositoryFailure(RepositoryIssue.revisionConflict);
    }
    final next = row.revision! + 1;
    rows[agenda.id] = Agenda(
      id: agenda.id,
      applicationId: agenda.applicationId,
      type: agenda.type,
      scheduledAt: agenda.scheduledAt,
      locationOrLink: agenda.locationOrLink,
      notes: agenda.notes,
      revision: next,
    );
    return (id: agenda.id, revision: next, replayed: false);
  }

  String commitDelete(String id, int expected) {
    final row = rows[id];
    if (row == null) throw const RepositoryFailure(RepositoryIssue.unavailable);
    if (expected != row.revision) {
      throw const RepositoryFailure(RepositoryIssue.revisionConflict);
    }
    rows.remove(id);
    return id;
  }

  @override
  Future<AgendaReceipt> saveAgenda(
    Agenda agenda,
    SaveMode mode, {
    int? expectedRevision,
  }) async {
    saves.add((agenda: agenda, mode: mode, expectedRevision: expectedRevision));
    return onSave(agenda, mode, expectedRevision);
  }

  @override
  Future<String> deleteAgenda(String id, int expectedRevision) async {
    deletes.add((id: id, expectedRevision: expectedRevision));
    return onDelete(id, expectedRevision);
  }

  /// The next [count] reads fail like a dropped connection.
  void failReads(int count) {
    var left = count;
    read = () {
      if (left > 0) {
        left--;
        throw const RepositoryFailure(RepositoryIssue.network);
      }
      return current();
    };
  }
}

Future<JobTrailStore> _openMock(WidgetTester tester) async {
  _phoneView(tester);
  final store = JobTrailStore.demo();
  addTearDown(store.dispose);
  await tester.pumpWidget(JobTrailApp(showAuthentication: false, store: store));
  await tester.tap(_key('nav-schedule'));
  await tester.pumpAndSettle();
  return store;
}

Future<JobTrailStore> _openBackend(
  WidgetTester tester,
  _ActionsRepo repo, {
  bool load = true,
}) async {
  _phoneView(tester);
  final store = JobTrailStore.connected(repo);
  addTearDown(store.dispose);
  if (load) await store.refresh();
  await tester.pumpWidget(JobTrailApp(showAuthentication: false, store: store));
  await tester.tap(_key('nav-schedule'));
  await tester.pumpAndSettle();
  return store;
}

/// Opens the backend remote paths for this test only.
void _openGate() {
  AgendaActionGate.debugRemoteApprovedOverride = true;
  addTearDown(() => AgendaActionGate.debugRemoteApprovedOverride = null);
}

Future<void> _openMenu(WidgetTester tester, String agendaId) async {
  final menu = _key('agenda-menu-$agendaId');
  await tester.scrollUntilVisible(
    menu,
    150,
    scrollable: find.descendant(
      of: _key('S05'),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}

Future<void> _menuAction(
  WidgetTester tester,
  String agendaId,
  String action,
) async {
  await _openMenu(tester, agendaId);
  await tester.tap(_key('agenda-menu-$action'));
  await tester.pumpAndSettle();
}

Future<void> _tapInSheet(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _setLocation(WidgetTester tester, String text) async {
  await tester.ensureVisible(_key('agenda-location'));
  await tester.enterText(_key('agenda-location'), text);
  await tester.pumpAndSettle();
}

String _location(WidgetTester tester) =>
    tester.widget<TextFormField>(_key('agenda-location')).controller!.text;

bool _itemEnabled(WidgetTester tester, String key) =>
    tester.widget<PopupMenuItem<Object?>>(_key(key)).enabled;

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<ButtonStyleButton>(_key(key)).onPressed != null;

void main() {
  group('W13-024 mock mode', () {
    testWidgets('⋮ menu offers enabled Ubah and Hapus without a gate note', (
      tester,
    ) async {
      await _openMock(tester);
      await _openMenu(tester, 'agenda-nusa');
      expect(_itemEnabled(tester, 'agenda-menu-edit'), isTrue);
      expect(_itemEnabled(tester, 'agenda-menu-delete'), isTrue);
      expect(_key('agenda-menu-note'), findsNothing);
    });

    testWidgets('tapping the card body still opens Detail', (tester) async {
      await _openMock(tester);
      await tester.scrollUntilVisible(
        _key('agenda-agenda-nusa'),
        150,
        scrollable: find.descendant(
          of: _key('S05'),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('Nusa Digital · UI/UX Designer Intern'));
      await tester.pumpAndSettle();
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(_key('agenda-delete-dialog'), findsNothing);
      expect(_key('detail-scroll'), findsOneWidget);
    });

    testWidgets('Ubah prefills the sheet and saves under the same ID', (
      tester,
    ) async {
      final store = await _openMock(tester);
      final before = store.agendas.length;
      final original = store.agendaById('agenda-nusa')!;
      await _menuAction(tester, 'agenda-nusa', 'edit');

      expect(find.text('Ubah Agenda Seleksi'), findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsOneWidget);
      expect(_location(tester), 'Google Meet (demo)');
      expect(find.text('10.00 WIB'), findsOneWidget);
      expect(
        find.descendant(
          of: _key('agenda-application'),
          matching: find.text('Nusa Digital — UI/UX Designer Intern'),
        ),
        findsOneWidget,
      );

      await _setLocation(tester, 'Kantor Nusa, Jakarta');
      await _tapInSheet(tester, 'agenda-save');

      expect(_key('add-agenda-sheet'), findsNothing);
      expect(store.agendas.length, before);
      final saved = store.agendaById('agenda-nusa')!;
      expect(saved.locationOrLink, 'Kantor Nusa, Jakarta');
      expect(saved.applicationId, original.applicationId);
      expect(saved.type, original.type);
      expect(saved.scheduledAt, original.scheduledAt);
      expect(find.text('Agenda diperbarui: Sen, 16 Nov, 10.00 WIB'), findsOne);
    });

    testWidgets('closing an edited sheet asks before discarding changes', (
      tester,
    ) async {
      final store = await _openMock(tester);
      await _menuAction(tester, 'agenda-nusa', 'edit');
      // Untouched edit sheet closes without a prompt.
      await _tapInSheet(tester, 'agenda-cancel');
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(_key('agenda-discard-dialog'), findsNothing);

      await _menuAction(tester, 'agenda-nusa', 'edit');
      await _setLocation(tester, 'Lokasi lain');
      await _tapInSheet(tester, 'agenda-cancel');
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tap(_key('agenda-discard-confirm'));
      await tester.pumpAndSettle();
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(
        store.agendaById('agenda-nusa')!.locationOrLink,
        'Google Meet (demo)',
      );
    });

    testWidgets('Hapus: Batal keeps the agenda, Hapus removes it', (
      tester,
    ) async {
      final store = await _openMock(tester);
      await _menuAction(tester, 'agenda-nusa', 'delete');
      expect(_key('agenda-delete-dialog'), findsOneWidget);
      expect(find.textContaining('Nusa Digital'), findsWidgets);

      await tester.tap(_key('agenda-delete-cancel'));
      await tester.pumpAndSettle();
      expect(_key('agenda-delete-dialog'), findsNothing);
      expect(store.agendaById('agenda-nusa'), isNotNull);

      await _menuAction(tester, 'agenda-nusa', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(store.agendaById('agenda-nusa'), isNull);
      // The parent application is untouched.
      expect(store.applicationById('app-nusa'), isNotNull);
      expect(_key('agenda-agenda-nusa'), findsNothing);
      expect(find.text('Agenda dihapus'), findsOneWidget);
    });

    testWidgets('double tap on Hapus confirm deletes once and stays on S05', (
      tester,
    ) async {
      final store = await _openMock(tester);
      final before = store.agendas.length;
      await _menuAction(tester, 'agenda-nusa', 'delete');
      // Two activations before any rebuild: only the first may pop, or the
      // page under the dialog would close.
      final confirm = tester.widget<TextButton>(_key('agenda-delete-confirm'));
      confirm.onPressed!();
      confirm.onPressed!();
      await tester.pumpAndSettle();

      expect(store.agendas.length, before - 1);
      expect(_key('S05'), findsOneWidget);
      expect(_key('agenda-delete-dialog'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('double tap on Simpan Perubahan saves once and pops once', (
      tester,
    ) async {
      final store = await _openMock(tester);
      final before = store.agendas.length;
      var notifications = 0;
      store.addListener(() => notifications++);
      await _menuAction(tester, 'agenda-nusa', 'edit');
      await tester.ensureVisible(_key('agenda-save'));
      await tester.pumpAndSettle();

      final save = tester.widget<FilledButton>(_key('agenda-save'));
      save.onPressed!();
      save.onPressed!();
      await tester.pumpAndSettle();

      expect(notifications, 1, reason: 'one saveAgenda for one intent');
      expect(store.agendas.length, before);
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(_key('S05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('parent removed while editing: nothing is resurrected', (
      tester,
    ) async {
      final store = await _openMock(tester);
      await _menuAction(tester, 'agenda-nusa', 'edit');
      // Deleting the parent cascades its agendas in the shared store.
      store.deleteApplication('app-nusa');
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'agenda-save');

      expect(_key('add-agenda-sheet'), findsOneWidget);
      expect(
        find.text(
          'Agenda ini sudah tidak tersedia. Tutup lalu periksa daftar jadwal.',
        ),
        findsOneWidget,
      );
      expect(store.agendaById('agenda-nusa'), isNull);
      expect(_enabled(tester, 'agenda-save'), isFalse);
    });

    testWidgets('moving to a parent that is gone shows the parent message', (
      tester,
    ) async {
      final store = await _openMock(tester);
      await _menuAction(tester, 'agenda-nusa', 'edit');
      await _tapInSheet(tester, 'agenda-application');
      await tester.tap(
        find.text('Arunika Finance — Business Analyst Intern').last,
      );
      await tester.pumpAndSettle();
      // The new parent (not the agenda) disappears before saving.
      store.deleteApplication('app-arunika');
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'agenda-save');

      expect(_key('add-agenda-sheet'), findsOneWidget);
      expect(
        find.text('Lamaran terkait sudah tidak tersedia. Pilih lamaran lain.'),
        findsOneWidget,
      );
      expect(store.agendaById('agenda-nusa')!.applicationId, 'app-nusa');
    });

    testWidgets('agenda vanished while the Hapus dialog is open', (
      tester,
    ) async {
      final store = await _openMock(tester);
      await _menuAction(tester, 'agenda-nusa', 'delete');
      store.deleteAgenda('agenda-nusa');
      await tester.pump();
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Agenda sudah tidak tersedia.'), findsOneWidget);
      expect(_key('agenda-delete-confirm'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('W13-024 backend mode is gated (default)', () {
    test('the activation point is closed in this build', () {
      expect(AgendaActionGate.debugRemoteApprovedOverride, isNull);
      expect(AgendaActionGate.remoteApproved, isFalse);
    });

    testWidgets('Ubah/Hapus are disabled, explained, and never call remote', (
      tester,
    ) async {
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _openMenu(tester, 'agenda-a');

      expect(_key('agenda-menu-note'), findsOneWidget);
      expect(find.text(AgendaActionGate.gatedNote), findsOneWidget);
      expect(_itemEnabled(tester, 'agenda-menu-edit'), isFalse);
      expect(_itemEnabled(tester, 'agenda-menu-delete'), isFalse);

      await tester.tap(_key('agenda-menu-edit'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.tap(_key('agenda-menu-delete'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(_key('add-agenda-sheet'), findsNothing);
      expect(_key('agenda-delete-dialog'), findsNothing);
      expect(repo.saves, isEmpty);
      expect(repo.deletes, isEmpty);
      expect(store.agendaById('agenda-a'), isNotNull);
    });

    Future<BuildContext> host(WidgetTester tester) async {
      _phoneView(tester);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.expand())),
      );
      return tester.element(find.byType(SizedBox).last);
    }

    testWidgets('edit sheet refuses to send an update even if opened', (
      tester,
    ) async {
      final repo = _ActionsRepo();
      final store = JobTrailStore.connected(repo);
      addTearDown(store.dispose);
      await store.refresh();
      final context = await host(tester);
      unawaited(
        showEditAgendaSheet(
          context,
          store: store,
          agenda: store.agendaById('agenda-a')!,
          expectedRevision: store.agendaRevision('agenda-a'),
        ),
      );
      await tester.pumpAndSettle();
      await _setLocation(tester, 'Zoom');
      await _tapInSheet(tester, 'agenda-save');

      expect(
        find.text(
          'Ubah agenda belum tersedia untuk data server. '
          'Tidak ada yang dikirim.',
        ),
        findsOneWidget,
      );
      expect(repo.saves, isEmpty);
      expect(repo.deletes, isEmpty);
    });

    testWidgets('delete dialog refuses to send a delete even if opened', (
      tester,
    ) async {
      final repo = _ActionsRepo();
      final store = JobTrailStore.connected(repo);
      addTearDown(store.dispose);
      await store.refresh();
      final context = await host(tester);
      unawaited(
        showDeleteAgendaDialog(
          context,
          store: store,
          agenda: store.agendaById('agenda-a')!,
          expectedRevision: store.agendaRevision('agenda-a'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Hapus agenda belum tersedia untuk data server. '
          'Tidak ada yang dikirim.',
        ),
        findsOneWidget,
      );
      expect(repo.deletes, isEmpty);
      expect(store.agendaById('agenda-a'), isNotNull);
    });

    testWidgets('open gate but pre-migration snapshot (no revision) stays '
        'gated', (tester) async {
      _openGate();
      final legacy = Agenda(
        id: 'agenda-legacy',
        applicationId: 'app-a',
        type: AgendaType.test,
        scheduledAt: DateTime.utc(2026, 11, 25, 3),
        locationOrLink: 'Kantor',
      );
      final repo = _ActionsRepo(rows: [legacy]);
      await _openBackend(tester, repo);
      await _openMenu(tester, 'agenda-legacy');
      expect(_itemEnabled(tester, 'agenda-menu-edit'), isFalse);
      expect(_itemEnabled(tester, 'agenda-menu-delete'), isFalse);
      expect(repo.saves, isEmpty);
      expect(repo.deletes, isEmpty);
    });
  });

  group('Tambah Jadwal reads as disabled while gated (HOSTED_QA finding)', () {
    testWidgets('visual and semantics are disabled before the snapshot, '
        'enabled once loaded', (tester) async {
      final semantics = tester.ensureSemantics();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo, load: false);
      final theme = Theme.of(tester.element(_key('schedule-add')));

      expect(tester.widget<InkWell>(_key('schedule-add')).onTap, isNull);
      expect(
        tester.widget<Material>(_key('schedule-add-surface')).color,
        theme.colorScheme.surfaceContainerHighest,
      );
      expect(
        tester.widget<Icon>(_key('schedule-add-icon')).color,
        theme.disabledColor,
      );
      expect(
        tester.getSemantics(_key('schedule-add-semantics')),
        isSemantics(
          label: 'Tambah agenda tersedia setelah data jadwal dimuat',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );

      await store.refresh();
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(_key('schedule-add')).onTap, isNotNull);
      expect(
        tester.widget<Material>(_key('schedule-add-surface')).color,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(_key('schedule-add-icon')).color,
        AppColors.white,
      );
      expect(
        tester.getSemantics(_key('schedule-add-semantics')),
        isSemantics(
          label: 'Tambah agenda',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('mock Add keeps the enabled primary look and semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _openMock(tester);
      expect(
        tester.widget<Material>(_key('schedule-add-surface')).color,
        AppColors.primary,
      );
      expect(find.byTooltip('Tambah agenda'), findsOneWidget);
      expect(
        tester.getSemantics(_key('schedule-add-semantics')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      semantics.dispose();
    });
  });

  group('W13-024 backend remote paths (gate opened in tests only)', () {
    testWidgets('edit sends one SaveMode.update with the captured revision', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      expect(_location(tester), 'Google Meet');
      await _setLocation(tester, 'Kantor Sinar');
      await _tapInSheet(tester, 'agenda-save');

      expect(repo.saves, hasLength(1));
      final sent = repo.saves.single;
      expect(sent.mode, SaveMode.update);
      expect(sent.expectedRevision, 2);
      expect(sent.agenda.id, 'agenda-a');
      expect(sent.agenda.applicationId, 'app-a');
      expect(sent.agenda.scheduledAt, _agendaA.scheduledAt);
      expect(sent.agenda.locationOrLink, 'Kantor Sinar');
      expect(store.agendas, hasLength(1));
      expect(store.agendaRevision('agenda-a'), 3);
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(find.text('Agenda diperbarui: Rab, 25 Nov, 10.00 WIB'), findsOne);
    });

    testWidgets('edit: expectedRevision is the one captured at open, not '
        'after a refresh; JT002 keeps the draft for review', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Draft saya');

      // Another session saves meanwhile and this client reloads: the store
      // now holds revision 3, the open intent still holds revision 2.
      repo.changeElsewhere('agenda-a', 'Zoom server');
      await store.refresh();
      await tester.pumpAndSettle();
      expect(store.agendaRevision('agenda-a'), 3);

      await _tapInSheet(tester, 'agenda-save');
      expect(repo.saves.single.expectedRevision, 2);
      expect(repo.rows['agenda-a']!.locationOrLink, 'Zoom server');

      // Draft kept, clear message, server version shown, nothing claimed.
      expect(_key('add-agenda-sheet'), findsOneWidget);
      expect(_location(tester), 'Draft saya');
      expect(find.textContaining('telah diubah di tempat lain'), findsOne);
      expect(_key('agenda-conflict-server'), findsOneWidget);
      expect(
        find.descendant(
          of: _key('agenda-conflict-server'),
          matching: find.textContaining('Zoom server'),
        ),
        findsOneWidget,
      );
      expect(_enabled(tester, 'agenda-save'), isFalse);
      expect(find.textContaining('Agenda diperbarui'), findsNothing);

      // "Pakai draft saya" captures revision 3 only on that explicit choice.
      await _tapInSheet(tester, 'agenda-conflict-keep-draft');
      expect(_location(tester), 'Draft saya');
      expect(repo.saves, hasLength(1), reason: 'choosing sends nothing');
      await _tapInSheet(tester, 'agenda-save');
      expect(repo.saves, hasLength(2));
      expect(repo.saves.last.expectedRevision, 3);
      expect(repo.saves.last.agenda.locationOrLink, 'Draft saya');
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(store.agendaById('agenda-a')!.locationOrLink, 'Draft saya');
    });

    testWidgets('edit JT002 → Muat versi server replaces the draft', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Draft saya');
      repo.changeElsewhere('agenda-a', 'Zoom server');
      await _tapInSheet(tester, 'agenda-save');
      expect(repo.saves.single.expectedRevision, 2);
      expect(_location(tester), 'Draft saya');

      await _tapInSheet(tester, 'agenda-conflict-use-server');
      expect(_location(tester), 'Zoom server');
      expect(_key('agenda-conflict'), findsNothing);
      // Untouched server version: closing asks nothing, sends nothing.
      await _tapInSheet(tester, 'agenda-cancel');
      expect(_key('agenda-discard-dialog'), findsNothing);
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(repo.saves, hasLength(1));
      expect(store.agendaById('agenda-a')!.locationOrLink, 'Zoom server');
    });

    testWidgets('edit outcome unknown + failed read → Muat ulang → not '
        'applied: no second write until the user saves again', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      await _openBackend(tester, repo);
      repo.onSave = (_, _, _) {
        repo.failReads(1); // the store's reconciling read fails too
        throw const RepositoryFailure(
          RepositoryIssue.network,
          writeOutcomeUnknown: true,
        );
      };
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Kantor Sinar');
      await _tapInSheet(tester, 'agenda-save');

      expect(repo.saves, hasLength(1));
      expect(_key('agenda-reload'), findsOneWidget);
      expect(_enabled(tester, 'agenda-save'), isFalse);
      expect(find.textContaining('belum pasti'), findsOneWidget);

      final reads = repo.reads;
      await _tapInSheet(tester, 'agenda-reload');
      expect(repo.reads, reads + 1, reason: 'Muat ulang only reads');
      expect(repo.saves, hasLength(1), reason: 'no automatic resend');
      expect(find.textContaining('Perubahan belum tersimpan'), findsOne);
      expect(_location(tester), 'Kantor Sinar');
      expect(_enabled(tester, 'agenda-save'), isTrue);
    });

    testWidgets('edit outcome unknown that did commit closes as saved after '
        'Muat ulang, with one write', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      repo.onSave = (agenda, mode, expected) {
        repo.commitUpdate(agenda, mode, expected);
        repo.failReads(1);
        throw const RepositoryFailure(
          RepositoryIssue.network,
          writeOutcomeUnknown: true,
        );
      };
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Kantor Sinar');
      await _tapInSheet(tester, 'agenda-save');
      expect(_key('agenda-reload'), findsOneWidget);

      await _tapInSheet(tester, 'agenda-reload');
      expect(repo.saves, hasLength(1));
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(store.agendaRevision('agenda-a'), 3);
      expect(find.text('Agenda diperbarui: Rab, 25 Nov, 10.00 WIB'), findsOne);
    });

    testWidgets('edit confirmed receipt + stale snapshot: recovery only '
        'reads', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      await _openBackend(tester, repo);
      repo.onSave = (agenda, mode, expected) {
        final receipt = repo.commitUpdate(agenda, mode, expected);
        repo.failReads(2); // store reconcile + the sheet's automatic read
        return receipt;
      };
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Kantor Sinar');
      await _tapInSheet(tester, 'agenda-save');

      expect(_key('agenda-saved-stale'), findsOneWidget);
      expect(find.textContaining('Perubahan tersimpan di server'), findsOne);
      expect(_enabled(tester, 'agenda-save'), isFalse);
      await _tapInSheet(tester, 'agenda-reload');
      expect(repo.saves, hasLength(1));
      expect(_key('add-agenda-sheet'), findsNothing);
      expect(find.text('Agenda diperbarui: Rab, 25 Nov, 10.00 WIB'), findsOne);
    });

    testWidgets('edit double tap while saving dispatches one update', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final pending = Completer<AgendaReceipt>();
      repo.onSave = (_, _, _) => pending.future;
      await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Kantor Sinar');
      await tester.ensureVisible(_key('agenda-save'));
      await tester.pumpAndSettle();
      final save = tester.widget<FilledButton>(_key('agenda-save'));
      save.onPressed!();
      save.onPressed!();
      await tester.pump();
      expect(repo.saves, hasLength(1));
      expect(_enabled(tester, 'agenda-save'), isFalse);

      final sent = repo.saves.single;
      pending.complete(
        repo.commitUpdate(sent.agenda, sent.mode, sent.expectedRevision),
      );
      await tester.pumpAndSettle();
      expect(repo.saves, hasLength(1));
      expect(_key('add-agenda-sheet'), findsNothing);
    });

    testWidgets('edit moving to a parent that left the snapshot sends '
        'nothing', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      await _tapInSheet(tester, 'agenda-application');
      await tester.tap(find.text('Kopi Teknologi — Intern').last);
      await tester.pumpAndSettle();
      repo.apps = [_appA];
      await store.refresh();
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'agenda-save');

      expect(repo.saves, isEmpty);
      expect(
        find.text('Lamaran terkait sudah tidak tersedia. Pilih lamaran lain.'),
        findsOneWidget,
      );
      expect(_key('add-agenda-sheet'), findsOneWidget);
    });

    testWidgets('edit of an agenda removed by a reload sends nothing', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'edit');
      await _setLocation(tester, 'Kantor Sinar');
      repo.rows.clear();
      await store.refresh();
      await tester.pumpAndSettle();
      await _tapInSheet(tester, 'agenda-save');

      expect(repo.saves, isEmpty);
      expect(find.textContaining('Agenda ini sudah tidak tersedia'), findsOne);
      // Nothing left to save: closing needs no discard prompt.
      await _tapInSheet(tester, 'agenda-cancel');
      expect(_key('agenda-discard-dialog'), findsNothing);
      expect(_key('add-agenda-sheet'), findsNothing);
    });

    testWidgets('delete sends the captured revision and removes the agenda', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-cancel'));
      await tester.pumpAndSettle();
      expect(repo.deletes, isEmpty, reason: 'Batal sends nothing');

      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(repo.deletes.single, (id: 'agenda-a', expectedRevision: 2));
      expect(store.agendaById('agenda-a'), isNull);
      expect(_key('agenda-agenda-a'), findsNothing);
      expect(find.text('Agenda dihapus'), findsOneWidget);
    });

    testWidgets('delete: revision captured before the dialog, not after a '
        'refresh; JT002 keeps the agenda', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'delete');
      repo.changeElsewhere('agenda-a', 'Zoom server');
      await store.refresh();
      await tester.pumpAndSettle();
      expect(store.agendaRevision('agenda-a'), 3);

      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(repo.deletes.single.expectedRevision, 2);
      expect(repo.rows['agenda-a'], isNotNull);
      expect(store.agendaById('agenda-a'), isNotNull);
      expect(find.textContaining('agenda tidak dihapus'), findsOneWidget);
      expect(_key('agenda-delete-server-version'), findsOneWidget);
      // No retry with a silently refreshed revision from this dialog.
      expect(_key('agenda-delete-confirm'), findsNothing);
      await tester.tap(_key('agenda-delete-cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Agenda dihapus'), findsNothing);
      expect(_key('agenda-agenda-a'), findsOneWidget);
      expect(repo.deletes, hasLength(1));
    });

    testWidgets('delete outcome unknown + failed read → Muat ulang → gone: '
        'one delete, reported deleted', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      repo.onDelete = (id, expected) {
        repo.commitDelete(id, expected);
        repo.failReads(1);
        throw const RepositoryFailure(
          RepositoryIssue.network,
          writeOutcomeUnknown: true,
        );
      };
      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('belum pasti'), findsOneWidget);
      expect(_key('agenda-delete-confirm'), findsNothing);

      final reads = repo.reads;
      await tester.tap(_key('agenda-delete-reload'));
      await tester.pumpAndSettle();
      expect(repo.reads, reads + 1);
      expect(repo.deletes, hasLength(1));
      expect(store.agendaById('agenda-a'), isNull);
      expect(_key('agenda-delete-dialog'), findsNothing);
      expect(find.text('Agenda dihapus'), findsOneWidget);
    });

    testWidgets('delete outcome unknown → Muat ulang → still there: no '
        'automatic second delete', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      repo.onDelete = (_, _) {
        repo.failReads(1);
        throw const RepositoryFailure(
          RepositoryIssue.network,
          writeOutcomeUnknown: true,
        );
      };
      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      await tester.tap(_key('agenda-delete-reload'));
      await tester.pumpAndSettle();
      expect(repo.deletes, hasLength(1));
      expect(store.agendaById('agenda-a'), isNotNull);
      expect(
        find.text(
          'Agenda belum terhapus. Ketuk Hapus untuk mencoba '
          'lagi.',
        ),
        findsOneWidget,
      );
      expect(_key('agenda-delete-confirm'), findsOneWidget);
    });

    testWidgets('delete confirmed + stale snapshot: recovery only reads', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      repo.onDelete = (id, expected) {
        final receipt = repo.commitDelete(id, expected);
        repo.failReads(2);
        return receipt;
      };
      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sudah dihapus di server'), findsOneWidget);
      expect(_key('agenda-delete-confirm'), findsNothing);
      await tester.tap(_key('agenda-delete-reload'));
      await tester.pumpAndSettle();
      expect(repo.deletes, hasLength(1));
      expect(store.agendaById('agenda-a'), isNull);
      expect(find.text('Agenda dihapus'), findsOneWidget);
    });

    testWidgets('delete double tap while deleting dispatches one delete', (
      tester,
    ) async {
      _openGate();
      final repo = _ActionsRepo();
      final pending = Completer<String>();
      repo.onDelete = (_, _) => pending.future;
      await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'delete');
      final confirm = tester.widget<TextButton>(_key('agenda-delete-confirm'));
      confirm.onPressed!();
      confirm.onPressed!();
      await tester.pump();
      expect(repo.deletes, hasLength(1));
      expect(
        tester.widget<TextButton>(_key('agenda-delete-confirm')).onPressed,
        isNull,
      );
      pending.complete(repo.commitDelete('agenda-a', 2));
      await tester.pumpAndSettle();
      expect(repo.deletes, hasLength(1));
      expect(_key('S05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('agenda removed by a reload while the dialog is open: no '
        'delete is sent', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'delete');
      repo.rows.clear();
      await store.refresh();
      await tester.pumpAndSettle();
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pumpAndSettle();
      expect(repo.deletes, isEmpty);
      expect(find.text('Agenda sudah tidak tersedia.'), findsOneWidget);
    });

    testWidgets('delete completing after leaving the Schedule tab gives no '
        'feedback', (tester) async {
      _openGate();
      final repo = _ActionsRepo();
      final pending = Completer<String>();
      repo.onDelete = (_, _) => pending.future;
      final store = await _openBackend(tester, repo);
      await _menuAction(tester, 'agenda-a', 'delete');
      await tester.tap(_key('agenda-delete-confirm'));
      await tester.pump();
      final navigation = tester
          .widget<ScheduleScreen>(find.byType(ScheduleScreen))
          .navigation;
      navigation.showTab(AppTab.home);
      await tester.pumpAndSettle();

      pending.complete(repo.commitDelete('agenda-a', 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(store.agendaById('agenda-a'), isNull);
      expect(find.byType(SnackBar), findsNothing);
      navigation.showTab(AppTab.schedule);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(repo.deletes, hasLength(1));
    });
  });
}
