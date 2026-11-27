import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';
import 'schedule_format.dart';

/// Temporary S05 card following Figma ScheduleCard `269:3871`.
/// Moves to shared `lib/widgets/schedule_card.dart` after Farhad approves.
///
/// The Agenda model has no title/duration/mode/reminder yet, so: title falls
/// back to [AgendaType.label], duration and reminder rows are hidden, and the
/// location row uses the default video icon. No values are invented.
///
/// The trailing ⋮ menu (W13-024) offers "Ubah" and "Hapus". An action whose
/// callback is null is listed but disabled, and [actionsNote] explains why
/// (e.g. backend agenda edit/delete is gated), so the menu never looks broken.
class ScheduleAgendaCard extends StatelessWidget {
  const ScheduleAgendaCard({
    super.key,
    required this.agenda,
    required this.application,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.actionsNote,
    this.isPast = false,
  });
  final Agenda agenda;
  final Application application;
  final VoidCallback onTap;

  /// "Ubah" menu action; null renders it disabled.
  final VoidCallback? onEdit;

  /// "Hapus" menu action; null renders it disabled.
  final VoidCallback? onDelete;

  /// Non-interactive explanation shown at the top of the menu when actions
  /// are gated.
  final String? actionsNote;

  /// Elapsed agendas are shown dimmed, not hidden.
  final bool isPast;

  /// Agenda types reuse the locked GSM status tokens (AGENTS.md §6).
  static RecruitmentStatus _statusOf(AgendaType type) => switch (type) {
    AgendaType.interview => RecruitmentStatus.interview,
    AgendaType.test => RecruitmentStatus.test,
  };
  static Color typeForeground(AgendaType type) => _statusOf(type).foreground;
  static Color typeBackground(AgendaType type) => _statusOf(type).background;

  static TextStyle _style(
    double size, {
    Color color = AppColors.navy,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: AppTypography.bodyFamily,
    fontSize: size,
    color: color,
    fontWeight: weight,
  );

  @override
  Widget build(BuildContext context) {
    final foreground = typeForeground(agenda.type);
    final card = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 48,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    ScheduleFormat.timeWib(agenda.scheduledAt),
                    style: _style(15, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 2),
                Text('WIB', style: _style(11, color: AppColors.gray)),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Material(
            color: AppColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('agenda-${agenda.id}'),
              onTap: onTap,
              child: Padding(
                // Right/top inset is smaller: the 44 px ⋮ target sits there.
                padding: const EdgeInsets.fromLTRB(16, 6, 4, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: typeBackground(agenda.type),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.chip,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 6,
                                    color: foreground,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      agenda.type.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: _style(
                                        11,
                                        color: foreground,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _menu(),
                      ],
                    ),
                    const SizedBox(height: 2),
                    // Model has no agenda title yet: fall back to type label.
                    Text(
                      agenda.type.label,
                      style: _style(15, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${application.company} · ${application.position}',
                      style: _style(12, color: AppColors.gray),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.border,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.videocam_outlined,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            agenda.locationOrLink,
                            style: _style(12, weight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    if (!isPast) return card;
    return Opacity(
      key: ValueKey('agenda-past-${agenda.id}'),
      opacity: 0.55,
      child: card,
    );
  }

  Widget _menuLabel(
    IconData icon,
    String label, {
    required bool enabled,
    Color color = AppColors.navy,
  }) {
    // Disabled items keep their label but read as inactive (gated).
    if (!enabled) color = AppColors.gray.withAlpha(140);
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: _style(14, color: color, weight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _menu() {
    final note = actionsNote;
    return PopupMenuButton<_AgendaAction>(
      key: ValueKey('agenda-menu-${agenda.id}'),
      tooltip: 'Aksi agenda',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: const BorderSide(color: AppColors.border),
      ),
      icon: const Icon(Icons.more_vert, size: 20, color: AppColors.gray),
      style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      onSelected: (action) => switch (action) {
        _AgendaAction.edit => onEdit?.call(),
        _AgendaAction.delete => onDelete?.call(),
      },
      itemBuilder: (context) => [
        if (note != null)
          PopupMenuItem<_AgendaAction>(
            key: const ValueKey('agenda-menu-note'),
            enabled: false,
            child: Text(note, style: _style(12, color: AppColors.gray)),
          ),
        PopupMenuItem(
          key: const ValueKey('agenda-menu-edit'),
          value: _AgendaAction.edit,
          enabled: onEdit != null,
          child: _menuLabel(
            Icons.edit_outlined,
            'Ubah',
            enabled: onEdit != null,
          ),
        ),
        PopupMenuItem(
          key: const ValueKey('agenda-menu-delete'),
          value: _AgendaAction.delete,
          enabled: onDelete != null,
          child: _menuLabel(
            Icons.delete_outline,
            'Hapus',
            enabled: onDelete != null,
            // Destructive action: same red as the GSM Rejected token.
            color: RecruitmentStatus.rejected.foreground,
          ),
        ),
      ],
    );
  }
}

enum _AgendaAction { edit, delete }
