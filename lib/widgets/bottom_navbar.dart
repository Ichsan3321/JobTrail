import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/routes/app_navigation.dart';

class BottomNavbar extends StatelessWidget {
  const BottomNavbar({
    super.key,
    required this.selectedTab,
    required this.onSelected,
  });

  final AppTab selectedTab;
  final ValueChanged<AppTab> onSelected;

  static const _labels = ['Beranda', 'Board', 'Jadwal', 'Dokumen', 'Statistik'];
  static const _icons = [
    Icons.grid_view_outlined,
    Icons.work_outline,
    Icons.calendar_today_outlined,
    Icons.description_outlined,
    Icons.bar_chart,
  ];

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    shape: const Border(top: BorderSide(color: AppColors.border)),
    child: SafeArea(
      top: false,
      child: Align(
        heightFactor: 1,
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.navWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final style = AppTypography.label.copyWith(
                fontSize: constraints.maxWidth < 420 ? 11 : 12,
              );
              final textScaler = MediaQuery.textScalerOf(context);
              final textDirection = Directionality.of(context);
              final standardSize =
                  textScaler.scale(12) <= 12 && constraints.maxWidth >= 320;
              final fits =
                  standardSize ||
                  _labels.every((label) {
                    final width = TextPainter.computeWidth(
                      text: TextSpan(text: label, style: style),
                      textDirection: textDirection,
                      textScaler: textScaler,
                    );
                    return width + 8 <= constraints.maxWidth / _labels.length;
                  });
              final columns = fits ? _labels.length : 3;
              final tabWidth = (constraints.maxWidth / columns).floorToDouble();

              return Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final tab in AppTab.values)
                    SizedBox(
                      width: tabWidth,
                      child: _TabTarget(
                        tab: tab,
                        icon: _icons[tab.index],
                        label: _labels[tab.index],
                        style: style,
                        selected: selectedTab == tab,
                        onTap: () => onSelected(tab),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _TabTarget extends StatelessWidget {
  const _TabTarget({
    required this.tab,
    required this.icon,
    required this.label,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final IconData icon;
  final String label;
  final TextStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primaryDark : AppColors.gray;
    final radius = BorderRadius.circular(AppRadius.button);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey('nav-${tab.name}'),
        onTap: onTap,
        borderRadius: radius,
        focusColor: Colors.transparent,
        child: Builder(
          builder: (context) {
            final focused = Focus.of(context).hasFocus;
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 5, 4, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Ink(
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primaryLight
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        border: Border.all(
                          color: focused
                              ? AppColors.primaryDark
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      width: 44,
                      height: 28,
                      child: Icon(icon, size: 20, color: color),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      softWrap: false,
                      style: style.copyWith(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : style.fontWeight,
                        decoration: focused ? TextDecoration.underline : null,
                        decorationColor: AppColors.navy,
                        decorationThickness: 2,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
