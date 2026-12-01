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

  /// Elapsed agendas retain their actions and use neutral, readable text.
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
    final foreground = isPast ? AppColors.gray : typeForeground(agenda.type);
    final card = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(48).clamp(48.0, 80.0),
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
                    style: AppTypography.metric.copyWith(
                      fontSize: 16,
                      color: isPast ? AppColors.gray : AppColors.primaryDark,
                    ),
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
            color: isPast ? AppColors.surfaceLow : AppColors.white,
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
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: isPast
                                    ? AppColors.surfaceHigh
                                    : typeBackground(agenda.type),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.chip,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: 4,
                                ),
                                child: Text(
                                  agenda.type.label,
                                  style: AppTypography.label.copyWith(
                                    color: foreground,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _menu(),
                      ],
                    ),
                    Text(
                      '${application.company} · ${application.position}',
                      style: AppTypography.body,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.place_outlined,
                            size: 16,
                            color: AppColors.gray,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            agenda.locationOrLink,
                            style: AppTypography.caption,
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
    return Semantics(
      key: ValueKey('agenda-past-${agenda.id}'),
      label: 'Agenda telah lewat',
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
    style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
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
