import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../models/agenda.dart';
import '../../models/application.dart';
import '../../models/recruitment_status.dart';
import '../../core/theme/app_palette.dart';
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
  static Color typeForeground(BuildContext context, AgendaType type) =>
      AppPalette.of(context).statusInk(_statusOf(type));
  static Color typeBackground(BuildContext context, AgendaType type) =>
      AppPalette.of(context).statusContainer(_statusOf(type));

  static TextStyle _style(
    double size, {
    required Color color,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: AppTypography.bodyFamily,
    fontSize: size,
    color: color,
    fontWeight: weight,
  );

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = typeForeground(context, agenda.type);
    final card = Material(
      color: isPast ? palette.surfaceLow : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: palette.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('agenda-${agenda.id}'),
        onTap: onTap,
        focusColor: palette.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(14) > 20
                    ? 68
                    : 48,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ScheduleFormat.timeWib(agenda.scheduledAt),
                      style: palette.typography.strong.copyWith(
                        color: palette.primaryPressed,
                      ),
                    ),
                    Text('WIB', style: palette.typography.caption),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      agenda.type.label,
                      style: palette.typography.label.copyWith(color: foreground),
                    ),
                    const SizedBox(height: 4),
                    Text(application.company, style: palette.typography.strong),
                    Text(application.position, style: palette.typography.body),
                    const SizedBox(height: 4),
                    Text(agenda.locationOrLink, style: palette.typography.caption),
                    if (agenda.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(agenda.notes, style: palette.typography.caption),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              _menu(palette),
            ],
          ),
        ),
      ),
    );
    if (!isPast) return card;
    return Opacity(
      key: ValueKey('agenda-past-${agenda.id}'),
      opacity: .88,
      child: card,
    );
  }

  Widget _menuLabel(
    AppPalette palette,
    IconData icon,
    String label, {
    required bool enabled,
    required Color color,
  }) {
    if (!enabled) color = palette.disabledText;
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

  Widget _menu(AppPalette palette) => PopupMenuButton<_AgendaAction>(
    key: ValueKey('agenda-menu-${agenda.id}'),
    tooltip: 'Aksi agenda',
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
    color: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      side: BorderSide(color: palette.outlineVariant),
    ),
    icon: Icon(Icons.more_vert, size: 20, color: palette.textSecondary),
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
                  style: _style(12, color: palette.textSecondary),
                ),
              ),
      ),
      _actionItem(palette, _AgendaAction.edit, 'Ubah', Icons.edit_outlined),
      _actionItem(
        palette,
        _AgendaAction.delete,
        'Hapus',
        Icons.delete_outline,
        color: palette.error,
      ),
    ],
  );

  _AgendaMenuEntry _actionItem(
    AppPalette palette,
    _AgendaAction action,
    String label,
    IconData icon, {
    Color? color,
  }) => _AgendaMenuEntry(
    availability: availability,
    builder: () {
      final enabled = actionsAvailable();
      return PopupMenuItem<_AgendaAction>(
        key: ValueKey('agenda-menu-${action.name}'),
        value: action,
        enabled: enabled,
        child: _menuLabel(
          palette,
          icon,
          label,
          enabled: enabled,
          color: color ?? palette.textPrimary,
        ),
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
