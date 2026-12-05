import 'package:flutter/material.dart';

import '../core/routes/app_navigation.dart';
import '../core/theme/app_layout.dart';
import '../data/jobtrail_repository.dart';
import '../data/jobtrail_store.dart';
import '../screens/board/board_screen.dart';
import '../screens/documents/documents_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/schedule/schedule_screen.dart';
import '../screens/statistics/statistics_screen.dart';
import 'account_overlay.dart';
import 'bottom_navbar.dart';

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.store,
    required this.navigation,
    this.signOut,
    this.displayName,
    this.email,
  });
  final JobTrailStore store;
  final AppNavigation navigation;
  final VoidCallback? signOut;
  final String? displayName;
  final String? email;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    key: navigation.shellKey,
    listenable: navigation,
    builder: (context, _) {
      final tab = navigation.selectedTab;
      final home = HomeScreen(
        store: store,
        navigation: navigation,
        displayName: displayName,
        visible: tab == AppTab.home,
        onAccountPressed: store.isConnected && signOut != null
            ? (anchor, focus) => showAccountOverlay(
                anchor: anchor,
                focus: focus,
                store: store,
                name: displayName,
                email: email,
                signOut: signOut!,
              )
            : null,
      );
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              if (store.isConnected && store.hasSnapshot)
                _SnapshotError(store: store),
              Expanded(
                child: IndexedStack(
                  index: tab.index,
                  children: [
                    home,
                    TickerMode(
                      enabled: tab == AppTab.board,
                      child: BoardScreen(
                        store: store,
                        navigation: navigation,
                        savedApplicationId: navigation.savedBoardApplicationId,
                      ),
                    ),
                    TickerMode(
                      enabled: tab == AppTab.schedule,
                      child: ScheduleScreen(
                        store: store,
                        navigation: navigation,
                      ),
                    ),
                    if (store.documentFiles != null)
                      TickerMode(
                        enabled: tab == AppTab.documents,
                        child: DocumentsScreen(
                          store: store,
                          isActiveTab: () =>
                              navigation.selectedTab == AppTab.documents,
                        ),
                      )
                    else
                      LegacyContentWidth(
                        child: DocumentsScreen(
                          store: store,
                          isActiveTab: () =>
                              navigation.selectedTab == AppTab.documents,
                        ),
                      ),
                    TickerMode(
                      enabled: tab == AppTab.statistics,
                      child: StatisticsScreen(store: store),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: LegacyContentWidth(
          child: BottomNavbar(
            showIndicator: tab != AppTab.documents,
            selectedTab: tab,
            onSelected: navigation.showTab,
          ),
        ),
      );
    },
  );
}

String _failureMessage(JobTrailStore store) =>
    store.failure?.issue.message ?? RepositoryIssue.unexpected.message;

class _SnapshotError extends StatelessWidget {
  const _SnapshotError({required this.store});
  final JobTrailStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      if (store.phase != StorePhase.error) return const SizedBox.shrink();
      final message = 'Snapshot terakhir. ${_failureMessage(store)}';
      return LegacyContentWidth(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Semantics(
                  liveRegion: true,
                  child: Tooltip(
                    message: message,
                    excludeFromSemantics: true,
                    child: Text(
                      message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: TextButton(
                  onPressed: store.isRefreshing ? null : store.refresh,
                  child: const Text('Coba lagi'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
