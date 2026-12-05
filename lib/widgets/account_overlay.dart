import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_layout.dart';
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
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: AppColors.primaryLight,
        foregroundColor: AppColors.primaryDark,
        child: display == null || display.isEmpty
            ? const Icon(Icons.person_outline_rounded)
            : Text(
                display.characters.first.toUpperCase(),
                style: AppTypography.strong.copyWith(
                  color: AppColors.primaryDark,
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
          final refreshing = store.isRefreshing;
          final failed = store.phase == StorePhase.error;
          return AppTaskLayout(
            title: 'Akun JobTrail',
            onDismiss: actions.dismiss,
            dragHandle: MediaQuery.sizeOf(context).width < AppLayout.tablet,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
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
                                style: AppTypography.heading,
                              ),
                              Text(
                                email ?? 'Email tidak tersedia',
                                style: AppTypography.caption,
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
                          color: refreshing
                              ? AppColors.primary
                              : AppColors.mintDark,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            refreshing
                                ? 'Memuat ulang data akun…'
                                : 'Terhubung ke JobTrail',
                            style: AppTypography.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                ListTile(
                  title: const Text(
                    'Muat ulang data',
                    style: AppTypography.strong,
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  minTileHeight: 48,
                  tileColor: AppColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  enabled: !refreshing && !store.isMutating,
                  onTap: refreshing || store.isMutating ? null : store.refresh,
                ),
                const Divider(height: AppSpacing.lg, color: AppColors.border),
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
