import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/data/jobtrail_store.dart';
import 'package:jobtrail/screens/board/board_screen.dart';
import 'package:jobtrail/widgets/app_skeleton.dart';

import '../tool/auth_home_demo.dart' show demoSnapshot;
import 'support/fake_jobtrail_repository.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

Future<void> openBoard(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
  await tester.tap(keyed('nav-board'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Board skeleton follows the first read and leaves a cached refresh readable',
    (tester) async {
      final initial = Completer<JobTrailSnapshot>();
      final next = Completer<JobTrailSnapshot>();
      final repository = FakeJobTrailRepository(() => initial.future);
      final store = JobTrailStore.connected(repository);
      final navigation = AppNavigation(store);
      addTearDown(navigation.dispose);
      addTearDown(store.dispose);
      unawaited(store.refresh());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: BoardScreen(store: store, navigation: navigation),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(AppSkeleton), findsOneWidget);
      expect(find.text('Lentera Tech'), findsNothing);
      await tester.pumpAndSettle();
      initial.complete(demoSnapshot());
      await tester.pumpAndSettle();
      expect(find.byType(AppSkeleton), findsNothing);
      expect(find.text('Lentera Tech'), findsOneWidget);

      repository.read = () => next.future;
      unawaited(store.refresh());
      await tester.pump();
      expect(find.byType(AppSkeleton), findsNothing);
      expect(find.text('Lentera Tech'), findsOneWidget);
      next.complete(demoSnapshot(empty: true));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada lamaran.'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile preview anchors, blocks the Board, and keeps status in one task',
    (tester) async {
      await openBoard(tester, const Size(393, 852));
      final addCenter = tester.getCenter(keyed('board-add'));
      await tester.ensureVisible(keyed('application-app-nusa'));
      await tester.pumpAndSettle();
      await tester.tap(keyed('application-app-nusa'));
      await tester.pumpAndSettle();

      final preview = keyed('board-preview');
      expect(tester.getRect(preview).bottom, 852);
      final scrim = find.byWidgetPredicate(
        (widget) =>
            widget is ModalBarrier && widget.color == AppOverlay.taskScrim,
      );
      expect(tester.getSize(scrim), const Size(393, 852));
      await tester.tapAt(addCenter);
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      expect(keyed('S04'), findsNothing);

      await tester.tap(keyed('board-preview-status'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Status'), findsOneWidget);
      expect(scrim, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(keyed('S02'), findsOneWidget);
    },
  );

  testWidgets('desktop selection changes the live preview without a modal', (
    tester,
  ) async {
    await openBoard(tester, const Size(1440, 900));
    final company = keyed('board-preview-company');
    expect(tester.widget<Text>(company).data, 'Lentera Tech');
    await tester.tap(keyed('application-app-nusa'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(company).data, 'Nusa Digital');
    expect(tester.getTopLeft(company).dx, greaterThan(850));
    expect(find.byType(ModalBarrier).hitTestable(), findsNothing);
    await tester.tap(keyed('board-preview-detail'));
    await tester.pumpAndSettle();
    expect(keyed('S03'), findsOneWidget);
    expect(tester.widget<Text>(keyed('detail-company')).data, 'Nusa Digital');
  });
}
