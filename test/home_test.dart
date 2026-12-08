import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:jobtrail/app.dart';
import 'package:jobtrail/widgets/app_task_overlay.dart';

void main() {
  testWidgets('weekday labels fit their goal controls on small screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (size, scale) in [
      (const Size(393, 852), 1.0),
      (const Size(320, 640), 1.5),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
      final goal = find.byKey(const ValueKey('home-weekly-goal'));
      await tester.scrollUntilVisible(
        goal,
        80,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('home-content')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(goal);
      await tester.pumpAndSettle();

      for (final day in ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']) {
        final label = find.text('$day\n0');
        await tester.scrollUntilVisible(
          label,
          72,
          scrollable: find.descendant(
            of: find.byType(AppTaskLayout),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: label, matching: find.byType(RichText)),
        );
        final boxes = paragraph.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 3),
        );
        expect(boxes.map((box) => box.top).toSet(), hasLength(1));
        expect(boxes.single.right, lessThanOrEqualTo(paragraph.size.width));
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('weekly goal is a keyboard focusable semantic button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
    final goal = find.byKey(const ValueKey('home-weekly-goal'));
    expect(
      tester.getSemantics(goal),
      matchesSemantics(
        label: 'Detail target mingguan',
        value: '0 dari 8 lamaran, 0,0%. Streak 3 minggu.',
        isButton: true,
        isFocusable: true,
        hasFocusAction: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    final ink = find.descendant(of: goal, matching: find.byType(InkWell));
    bool goalFocused() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<InkWell>() ==
        tester.widget<InkWell>(ink);
    for (var i = 0; i < 30 && !goalFocused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(goalFocused(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Target Mingguan'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 30 && !goalFocused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(goalFocused(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('Target Mingguan'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('S01')), findsOneWidget);
  });
  testWidgets('notifications filter, mark read and dismiss', (tester) async {
    await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Belum dibaca 0'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada notifikasi belum dibaca.'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('S01')), findsOneWidget);
  });
  testWidgets('weekly activity selection and dismissal', (tester) async {
    await tester.pumpWidget(const JobTrailApp(showAuthentication: false));
    await tester.tap(find.byKey(const ValueKey('home-weekly-goal')));
    await tester.pumpAndSettle();
    expect(find.text('Target Mingguan'), findsOneWidget);
    await tester.tap(find.text('Sen\n0'));
    await tester.pumpAndSettle();
    expect(find.text('16/11/2026: 0 lamaran'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tambah Lamaran'), findsOneWidget);
  });
}
