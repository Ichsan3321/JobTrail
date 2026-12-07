import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/core/theme/app_palette.dart';
import 'package:jobtrail/core/theme/theme_preference.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/widgets/app_shell.dart';
import 'package:jobtrail/widgets/app_task_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jobtrail_persistence_test.dart' show TestSession, snapshot;
import 'support/fake_jobtrail_repository.dart';

void main() {
  test('frozen theme colors and status contrast pairs', () {
    expect(AppPalette.light.background.toARGB32(), 0xFFF5F4F0);
    expect(AppPalette.midnight.primary.toARGB32(), 0xFF9485F5);
    expect(AppPalette.midnight.scrim.toARGB32(), 0x9907080F);
    for (final palette in [AppPalette.light, AppPalette.midnight]) {
      for (final status in RecruitmentStatus.values) {
        final ink = palette.statusInk(status).computeLuminance();
        final background = palette.statusContainer(status).computeLuminance();
        final contrast = ink > background
            ? (ink + .05) / (background + .05)
            : (background + .05) / (ink + .05);
        expect(contrast, greaterThanOrEqualTo(4.5), reason: status.name);
      }
    }
  });

  test(
    'preferences start at system and restore the most recent choice',
    () async {
      SharedPreferences.setMockInitialValues({});
      final initial = await ThemePreference.restore();
      addTearDown(initial.dispose);
      expect(initial.mode, ThemeMode.system);
      final dark = initial.setMode(ThemeMode.dark);
      final light = initial.setMode(ThemeMode.light);
      await Future.wait([dark, light]);
      final restored = await ThemePreference.restore();
      addTearDown(restored.dispose);
      expect(restored.mode, ThemeMode.light);
      await restored.setMode(ThemeMode.dark);
      final reopened = await ThemePreference.restore();
      addTearDown(reopened.dispose);
      expect(reopened.mode, ThemeMode.dark);
      await reopened.setMode(ThemeMode.system);
      final reset = await ThemePreference.restore();
      addTearDown(reset.dispose);
      expect(reset.mode, ThemeMode.system);
    },
  );

  testWidgets(
    'Account switches mode above Board and preserves filter and navigator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final preference = ThemePreference();
      addTearDown(preference.dispose);
      final repo = FakeJobTrailRepository(snapshot);

      await tester.pumpWidget(
        JobTrailApp(
          authProvider: TestSession(displayName: 'Nara'),
          repositoryFactory: (_) => repo,
          disposeSessionProvider: true,
          themePreference: preference,
        ),
      );
      await tester.pumpAndSettle();
      final shell = tester.widget<AppShell>(find.byType(AppShell));
      final navigation = shell.navigation;
      await tester.tap(find.byKey(const ValueKey('nav-board')));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('board-search'));
      await tester.enterText(search, 'Synthetic');
      await tester.pumpAndSettle();
      final route = ModalRoute.of(tester.element(search));
      final originalReads = repo.reads;

      await tester.tap(find.byTooltip('Buka menu akun'));
      await tester.pumpAndSettle();
      final overlay = find.byType(AppTaskLayout);
      final toggle = find.byKey(const ValueKey('account-theme-toggle'));
      expect(overlay, findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(overlay, findsOneWidget);
      expect(find.text('Midnight'), findsOneWidget);
      expect(Theme.of(tester.element(overlay)).brightness, Brightness.dark);
      expect(Theme.of(tester.element(search)).brightness, Brightness.dark);

      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppShell>(find.byType(AppShell)).navigation,
        same(navigation),
      );
      expect(ModalRoute.of(tester.element(search)), same(route));
      expect(tester.widget<TextField>(search).controller?.text, 'Synthetic');
      expect(repo.reads, originalReads);
      expect(tester.takeException(), isNull);
    },
  );
}
