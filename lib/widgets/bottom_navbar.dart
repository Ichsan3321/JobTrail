import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/routes/app_navigation.dart';
import '../core/theme/app_motion.dart';

class BottomNavbar extends StatelessWidget {
  const BottomNavbar({
    super.key,
    required this.selectedTab,
    required this.onSelected,
    this.showIndicator = false,
  });
  final AppTab selectedTab;
  final ValueChanged<AppTab>? onSelected;
  final bool showIndicator;
  static const _labels = ['Beranda', 'Board', 'Jadwal', 'Dokumen', 'Statistik'];
  static const _icons = [
    Icons.grid_view_outlined,
    Icons.work_outline,
    Icons.calendar_today_outlined,
    Icons.description_outlined,
    Icons.bar_chart,
  ];
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        top: BorderSide(color: Theme.of(context).colorScheme.outline),
      ),
    ),
    child: SafeArea(
      top: false,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tab in AppTab.values)
            Expanded(
              child: Semantics(
                selected: selectedTab == tab,
                button: true,
                child: InkWell(
                  key: ValueKey('nav-${tab.name}'),
                  onTap: onSelected == null ? null : () => onSelected!(tab),
                  focusColor: AppColors.primaryDark.withValues(alpha: .18),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppControl.navigationHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: AppMotion.duration(
                              context,
                              AppMotion.navigation,
                            ),
                            curve: AppMotion.standard,
                            width: showIndicator ? 44 : null,
                            decoration: showIndicator
                                ? BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.button,
                                    ),
                                    color: selectedTab == tab
                                        ? AppColors.primaryLight
                                        : Colors.transparent,
                                  )
                                : null,
                            child: Icon(
                              _icons[tab.index],
                              size: 22,
                              color: selectedTab == tab
                                  ? AppColors.primary
                                  : AppColors.gray,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _labels[tab.index],
                            textAlign: TextAlign.center,
                            style: AppTypography.label.copyWith(
                              fontSize: 10,
                              color: selectedTab == tab
                                  ? AppColors.primary
                                  : AppColors.gray,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
