import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/data/jobtrail_repository.dart';
import 'package:jobtrail/screens/home/home_loading.dart';
import 'package:jobtrail/widgets/app_task_overlay.dart';

import '../tool/auth_home_demo.dart';
import 'support/fake_jobtrail_repository.dart';

void _viewport(WidgetTester tester, Size size, {double scale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _app(OfflineAuth auth, FakeJobTrailRepository repo) => JobTrailApp(
  authProvider: auth,
  disposeSessionProvider: true,
  repositoryFactory: (_) => repo,
);

void main() {
  testWidgets(
    'first read reveals only placeholders, resting and warm-refresh states use the same records',
    (tester) async {
      _viewport(tester, const Size(393, 852));
      final initial = Completer<JobTrailSnapshot>();
      final refresh = Completer<JobTrailSnapshot>();
      final repo = FakeJobTrailRepository(() => initial.future);
      await tester.pumpWidget(_app(OfflineAuth(view: 'home'), repo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byType(HomeLoading), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
      expect(find.text('Lentera Tech'), findsNothing);
      expect(find.text('2 dari 8 lamaran'), findsNothing);

      initial.complete(demoSnapshot());
      await tester.pumpAndSettle();
      expect(find.byType(HomeLoading), findsNothing);
      expect(find.text('Lentera Tech'), findsOneWidget);
      expect(find.text('2 dari 8 lamaran'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('Total lamaran'), findsOneWidget);

      repo.read = () => refresh.future;
      await tester.tap(find.byTooltip('Buka menu akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Muat ulang data'));
      await tester.pump();
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeLoading), findsNothing);
      expect(find.text('Memuat ulang data'), findsOneWidget);
      expect(find.text('Lentera Tech'), findsOneWidget);

      refresh.completeError(const RepositoryFailure(RepositoryIssue.network));
      await tester.pumpAndSettle();
      expect(find.textContaining('Snapshot terakhir.'), findsOneWidget);
      expect(find.text('Lentera Tech'), findsOneWidget);
    },
  );

  testWidgets(
    'initial error retries into the real empty state without chart or agenda data',
    (tester) async {
      final next = Completer<JobTrailSnapshot>();
      final repo = FakeJobTrailRepository(
        () => throw const RepositoryFailure(RepositoryIssue.network),
      );
      await tester.pumpWidget(_app(OfflineAuth(view: 'home'), repo));
      await tester.pumpAndSettle();
      expect(find.text('Data JobTrail belum dapat dimuat'), findsOneWidget);
      expect(find.byType(HomeLoading), findsNothing);
      repo.read = () => next.future;
      await tester.tap(find.text('Coba lagi'));
      await tester.pump();
      expect(find.byType(HomeLoading), findsOneWidget);
      next.complete(demoSnapshot(empty: true));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada lamaran.'), findsOneWidget);
      expect(find.text('Tidak ada jadwal mendatang.'), findsOneWidget);
    },
  );

  testWidgets(
    '320px Account sheet dims the whole viewport and can cancel then sign out',
    (tester) async {
      _viewport(tester, const Size(320, 852), scale: 2);
      await tester.pumpWidget(
        _app(
          OfflineAuth(view: 'home', longText: true),
          FakeJobTrailRepository(() => demoSnapshot(longText: true)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Buka menu akun'));
      await tester.pumpAndSettle();
      final sheet = find.byType(AppTaskLayout);
      expect(tester.getRect(sheet).bottom, 852);
      final barrier = find.byType(ModalBarrier).last;
      expect(tester.getRect(barrier), const Rect.fromLTWH(0, 0, 320, 852));
      expect(tester.widget<ModalBarrier>(barrier).color, AppOverlay.taskScrim);
      expect(find.textContaining('@example.invalid'), findsOneWidget);
      await tester.ensureVisible(find.text('Keluar'));
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(find.byType(AppTaskLayout), findsOneWidget);
      expect(find.text('Keluar dari JobTrail?'), findsOneWidget);
      expect(
        tester.widget<ModalBarrier>(barrier).color,
        AppOverlay.criticalScrim,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Muat ulang data'), findsOneWidget);

      await tester.ensureVisible(find.text('Keluar'));
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, keluar'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(FilledButton, 'Masuk ke JobTrail'),
        findsOneWidget,
      );
      expect(find.text('Lentera Tech'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'recovery callback shows confirmation only after the password operation returns signed out',
    (tester) async {
      final auth = OfflineAuth(view: 'recovery');
      await tester.pumpWidget(_app(auth, FakeJobTrailRepository(demoSnapshot)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('S01')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('auth-field-password')),
        'fixture-password',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-field-confirm')),
        'fixture-password',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, 'Simpan Password Baru'),
      );
      await tester.pump();
      expect(find.text('Password berhasil diperbarui.'), findsNothing);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(FilledButton, 'Masuk ke JobTrail'),
        findsOneWidget,
      );
      expect(find.text('Password berhasil diperbarui.'), findsOneWidget);
      expect(find.byKey(const ValueKey('S01')), findsNothing);
    },
  );

  testWidgets(
    'desktop account is anchored and Escape returns to the invoking surface',
    (tester) async {
      _viewport(tester, const Size(1440, 900));
      await tester.pumpWidget(
        _app(OfflineAuth(view: 'home'), FakeJobTrailRepository(demoSnapshot)),
      );
      await tester.pumpAndSettle();
      final trigger = find.byTooltip('Buka menu akun');
      final triggerRect = tester.getRect(trigger);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final panelRect = tester.getRect(find.byType(AppTaskLayout));
      expect(panelRect.right, closeTo(triggerRect.right, 1));
      expect(panelRect.top, greaterThan(triggerRect.bottom));
      expect(
        tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
        isNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AppTaskLayout), findsNothing);
      expect(trigger.hitTestable(), findsOneWidget);
    },
  );
}
