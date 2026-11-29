import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/core/theme/app_theme.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/models/application.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/screens/application_form/application_form_screen.dart';

import 'support/fake_jobtrail_repository.dart';

// PR #34 accessibility follow-up: fake store only, no hosted Supabase calls.
const _editId = '11111111-1111-4111-8111-111111111111';
final _date = DateTime.utc(2026, 11, 17);

Application _existing() => Application(
  id: _editId,
  company: 'Lentera Tech',
  position: 'Frontend Developer Intern',
  source: 'Situs perusahaan',
  appliedAt: _date,
  status: RecruitmentStatus.applied,
  location: 'Bandung',
  workType: WorkType.hybrid,
  salary: null,
);

JobTrailSnapshot _snapshot({bool editing = false}) => JobTrailSnapshot(
  referenceDate: _date,
  referenceInstantUtc: DateTime.utc(2026, 11, 17, 2),
  applications: editing ? [_existing()] : const [],
  agendas: const [],
  documents: const [],
  history: const [],
  applicationRevisions: editing ? const {_editId: 1} : const {},
);

Future<AppNavigation> _mount(
  WidgetTester tester,
  JobTrailStore store, {
  bool editing = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final navigation = AppNavigation(store);
  addTearDown(navigation.dispose);
  addTearDown(store.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      navigatorKey: navigation.navigatorKey,
      home: Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => navigation.navigatorKey.currentState!.push<String>(
              MaterialPageRoute<String>(
                builder: (_) => ApplicationFormScreen(
                  store: store,
                  navigation: navigation,
                  applicationId: editing ? _editId : null,
                ),
              ),
            ),
            child: const Text('Buka form'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka form'));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('S04')), findsOneWidget);
  return navigation;
}

Finder get _back => find.ancestor(
  of: find.byIcon(Icons.arrow_back),
  matching: find.byType(OutlinedButton),
);

void _expectAccessibleBack(WidgetTester tester, {required bool enabled}) {
  expect(_back, findsOneWidget);
  expect(
    tester.widget<Icon>(find.byIcon(Icons.arrow_back)).semanticLabel,
    'Kembali',
  );
  expect(tester.getSize(_back), const Size(48, 48));
  final control = tester.widget<OutlinedButton>(_back);
  expect(control.onPressed, enabled ? isNotNull : isNull);

  // Inspect the button itself, not the Tooltip wrapper. The pre-fix
  // tooltip looked right but did not give Chrome's button a name.
  final semantics = tester.getSemantics(_back);
  expect(semantics.label, contains('Kembali'));
  final flags = semantics.flagsCollection.toStrings();
  expect(flags, contains('isButton'));
  expect(flags, contains('hasEnabledState'));
  expect(flags.contains('isEnabled'), enabled);
}

Future<void> _fillCreate(WidgetTester tester) async {
  for (final (index, value) in [
    (0, 'Lentera Tech'),
    (1, 'Frontend Developer Intern'),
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

void main() {
  for (final editing in [false, true]) {
    testWidgets(
      'S04 ${editing ? 'Edit' : 'Add'} Back icon is named, enabled, 48px and still navigates',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final repository = FakeJobTrailRepository(
            () => _snapshot(editing: editing),
          );
          final store = JobTrailStore.connected(repository);
          await store.refresh();
          await _mount(tester, store, editing: editing);

          _expectAccessibleBack(tester, enabled: true);
          await tester.tap(_back);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('S04')), findsNothing);
          expect(find.text('Buka form'), findsOneWidget);
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('S04 Back keeps its name and disabled state during remote save', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final pending = Completer<ApplicationCreateReceipt>();
      final repository = FakeJobTrailRepository(() => _snapshot());
      var writes = 0;
      String? requestedId;
      repository.create = (id, draft) {
        writes++;
        requestedId = id;
        return pending.future;
      };
      final store = JobTrailStore.connected(repository);
      await store.refresh();
      await _mount(tester, store);
      await _fillCreate(tester);
      await tester.tap(find.text('Simpan Lamaran'));
      await tester.pump();

      expect(writes, 1);
      expect(find.text('Menyimpan...'), findsOneWidget);
      _expectAccessibleBack(tester, enabled: false);

      // Settle the fake write; the test never contacts Supabase.
      pending.complete((id: requestedId!, revision: 1, replayed: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}
