import 'package:flutter/material.dart';
import 'package:jobtrail/core/constants/app_tokens.dart';
import 'package:jobtrail/core/routes/app_navigation.dart';
import 'package:jobtrail/core/theme/app_layout.dart';
import 'package:jobtrail/core/theme/app_motion.dart';
import 'package:jobtrail/core/theme/app_theme.dart';
import 'package:jobtrail/data/mock_data.dart';
import 'package:jobtrail/models/recruitment_status.dart';
import 'package:jobtrail/widgets/app_button.dart';
import 'package:jobtrail/widgets/app_feedback.dart';
import 'package:jobtrail/widgets/app_interactive_surface.dart';
import 'package:jobtrail/widgets/app_skeleton.dart';
import 'package:jobtrail/widgets/app_task_overlay.dart';
import 'package:jobtrail/widgets/bottom_navbar.dart';
import 'package:jobtrail/widgets/input_field.dart';
import 'package:jobtrail/widgets/status_chip.dart';

void main() => runApp(const FoundationsDemo());

class FoundationsDemo extends StatefulWidget {
  const FoundationsDemo({super.key});

  @override
  State<FoundationsDemo> createState() => _FoundationsDemoState();
}

class _FoundationsDemoState extends State<FoundationsDemo> {
  bool _reduceMotion = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    title: 'JobTrail · Demo komponen',
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations:
            _reduceMotion || MediaQuery.disableAnimationsOf(context),
      ),
      child: child!,
    ),
    home: _Workshop(
      reduceMotion: _reduceMotion,
      onMotionChanged: (value) => setState(() => _reduceMotion = value),
    ),
  );
}

enum _LoadCase { initial, ready, refresh, error }

class _Workshop extends StatefulWidget {
  const _Workshop({required this.reduceMotion, required this.onMotionChanged});

  final bool reduceMotion;
  final ValueChanged<bool> onMotionChanged;

  @override
  State<_Workshop> createState() => _WorkshopState();
}

class _WorkshopState extends State<_Workshop> {
  final _search = TextEditingController();
  final _recordFocus = FocusNode();
  final _fixture = MockData.applications.firstWhere(
    (application) => application.id == 'app-nusa',
  );
  AppTab _tab = AppTab.board;
  _LoadCase _load = _LoadCase.initial;
  RecruitmentStatus? _filter;
  bool _blur = false;

  @override
  void dispose() {
    _recordFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  void _preview() {
    showAppTask<void>(
      context,
      returnFocus: _recordFocus,
      blurBackdrop: _blur,
      builder: (context, actions) => AppTaskLayout(
        title: 'Pratinjau lamaran',
        onDismiss: actions.dismiss,
        dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Appointment(),
            const SizedBox(height: AppSpacing.md),
            Text(_fixture.company, style: AppTypography.heading),
            Text(_fixture.position),
            const SizedBox(height: AppSpacing.sm),
            StatusChip(status: _fixture.status),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${_fixture.source} · ${_fixture.location}',
              style: AppTypography.caption,
            ),
          ],
        ),
        footer: AppButton(
          label: 'Kembali ke Board',
          onPressed: actions.dismiss,
        ),
      ),
    );
  }

  Future<void> _confirm() async {
    final confirmed = await showAppTask<bool>(
      context,
      placement: AppTaskPlacement.confirmation,
      builder: (context, actions) => AppTaskLayout(
        title: 'Buang perubahan?',
        onDismiss: actions.dismiss,
        body: const Text('Catatan yang belum disimpan akan hilang.'),
        footer: Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.end,
          children: [
            AppButton(
              label: 'Lanjut mengedit',
              kind: AppButtonKind.secondary,
              onPressed: actions.dismiss,
            ),
            AppButton(
              label: 'Buang perubahan',
              kind: AppButtonKind.destructive,
              onPressed: () => actions.complete(true),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      showAppFeedback(context, 'Perubahan contoh dibuang');
    }
  }

  void _edit({bool usePanel = false}) {
    final draft = TextEditingController();
    final form = GlobalKey<FormState>();
    final discard = ValueNotifier(false);
    showAppTask<bool>(
          context,
          placement: usePanel
              ? AppTaskPlacement.sidePanel
              : AppTaskPlacement.adaptive,
          blurBackdrop: _blur,
          canDismiss: () {
            if (draft.text.isEmpty) return true;
            discard.value = true;
            return false;
          },
          builder: (context, actions) => ValueListenableBuilder(
            valueListenable: discard,
            builder: (context, confirming, _) => AppTaskLayout(
              title: confirming ? 'Buang perubahan?' : 'Ubah catatan',
              onDismiss: actions.dismiss,
              dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
              body: confirming
                  ? const Text(
                      'Kembali ke pengeditan untuk melanjutkan tanpa kehilangan catatan.',
                    )
                  : Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_fixture.company, style: AppTypography.strong),
                          const SizedBox(height: AppSpacing.sm),
                          InputField(
                            label: 'Catatan',
                            controller: draft,
                            maxLines: 3,
                            validator: (value) => value?.trim().isEmpty ?? true
                                ? 'Isi catatan contoh'
                                : null,
                          ),
                        ],
                      ),
                    ),
              footer: confirming
                  ? Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        AppButton(
                          label: 'Lanjut mengedit',
                          kind: AppButtonKind.secondary,
                          onPressed: () => discard.value = false,
                        ),
                        AppButton(
                          label: 'Buang perubahan',
                          kind: AppButtonKind.destructive,
                          onPressed: actions.complete,
                        ),
                      ],
                    )
                  : AppButton(
                      label: 'Simpan catatan',
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          actions.complete(true);
                        }
                      },
                    ),
            ),
          ),
        )
        .then((saved) {
          if (saved == true && mounted) {
            showAppFeedback(context, 'Catatan contoh tersimpan');
          }
        })
        .whenComplete(() {
          draft.dispose();
          discard.dispose();
        });
  }

  Widget _applications() {
    final query = _search.text.toLowerCase().trim();
    final matches =
        ('${_fixture.company} ${_fixture.position}'.toLowerCase().contains(
          query,
        )) &&
        (_filter == null || _fixture.status == _filter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Appointment(),
        const SizedBox(height: AppSpacing.lg),
        Text('Lamaran', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        InputField.search(
          label: 'Cari perusahaan atau posisi',
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppSelectionControl(
              label: 'Semua',
              selected: _filter == null,
              onPressed: () => setState(() => _filter = null),
            ),
            AppSelectionControl(
              label: 'Interview',
              selected: _filter == RecruitmentStatus.interview,
              onPressed: () =>
                  setState(() => _filter = RecruitmentStatus.interview),
            ),
            AppSelectionControl(
              label: 'Screening',
              selected: _filter == RecruitmentStatus.screening,
              onPressed: () =>
                  setState(() => _filter = RecruitmentStatus.screening),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (matches)
          AppInteractiveSurface(
            onPressed: _preview,
            focusNode: _recordFocus,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_fixture.company, style: AppTypography.section),
                Text(_fixture.position, style: AppTypography.body),
                const SizedBox(height: AppSpacing.xs),
                StatusChip(status: _fixture.status),
              ],
            ),
          )
        else
          const AppFeedback(
            kind: AppFeedbackKind.empty,
            title: 'Tidak ada lamaran yang cocok',
          ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          runSpacing: AppSpacing.xs,
          spacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppButton(
              label: 'Pratinjau',
              kind: AppButtonKind.secondary,
              onPressed: matches ? _preview : null,
            ),
            AppButton(
              label: 'Ubah catatan',
              kind: AppButtonKind.secondary,
              onPressed: _edit,
            ),
            AppContextMenu<String>(
              label: 'Opsi lamaran',
              entries: const [
                PopupMenuItem(value: 'panel', child: Text('Edit di panel')),
                PopupMenuItem(
                  value: 'discard',
                  child: Text('Konfirmasi buang'),
                ),
              ],
              onSelected: (value) =>
                  value == 'panel' ? _edit(usePanel: true) : _confirm(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          title: const Text('Kurangi gerakan'),
          value: widget.reduceMotion,
          onChanged: widget.onMotionChanged,
          contentPadding: EdgeInsets.zero,
        ),
        if (MediaQuery.sizeOf(context).width >= AppLayout.tablet)
          SwitchListTile(
            title: const Text('Kaburkan latar dialog'),
            value: _blur,
            onChanged: (value) => setState(() => _blur = value),
            contentPadding: EdgeInsets.zero,
          ),
      ],
    );
  }

  Widget _loading() {
    final initial = _load == _LoadCase.initial;
    final refreshing = _load == _LoadCase.refresh;
    final failed = _load == _LoadCase.error;
    final indigo = _tab == AppTab.statistics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Keadaan pemuatan',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          'Pilih kondisi untuk melihat perubahan pada data contoh.',
          style: AppTypography.body,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final (value, label) in [
              (_LoadCase.initial, 'Awal'),
              (_LoadCase.ready, 'Selesai'),
              (_LoadCase.refresh, 'Muat ulang'),
              (_LoadCase.error, 'Gagal'),
            ])
              AppSelectionControl(
                label: label,
                selected: _load == value,
                onPressed: () => setState(() => _load = value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AnimatedSwitcher(
          duration: AppMotion.duration(context, AppMotion.reveal),
          child: SizedBox(
            key: ValueKey(initial),
            child: Card(
              color: indigo && initial
                  ? AppColors.primaryDark
                  : AppColors.white,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: indigo && initial
                    ? AppSkeleton(
                        label: 'Memuat statistik',
                        tone: AppSkeletonTone.indigo,
                        visible: initial,
                        child: const _LoadingFixture(tab: AppTab.statistics),
                      )
                    : AppSnapshotRegion(
                        initialLoading: initial,
                        hasSnapshot: !initial && !failed,
                        refreshing: refreshing,
                        loadingLabel: 'Memuat data',
                        placeholder: _LoadingFixture(tab: _tab),
                        content: failed
                            ? AppFeedback(
                                kind: AppFeedbackKind.error,
                                title: 'Data gagal dimuat',
                                action: AppButton(
                                  label: 'Coba lagi',
                                  kind: AppButtonKind.secondary,
                                  onPressed: () =>
                                      setState(() => _load = _LoadCase.initial),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _fixture.company,
                                    style: AppTypography.strong,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(_fixture.position),
                                ],
                              ),
                      ),
              ),
            ),
          ),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [
              for (final child in previous)
                TickerMode(enabled: false, child: child),
              ?current,
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const AppFeedback(
          kind: AppFeedbackKind.confirmedReceipt,
          title: 'Perubahan diterima',
          detail: 'Muat ulang untuk melihat data terbaru.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: BottomNavbar(
      selectedTab: _tab,
      showIndicator: true,
      onSelected: (tab) => setState(() {
        _tab = tab;
        _load = _LoadCase.initial;
      }),
    ),
    body: SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        child: AppContentWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/home/auth-official-mark.png',
                      width: 32,
                      height: 32,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'JobTrail',
                      style: AppTypography.strong.copyWith(fontSize: 20),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Demo komponen',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (MediaQuery.sizeOf(context).width < AppLayout.tablet) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _applications(),
                          const SizedBox(height: AppSpacing.xl),
                          _loading(),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: _applications()),
                        const SizedBox(width: AppSpacing.xl),
                        Expanded(flex: 5, child: _loading()),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Appointment extends StatelessWidget {
  const _Appointment();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.primaryDark,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                '16',
                style: AppTypography.heading.copyWith(
                  fontSize: 30,
                  color: AppColors.mint,
                ),
              ),
              const Text('Nov', style: TextStyle(color: AppColors.white)),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Interview · 10.00 WIB',
                  style: AppTypography.strong.copyWith(color: AppColors.white),
                ),
                Text(
                  'Nusa Digital',
                  style: AppTypography.section.copyWith(color: AppColors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _LoadingFixture extends StatelessWidget {
  const _LoadingFixture({required this.tab});
  final AppTab tab;

  @override
  Widget build(BuildContext context) => switch (tab) {
    AppTab.home => const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppSkeletonShape.avatar(),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: AppSkeletonShape(height: 16)),
          ],
        ),
        SizedBox(height: AppSpacing.md),
        AppSkeletonShape(height: 72, radius: AppRadius.button),
        SizedBox(height: AppSpacing.md),
        _PlaceholderRecord(),
      ],
    ),
    AppTab.board => const Column(
      children: [
        _PlaceholderRecord(),
        SizedBox(height: AppSpacing.md),
        _PlaceholderRecord(),
      ],
    ),
    AppTab.schedule => const Column(
      children: [
        Row(
          children: [
            AppSkeletonShape(width: 12, height: 12, radius: AppRadius.chip),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: AppSkeletonShape(height: 14)),
          ],
        ),
        SizedBox(height: AppSpacing.md),
        _PlaceholderRecord(leadingWidth: 36),
      ],
    ),
    AppTab.documents => const Column(
      children: [
        _PlaceholderRecord(leadingWidth: 32),
        SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 156,
            child: AspectRatio(
              aspectRatio: 210 / 297,
              child: AppSkeletonShape(height: 220),
            ),
          ),
        ),
      ],
    ),
    AppTab.statistics => const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: AppSkeletonShape(height: 32)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: AppSkeletonShape(height: 32)),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: AppSkeletonShape(height: 32)),
          ],
        ),
        SizedBox(height: AppSpacing.md),
        AppSkeletonShape(height: 132, radius: AppRadius.button),
      ],
    ),
  };
}

class _PlaceholderRecord extends StatelessWidget {
  const _PlaceholderRecord({this.leadingWidth});
  final double? leadingWidth;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (leadingWidth case final width?) ...[
        AppSkeletonShape(width: width, height: 44),
        const SizedBox(width: AppSpacing.sm),
      ],
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FractionallySizedBox(
              widthFactor: .74,
              child: AppSkeletonShape(height: 16),
            ),
            SizedBox(height: AppSpacing.xs),
            AppSkeletonShape(height: 12),
            SizedBox(height: AppSpacing.xs),
            FractionallySizedBox(
              widthFactor: .38,
              child: AppSkeletonShape(height: 12),
            ),
          ],
        ),
      ),
    ],
  );
}
