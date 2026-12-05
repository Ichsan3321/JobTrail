import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/models/status_history.dart';
import 'package:jobtrail/screens/statistics/statistics_screen.dart';
import 'package:jobtrail/widgets/app_skeleton.dart';

import '../tool/auth_home_demo.dart' show demoSnapshot;
import 'support/fake_jobtrail_repository.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

void viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> select(WidgetTester tester, String tab) async {
  await tester.tap(keyed('nav-$tab'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Statistics shows real loading then keeps the selected cohort during refresh',
    (tester) async {
      viewport(tester, const Size(393, 852));
      final first = Completer<JobTrailSnapshot>();
      final next = Completer<JobTrailSnapshot>();
      final repository = FakeJobTrailRepository(() => first.future);
      final store = JobTrailStore.connected(repository);
      addTearDown(store.dispose);
      unawaited(store.refresh());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: StatisticsScreen(store: store),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(AppSkeleton), findsOneWidget);
      expect(keyed('statistics-value-total'), findsNothing);
      await tester.tap(find.text('1 Bulan Terakhir'));
      await tester.pumpAndSettle();
      first.complete(demoSnapshot());
      await tester.pumpAndSettle();
      expect(find.byType(AppSkeleton), findsNothing);
      expect(tester.widget<Text>(keyed('statistics-value-total')).data, '8');

      repository.read = () => next.future;
      unawaited(store.refresh());
      await tester.pump();
      expect(find.byType(AppSkeleton), findsNothing);
      expect(tester.widget<Text>(keyed('statistics-value-total')).data, '8');
      final selected = find
          .ancestor(
            of: find.text('1 Bulan Terakhir'),
            matching: find.byType(Material),
          )
          .first;
      expect(tester.widget<Material>(selected).color, AppColors.primaryDark);
      next.complete(demoSnapshot(empty: true));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Belum ada lamaran pada periode ini'),
        findsOneWidget,
      );
      expect(find.text('Lamaran per Minggu'), findsOneWidget);
    },
  );

  testWidgets('320 px Schedule uses a single bottom task and keeps its draft', (
    tester,
  ) async {
    viewport(tester, const Size(320, 852));
    await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
    await select(tester, 'schedule');
    expect(
      tester.getSize(keyed('schedule-day-2026-11-15')).width,
      greaterThanOrEqualTo(44),
    );

    await tester.tap(keyed('schedule-add'));
    await tester.pumpAndSettle();
    final sheet = keyed('add-agenda-sheet');
    expect(tester.getRect(sheet).bottom, 852);
    final scrim = find.byWidgetPredicate(
      (widget) =>
          widget is ModalBarrier && widget.color == AppOverlay.taskScrim,
    );
    expect(tester.getSize(scrim), const Size(320, 852));
    final location = keyed('agenda-location');
    await tester.ensureVisible(location);
    await tester.pumpAndSettle();
    await tester.enterText(location, 'Ruang wawancara');
    await tester.tap(keyed('agenda-cancel'));
    await tester.pumpAndSettle();
    expect(keyed('agenda-discard-dialog'), findsOneWidget);
    expect(scrim, findsOneWidget);
    await tester.tapAt(const Offset(20, 50));
    await tester.pumpAndSettle();
    expect(keyed('agenda-discard-dialog'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(
      tester.widget<TextFormField>(location).controller!.text,
      'Ruang wawancara',
    );
  });

  testWidgets(
    'Statistics chart and share bars use counts while conversion uses history',
    (tester) async {
      viewport(tester, const Size(393, 852));
      final seed = demoSnapshot();
      final snapshot = JobTrailSnapshot(
        referenceDate: seed.referenceDate,
        referenceInstantUtc: seed.referenceInstantUtc,
        applications: seed.applications,
        agendas: seed.agendas,
        documents: seed.documents,
        applicationRevisions: seed.applicationRevisions,
        history: [
          StatusHistory(
            id: 'aksara-interview',
            applicationId: 'aksara',
            status: RecruitmentStatus.interview,
            changedAt: DateTime.utc(2026, 11, 14, 3),
          ),
        ],
      );
      final store = JobTrailStore.connected(
        FakeJobTrailRepository(() => snapshot),
      );
      addTearDown(store.dispose);
      await store.refresh();
      await tester.pumpWidget(
        JobTrailApp(showAuthentication: false, store: store),
      );
      await select(tester, 'statistics');

      final early = keyed('statistics-week-2026-11-02T00:00:00.000Z');
      final recent = keyed('statistics-week-2026-11-16T00:00:00.000Z');
      expect(
        tester.getSize(recent).height / tester.getSize(early).height,
        closeTo(2 / 3, .001),
      );
      expect(
        tester
            .widget<LinearProgressIndicator>(keyed('statistics-bar-screening'))
            .value,
        .25,
      );
      expect(
        tester
            .widget<LinearProgressIndicator>(keyed('statistics-bar-test'))
            .value,
        .125,
      );

      await tester.ensureVisible(keyed('statistics-status-screening'));
      await tester.pumpAndSettle();
      await tester.tap(keyed('statistics-status-screening'));
      await tester.pumpAndSettle();
      expect(find.text('Arunika Finance'), findsOneWidget);
      final conversion = find.text(
        '1 dari 8 lamaran memiliki riwayat interview tercatat',
      );
      await tester.scrollUntilVisible(
        conversion,
        220,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      expect(conversion, findsOneWidget);
      expect(find.text('Belum tersedia'), findsOneWidget);
    },
  );
}
