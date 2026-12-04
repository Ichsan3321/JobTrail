import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/core/theme/app_motion.dart';
import 'package:jobtrail/core/theme/app_theme.dart';
import 'package:jobtrail/widgets/app_button.dart';
import 'package:jobtrail/widgets/app_feedback.dart';
import 'package:jobtrail/widgets/app_interactive_surface.dart';
import 'package:jobtrail/widgets/app_skeleton.dart';
import 'package:jobtrail/widgets/app_task_overlay.dart';

import '../tool/ui_foundations_demo.dart';

void _size(WidgetTester tester, double width, [double height = 852]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _harness(Widget child, {bool reduced = false}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: child!,
  ),
  home: Scaffold(body: child),
);

const _surface = ValueKey('task-surface');
const _open = ValueKey('open-task');

Widget _invoker({
  Future<bool> Function()? canDismiss,
  FocusNode? focus,
  VoidCallback? hitBackground,
  AppTaskPlacement placement = AppTaskPlacement.adaptive,
}) => Builder(
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppButton(label: 'Aksi latar', onPressed: hitBackground),
      AppButton(
        key: _open,
        label: 'Buka dialog',
        focusNode: focus,
        autofocus: focus != null,
        onPressed: () => showAppTask<void>(
          context,
          placement: placement,
          canDismiss: canDismiss,
          returnFocus: focus,
          builder: (taskContext, actions) => AppTaskLayout(
            key: _surface,
            title: 'Pratinjau lamaran',
            onDismiss: actions.dismiss,
            dragHandle: MediaQuery.sizeOf(taskContext).width < 768,
            body: Column(
              children: [
                const TextField(
                  decoration: InputDecoration(labelText: 'Catatan'),
                ),
                Text('Catatan lamaran ' * 110),
              ],
            ),
            footer: AppButton(label: 'Selesai', onPressed: actions.complete),
          ),
        ),
      ),
    ],
  ),
);

void main() {
  test(
    'GSM ink on primary and feedback surfaces clears normal-text contrast',
    () {
      double contrast(Color foreground, Color background) {
        final a = foreground.computeLuminance() + .05;
        final b = background.computeLuminance() + .05;
        return a > b ? a / b : b / a;
      }

      expect(
        contrast(AppColors.white, AppColors.primaryDark),
        greaterThan(4.5),
      );
      expect(contrast(AppColors.white, AppColors.navy), greaterThan(4.5));
      expect(
        contrast(AppColors.primaryDark, AppColors.primaryLight),
        greaterThan(4.5),
      );
      expect(contrast(AppColors.error, AppColors.errorTint), greaterThan(4.5));
    },
  );

  testWidgets('button targets and loading prevent duplicate actions', (
    tester,
  ) async {
    int hits = 0;
    Widget button({String? loading}) => Align(
      alignment: Alignment.topLeft,
      child: AppButton(
        label: 'Simpan',
        loadingLabel: loading,
        onPressed: () => hits++,
      ),
    );
    await tester.pumpWidget(_harness(button()));
    await tester.tap(find.text('Simpan'));
    expect(hits, 1);
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(48),
    );
    await tester.pumpWidget(_harness(button(loading: 'Menyimpan')));
    await tester.tap(find.text('Menyimpan'));
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(hits, 1);
  });

  testWidgets('selection persists under independent keyboard focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _harness(
        AppInteractiveSurface(
          focusNode: focus,
          selected: true,
          onPressed: () {},
          child: const Text('Interview'),
        ),
      ),
    );
    final container = find.descendant(
      of: find.byType(AppInteractiveSurface),
      matching: find.byType(AnimatedContainer),
    );
    BoxDecoration decoration() =>
        tester.widget<AnimatedContainer>(container).decoration!
            as BoxDecoration;
    expect(decoration().color, AppColors.primaryLight);
    expect((decoration().border! as Border).top.color, AppColors.border);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(decoration().color, AppColors.primaryLight);
    expect((decoration().border! as Border).top.color, AppColors.primaryDark);
  });

  for (final width in [320.0, 393.0, 768.0, 1440.0]) {
    testWidgets('task placement and scrim fill the viewport at $width', (
      tester,
    ) async {
      _size(tester, width, width == 1440 ? 900 : 852);
      int backgroundHits = 0;
      await tester.pumpWidget(
        _harness(_invoker(hitBackground: () => backgroundHits++)),
      );
      await tester.tap(find.byKey(_open));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(_surface));
      if (width < 768) {
        expect(rect.bottom, 852);
        expect(rect.width, width);
      } else {
        expect(rect.center.dx, closeTo(width / 2, 1));
        expect(rect.width, lessThan(width));
        expect(rect.center.dy, closeTo(tester.view.physicalSize.height / 2, 1));
      }
      final barrier = find.byType(ModalBarrier).last;
      expect(tester.getRect(barrier), Offset.zero & tester.view.physicalSize);
      expect(tester.widget<ModalBarrier>(barrier).color, AppOverlay.taskScrim);
      await tester.tapAt(tester.getCenter(find.text('Aksi latar')));
      await tester.pumpAndSettle();
      expect(backgroundHits, 0);
      expect(find.byKey(_surface), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('keyboard insets preserve access to the modal footer', (
    tester,
  ) async {
    _size(tester, 320);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_harness(_invoker()));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_surface)).bottom, 572);
    expect(find.text('Selesai').hitTestable(), findsOneWidget);
    final body = find
        .descendant(of: find.byKey(_surface), matching: find.byType(Scrollable))
        .first;
    await tester.drag(body, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Selesai').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'one task, a guarded Back and Escape, and contextual focus return',
    (tester) async {
      _size(tester, 1440, 900);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var release = false;
      var guardCalls = 0;
      await tester.pumpWidget(
        _harness(
          _invoker(
            focus: focus,
            placement: AppTaskPlacement.confirmation,
            canDismiss: () async {
              guardCalls++;
              return release;
            },
          ),
          reduced: true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(_surface), findsOneWidget);
      final route = ModalRoute.of(tester.element(find.byKey(_surface)))!;
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);
      expect(
        tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color,
        AppOverlay.criticalScrim,
      );

      final second = showAppTask<void>(
        tester.element(find.byKey(_surface)),
        builder: (_, _) => const Text('Second task'),
      );
      await second;
      expect(find.text('Second task'), findsNothing);
      await tester.tapAt(const Offset(12, 25));
      expect(guardCalls, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(guardCalls, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(guardCalls, 2);
      expect(find.byKey(_surface), findsOneWidget);

      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focus.hasFocus, isFalse);
      }
      release = true;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(_surface), findsNothing);
      expect(focus.hasFocus, isTrue);
    },
  );

  testWidgets('open desktop dialog reflows to a bottom sheet at 320 px', (
    tester,
  ) async {
    _size(tester, 1440, 900);
    await tester.pumpWidget(_harness(_invoker()));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_surface)).center, const Offset(720, 450));
    tester.view.physicalSize = const Size(320, 852);
    await tester.pumpAndSettle();
    final mobileTask = tester.getRect(find.byKey(_surface));
    expect(mobileTask.width, 320);
    expect(mobileTask.bottom, 852);
    expect(tester.takeException(), isNull);
  });

  testWidgets('normal sheet uses the accepted entrance and exit timings', (
    tester,
  ) async {
    _size(tester, 393);
    await tester.pumpWidget(_harness(_invoker()));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    final route = ModalRoute.of(tester.element(find.byKey(_surface)))!;
    expect(route.transitionDuration, AppMotion.sheetIn);
    expect(route.reverseTransitionDuration, AppMotion.sheetOut);
  });

  testWidgets('shimmer stops offstage, on background and when reduced', (
    tester,
  ) async {
    Widget skeleton({bool visible = true, bool reduced = false}) => _harness(
      AppSkeleton(
        label: 'Memuat lamaran',
        visible: visible,
        child: const AppSkeletonShape(width: 100, height: 16),
      ),
      reduced: reduced,
    );
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(skeleton());
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(find.bySemanticsLabel('Memuat lamaran'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(skeleton(visible: false));
    expect(find.byType(ShaderMask), findsNothing);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 40),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(skeleton());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byType(ShaderMask), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.byType(ShaderMask), findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(ShaderMask), findsOneWidget);

    await tester.pumpWidget(skeleton(reduced: true));
    expect(find.byType(ShaderMask), findsNothing);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 40),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'initial loading ends immediately and warm refresh retains content',
    (tester) async {
      Widget region({
        required bool initial,
        required bool cached,
        bool refresh = false,
      }) => _harness(
        AppSnapshotRegion(
          initialLoading: initial,
          hasSnapshot: cached,
          refreshing: refresh,
          loadingLabel: 'Memuat lamaran',
          placeholder: const AppSkeletonShape(width: 100, height: 16),
          content: const Text('Rekam lamaran Nusa Digital'),
        ),
      );
      await tester.pumpWidget(region(initial: true, cached: false));
      expect(find.byType(AppSkeleton), findsOneWidget);
      await tester.pumpWidget(region(initial: false, cached: true));
      expect(find.byType(AppSkeleton), findsNothing);
      expect(find.text('Rekam lamaran Nusa Digital'), findsOneWidget);
      final contentElement = tester.element(
        find.text('Rekam lamaran Nusa Digital'),
      );
      await tester.pumpWidget(
        region(initial: true, cached: true, refresh: true),
      );
      expect(find.text('Memuat ulang'), findsOneWidget);
      expect(
        tester.element(find.text('Rekam lamaran Nusa Digital')),
        same(contentElement),
      );
      expect(find.byType(AppSkeleton), findsNothing);
    },
  );

  testWidgets('offline demo applies its edit guard without stacking tasks', (
    tester,
  ) async {
    _size(tester, 393);
    await tester.pumpWidget(const FoundationsDemo());
    await tester.tap(find.text('Ubah catatan'));
    await tester.pump();
    await tester.pump(AppMotion.sheetIn);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Catatan'),
      'Persiapan portofolio',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    expect(find.byType(ModalBarrier), findsWidgets);
    await tester.tap(find.text('Lanjut mengedit'));
    await tester.pump();
    expect(find.text('Persiapan portofolio'), findsOneWidget);
    await tester.tap(find.text('Simpan catatan'));
    await tester.pump();
    await tester.pump(AppMotion.sheetOut);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Catatan contoh tersimpan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
