import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_layout.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/theme_preference.dart';
import '../data/jobtrail_repository.dart';
import '../data/jobtrail_store.dart';
import 'app_button.dart';
import 'app_feedback.dart';
import 'app_task_overlay.dart';

class AccountAvatar extends StatelessWidget {
  const AccountAvatar({super.key, required this.name, this.size = 48});
  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final display = name?.trim();
    final palette = AppPalette.of(context);
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: AppPalette.of(context).primaryContainer,
        foregroundColor: palette.onPrimaryContainer,
        child: display == null || display.isEmpty
            ? const Icon(Icons.person_outline_rounded)
            : Text(
                display.characters.first.toUpperCase(),
                style: palette.typography.strong.copyWith(
                  color: palette.onPrimaryContainer,
                ),
              ),
      ),
    );
  }
}

enum _AccountChoice { leave }

Future<void> showAccountOverlay({
  required BuildContext anchor,
  required FocusNode focus,
  required JobTrailStore store,
  required String? name,
  required String? email,
  required VoidCallback signOut,
}) async {
  while (anchor.mounted) {
    final choice = await showAppTask<_AccountChoice>(
      anchor,
      anchor: anchor,
      placement: AppTaskPlacement.contextual,
      returnFocus: focus,
      builder: (context, actions) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final palette = AppPalette.of(context);
          final preference = ThemePreferenceScope.maybeOf(context);
          final midnight = Theme.of(context).brightness == Brightness.dark;
          final refreshing = store.isRefreshing;
          final failed = store.phase == StorePhase.error;
          return AppTaskLayout(
            title: 'Akun Saya',
            onDismiss: actions.dismiss,
            dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppPalette.of(context).primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Row(
                      children: [
                        AccountAvatar(name: name),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name?.trim().isNotEmpty == true
                                    ? name!
                                    : 'Nama tidak tersedia',
                                style: palette.typography.cardTitle,
                              ),
                              Text(
                                email ?? 'Email tidak tersedia',
                                style: palette.typography.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (failed && !refreshing)
                  AppFeedback(
                    kind: AppFeedbackKind.error,
                    title: 'Sinkronisasi gagal.',
                    detail:
                        store.failure?.issue.message ??
                        RepositoryIssue.unexpected.message,
                  )
                else
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: refreshing ? palette.primary : palette.success,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            refreshing
                                ? 'Memuat ulang data akun…'
                                : 'Terhubung ke JobTrail',
                            style: palette.typography.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                if (preference != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text('TAMPILAN', style: palette.typography.metadata),
                  ),
                  SwitchListTile(
                    key: const ValueKey('account-theme-toggle'),
                    title: Text('Tema aplikasi', style: palette.typography.strong),
                    subtitle: Text(
                      midnight ? 'Midnight' : 'Mode terang',
                      style: palette.typography.caption,
                    ),
                    value: midnight,
                    thumbIcon: WidgetStatePropertyAll(
                      Icon(
                        midnight
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                        size: 18,
                      ),
                    ),
                    minTileHeight: AppControl.target.height,
                    tileColor: palette.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                    onChanged: (enabled) => preference.setMode(
                      enabled ? ThemeMode.dark : ThemeMode.light,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                ListTile(
                  title: Text('Muat ulang data', style: palette.typography.strong),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  minTileHeight: 48,
                  tileColor: palette.surfaceContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  enabled: !refreshing && !store.isMutating,
                  onTap: refreshing || store.isMutating ? null : store.refresh,
                ),
                Divider(height: AppSpacing.lg, color: palette.outlineVariant),
                AppButton(
                  label: 'Keluar',
                  kind: AppButtonKind.destructive,
                  onPressed: () => actions.complete(_AccountChoice.leave),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (choice != _AccountChoice.leave || !anchor.mounted) return;
    final confirmed = await showAppTask<bool>(
      anchor,
      placement: AppTaskPlacement.confirmation,
      returnFocus: focus,
      builder: (context, actions) => AppTaskLayout(
        title: 'Keluar dari JobTrail?',
        onDismiss: actions.dismiss,
        body: const Text('Masuk kembali untuk membuka data akun Anda.'),
        footer: Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppButton(
              label: 'Batal',
              kind: AppButtonKind.secondary,
              onPressed: () => actions.complete(false),
            ),
            AppButton(
              label: 'Ya, keluar',
              kind: AppButtonKind.destructive,
              onPressed: () => actions.complete(true),
            ),
          ],
        ),
      ),
    );
    if (!anchor.mounted) return;
    if (confirmed == true) {
      signOut();
      return;
    }
  }
}
