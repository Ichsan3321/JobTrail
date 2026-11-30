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
/// readiness is read again while the menu is open, including its semantics.
class ScheduleAgendaCard extends StatelessWidget {
  const ScheduleAgendaCard({
    super.key,
    required this.agenda,
    required this.application,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.actionsAvailable,
    required this.availability,
    required this.actionsNote,
    this.isPast = false,
  });
  final Agenda agenda;
  final Application application;
  final VoidCallback onTap;

  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool Function() actionsAvailable;
  final Listenable availability;
  final String actionsNote;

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

  Widget _menu() => PopupMenuButton<_AgendaAction>(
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
      _AgendaAction.edit => onEdit(),
      _AgendaAction.delete => onDelete(),
    },
    itemBuilder: (context) => [
      _AgendaMenuEntry(
        availability: availability,
        builder: () => actionsAvailable()
            ? const SizedBox.shrink()
            : PopupMenuItem<_AgendaAction>(
                key: const ValueKey('agenda-menu-note'),
                enabled: false,
                child: Text(
                  actionsNote,
                  style: _style(12, color: AppColors.gray),
                ),
              ),
      ),
      _actionItem(_AgendaAction.edit, 'Ubah', Icons.edit_outlined),
      _actionItem(
        _AgendaAction.delete,
        'Hapus',
        Icons.delete_outline,
        color: RecruitmentStatus.rejected.foreground,
      ),
    ],
  );

  _AgendaMenuEntry _actionItem(
    _AgendaAction action,
    String label,
    IconData icon, {
    Color color = AppColors.navy,
  }) => _AgendaMenuEntry(
    availability: availability,
    builder: () {
      final enabled = actionsAvailable();
      return PopupMenuItem<_AgendaAction>(
        key: ValueKey('agenda-menu-${action.name}'),
        value: action,
        enabled: enabled,
        child: _menuLabel(icon, label, enabled: enabled, color: color),
      );
    },
  );
}

enum _AgendaAction { edit, delete }

/// Popup routes outlive a card rebuild, so each menu entry listens directly.
class _AgendaMenuEntry extends PopupMenuEntry<_AgendaAction> {
  const _AgendaMenuEntry({required this.availability, required this.builder});

  final Listenable availability;
  final Widget Function() builder;

  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(_AgendaAction? value) => false;

  @override
  State<_AgendaMenuEntry> createState() => _AgendaMenuEntryState();
}

class _AgendaMenuEntryState extends State<_AgendaMenuEntry> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.availability,
    builder: (context, _) => widget.builder(),
  );
}
