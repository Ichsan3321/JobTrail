import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/screens/auth/auth_brand.dart';
import 'package:jobtrail/screens/auth/auth_screen.dart';
import 'package:jobtrail/screens/auth/session_splash.dart';

import 'auth_audit_test.dart' show AuditProvider;

void main() {
  for (final viewport in [
    const Size(320, 852),
    const Size(393, 852),
    const Size(768, 900),
    const Size(1440, 900),
  ]) {
    testWidgets('branded session resolution fits $viewport at 2x text', (
      tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MaterialApp(home: SessionSplash()));
      expect(tester.widget<AuthBrand>(find.byType(AuthBrand)).size, 46);
      expect(find.text('Catatan karier personal'), findsOneWidget);
      expect(find.text('Memeriksa sesi'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'session resolution controls splash lifetime without a minimum delay',
    (tester) async {
      final pending = AuditProvider()..holdRestore = true;
      await tester.pumpWidget(JobTrailApp(authProvider: pending));
      expect(find.byType(SessionSplash), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);
      pending.pendingRestore.complete(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 230));
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.byType(SessionSplash), findsNothing);
      expect(find.byKey(const ValueKey('S01')), findsNothing);
    },
  );

  testWidgets('replacement session removes Home while resolution is pending', (
    tester,
  ) async {
    final restored = AuditProvider()..session = true;
    await tester.pumpWidget(JobTrailApp(authProvider: restored));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('S01')), findsOneWidget);
    final pending = AuditProvider()..holdRestore = true;
    await tester.pumpWidget(JobTrailApp(authProvider: pending));
    expect(find.byKey(const ValueKey('S01')), findsNothing);
    expect(find.byType(SessionSplash), findsOneWidget);
    pending.pendingRestore.complete(false);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, 'Masuk ke JobTrail'),
      findsOneWidget,
    );
  });

  testWidgets(
    'mid-startup reduced motion leaves the released validation available',
    (tester) async {
      final pending = AuditProvider()..holdRestore = true;
      await tester.pumpWidget(JobTrailApp(authProvider: pending));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      pending.pendingRestore.complete(false);
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Masuk ke JobTrail');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('Wajib diisi.'), findsNWidgets(2));
    },
  );
}
