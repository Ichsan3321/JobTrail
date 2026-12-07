import 'package:flutter/material.dart';

import '../core/routes/app_navigation.dart';
import '../core/theme/app_layout.dart';
import '../core/theme/app_palette.dart';
import '../screens/auth/auth_brand.dart';
import 'app_button.dart';
import '../data/jobtrail_repository.dart';
import '../data/jobtrail_store.dart';
import '../screens/board/board_screen.dart';
import '../screens/documents/documents_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/schedule/schedule_screen.dart';
import '../screens/statistics/statistics_screen.dart';
import 'account_overlay.dart';
import 'bottom_navbar.dart';

class AppShell extends StatefulWidget {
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
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _homeKey = GlobalKey<HomeScreenState>();
  final _accountFocus = FocusNode();
  final _notificationsFocus = FocusNode();

  @override
  void dispose() {
    _accountFocus.dispose();
    _notificationsFocus.dispose();
    super.dispose();
  }

  JobTrailStore get store => widget.store;
  AppNavigation get navigation => widget.navigation;

  void _account(BuildContext anchor, FocusNode focus) => showAccountOverlay(
    anchor: anchor,
    focus: focus,
    store: store,
    name: widget.displayName,
    email: widget.email,
    signOut: widget.signOut!,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    key: navigation.shellKey,
    listenable: navigation,
    builder: (context, _) {
      final tab = navigation.selectedTab;
      final showAccount = store.isConnected && widget.signOut != null;
      final home = HomeScreen(
        key: _homeKey,
        store: store,
        navigation: navigation,
        displayName: widget.displayName,
        visible: tab == AppTab.home,
        onAccountPressed: showAccount ? _account : null,
      );
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              if (tab != AppTab.home)
                _ShellHeader(
                  showAccount: showAccount,
                  accountFocus: _accountFocus,
                  notificationsFocus: _notificationsFocus,
                  onAccountPressed: _account,
                  onNotifications: (anchor) => _homeKey.currentState
                      ?.showNotifications(anchor, _notificationsFocus),
                ),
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
            showIndicator: true,
            selectedTab: tab,
            onSelected: navigation.showTab,
          ),
        ),
      );
    },
  );
}

class _ShellHeader extends StatelessWidget {
  const _ShellHeader({
    required this.showAccount,
    required this.accountFocus,
    required this.notificationsFocus,
    required this.onAccountPressed,
    required this.onNotifications,
  });

  final bool showAccount;
  final FocusNode accountFocus;
  final FocusNode notificationsFocus;
  final void Function(BuildContext, FocusNode) onAccountPressed;
  final ValueChanged<BuildContext> onNotifications;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Expanded(child: AuthBrand(size: 32, tagline: false)),
            Builder(
              builder: (anchor) => AppIconButton(
                label: 'Notifikasi',
                icon: Icons.notifications_none_rounded,
                focusNode: notificationsFocus,
                outlined: true,
                onPressed: () => onNotifications(anchor),
              ),
            ),
            if (showAccount) ...[
              const SizedBox(width: 4),
              Builder(
                builder: (anchor) => AppIconButton(
                  label: 'Buka menu akun',
                  icon: Icons.person_outline_rounded,
                  focusNode: accountFocus,
                  outlined: true,
                  onPressed: () => onAccountPressed(anchor, accountFocus),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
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
