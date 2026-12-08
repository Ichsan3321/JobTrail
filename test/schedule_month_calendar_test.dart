import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/core/activity_streak.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/core/theme/app_theme.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/screens/schedule/schedule_format.dart';
import 'package:jobtrail/screens/schedule/schedule_screen.dart';
import 'package:jobtrail/screens/statistics/statistics_screen.dart';

import '../tool/frozen_v2_fixture.dart';
import 'support/fake_jobtrail_repository.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  test(
    'frozen dataset retains corrected activity and document relationships',
    () {
      final data = frozenV2Snapshot();
      final dates = data.applications.map((item) => item.appliedAt);
      expect(data.applications.length, 8);
      expect(
        weeklyTrendBuckets(
          appliedDates: dates,
          referenceDate: data.referenceDate,
        ).values,
        orderedEquals([4, 4, 0]),
      );
      expect(
        calculateActivityStreak(
          referenceDate: data.referenceDate,
          appliedDates: dates,
        ).consecutiveWeeks,
        2,
      );
      final google = data.applications.singleWhere((app) => app.id == 'google');
      expect(google.appliedAt, DateTime.utc(2026, 11, 10));
      expect(google.documentIds, ['doc-cv']);
    },
  );
  test(
    'Sunday layout handles five and six rows, leap days, and year transitions',
    () {
      final november = ScheduleFormat.monthSlots(DateTime.utc(2026, 11));
      expect(november.length, 35);
      expect(november.first, DateTime.utc(2026, 11, 1));
      expect(november[29], DateTime.utc(2026, 11, 30));
      expect(november.skip(30), everyElement(isNull));
      final august = ScheduleFormat.monthSlots(DateTime.utc(2026, 8));
      expect(august.length, 42);
      expect(august[6], DateTime.utc(2026, 8, 1));
      expect(
        ScheduleFormat.monthSlots(DateTime.utc(2028, 2))
            .whereType<DateTime>()
            .length,
        29,
      );
      expect(
        ScheduleFormat.monthDistance(
          DateTime.utc(2026, 12),
          DateTime.utc(2027, 1),
        ),
        1,
      );
    },
  );

  for (final width in [320.0, 360.0, 393.0]) {
    for (final theme in [AppTheme.light, AppTheme.midnight]) {
      testWidgets(
        'Month grid and WIB section separation at $width ${theme.brightness.name}',
        (tester) async {
          tester.view.physicalSize = Size(width, 852);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final semantics = tester.ensureSemantics();
          addTearDown(semantics.dispose);

          final snapshot = frozenV2Snapshot();
          final store = JobTrailStore.connected(
            FakeJobTrailRepository(() async => snapshot),
          );
          final navigation = AppNavigation(store);
          addTearDown(store.dispose);
          addTearDown(navigation.dispose);
          await store.refresh();
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: ScheduleScreen(
                  store: store,
                  navigation: navigation,
                  monthCalendar: true,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSize(key('schedule-day-2026-11-01')).width,
            greaterThanOrEqualTo(44),
          );
          expect(tester.getSize(key('schedule-day-2026-11-01')).height, 48);
          expect(
            tester.getCenter(key('schedule-day-2026-11-01')).dx,
            tester.getCenter(key('schedule-day-2026-11-08')).dx,
          );
          expect(
            find.bySemanticsLabel(RegExp('Senin 16 November, hari ini')),
            findsOneWidget,
          );
          await tester.tap(key('schedule-day-2026-11-18'));
          await tester.pumpAndSettle();
          expect(find.text('Agenda Hari Terpilih'), findsOneWidget);
          expect(find.text('Agenda Berikutnya'), findsOneWidget);
          await tester.scrollUntilVisible(key('agenda-test'), 150);
          expect(find.text('10.00'), findsOneWidget);
          expect(find.text('14.00'), findsOneWidget);
          final calendar = key('schedule-month-title');
          await tester.scrollUntilVisible(calendar, -150);
          await tester.tap(key('schedule-month-next'));
          await tester.pumpAndSettle();
          expect(find.text('Desember 2026'), findsOneWidget);
          expect(key('schedule-day-2026-11-18'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
