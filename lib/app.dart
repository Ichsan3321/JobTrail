import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'core/constants/app_dates.dart';
import 'core/routes/app_navigation.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_preference.dart';
import 'core/theme/app_motion.dart';
import 'core/theme/app_layout.dart';
import 'data/jobtrail_repository.dart';
import 'data/jobtrail_store.dart';
import 'widgets/app_shell.dart';
import 'widgets/bottom_navbar.dart';
import 'screens/home/home_screen.dart';
import 'screens/auth/auth_provider.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/auth/auth_brand.dart';
import 'screens/auth/auth_session_controller.dart';
import 'screens/auth/session_splash.dart';

typedef AccountRepositoryFactory = JobTrailRepository Function(String userId);

typedef AccountHomeBuilder = Widget Function(
  BuildContext context,
  String userId,
  JobTrailStore store,
  AppNavigation navigation,
  VoidCallback signOut,
);

class JobTrailApp extends StatefulWidget {
  const JobTrailApp({
    super.key,
    this.store,
    this.showAuthentication = true,
    this.authProvider = const UnavailableAuthProvider(),
    this.disposeSessionProvider = false,
    this.accountHomeBuilder,
    this.repositoryFactory,
    this.configurationError,
    this.themePreference,
  });

  /// Debug-only shell harness. Profile/release always require the auth gate.
  final bool showAuthentication;
  final AuthProvider authProvider;
  final bool disposeSessionProvider;
  final AccountHomeBuilder? accountHomeBuilder;
  final AccountRepositoryFactory? repositoryFactory;
  final String? configurationError;
  final ThemePreference? themePreference;

  /// Caller owns and disposes an injected store. Otherwise the app owns it.
  final JobTrailStore? store;
  @override
  State<JobTrailApp> createState() => _JobTrailAppState();
}

class _JobTrailAppState extends State<JobTrailApp> {
  late final JobTrailStore store = widget.store ?? JobTrailStore.demo();
  AppNavigation? _demoNavigation;
  final ThemePreference _defaultTheme = ThemePreference();
  @override
  void dispose() {
    _demoNavigation?.dispose();
    _defaultTheme.dispose();
    if (_demoNavigation != null && widget.store == null) store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ThemePreferenceScope(
    preference: widget.themePreference ?? _defaultTheme,
    child: _buildApp(),
  );

  Widget _buildApp() {
    final error = widget.configurationError;
    if (error != null) {
      return _AppFrame(
        home: _AccountMessage(title: 'Konfigurasi JobTrail', message: error),
      );
    }
    final provider = widget.authProvider;
    if (provider is SessionAuthProvider) {
      return _SessionApp(
        key: ObjectKey(provider),
        provider: provider,
        disposeProvider: widget.disposeSessionProvider,
        accountHomeBuilder: widget.accountHomeBuilder,
        repositoryFactory: widget.repositoryFactory,
      );
    }
    final navigation = _demoNavigation ??= AppNavigation(store);
    final home = AppShell(store: store, navigation: navigation);
    return _AppFrame(
      navigatorKey: navigation.navigatorKey,
      home: (!kDebugMode || widget.showAuthentication)
          ? AuthGate(provider: provider, home: home)
          : home,
    );
  }
}

class _AppFrame extends StatelessWidget {
  const _AppFrame({
    super.key,
    this.navigatorKey,
    this.messengerKey,
    required this.home,
  });

  final GlobalKey<NavigatorState>? navigatorKey;
  final GlobalKey<ScaffoldMessengerState>? messengerKey;
  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JobTrail',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.midnight,
    themeMode: ThemePreferenceScope.maybeOf(context)?.mode ?? ThemeMode.system,
    themeAnimationDuration: MediaQuery.maybeDisableAnimationsOf(context) == true
        ? Duration.zero
        : AppMotion.theme,
    navigatorKey: navigatorKey,
    scaffoldMessengerKey: messengerKey,
    home: home,
  );
}

class _SessionApp extends StatefulWidget {
  const _SessionApp({
    super.key,
    required this.provider,
    required this.disposeProvider,
    this.accountHomeBuilder,
    this.repositoryFactory,
  });

  final SessionAuthProvider provider;
  final bool disposeProvider;
  final AccountHomeBuilder? accountHomeBuilder;
  final AccountRepositoryFactory? repositoryFactory;

  @override
  State<_SessionApp> createState() => _SessionAppState();
}

class _SessionAppState extends State<_SessionApp> {
  late final _controller = AuthSessionController(widget.provider);
  final _authMessenger = GlobalKey<ScaffoldMessengerState>();

  void _showResetSuccess(AuthSession recovery) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          recovery.phase != AuthPhase.recovery ||
          _controller.state.phase != AuthPhase.signedOut) {
        return;
      }
      _authMessenger.currentState?.showSnackBar(
        const SnackBar(content: Text('Password berhasil diperbarui.')),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    if (widget.disposeProvider) widget.provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final state = _controller.state;
      final authHome = Builder(
        builder: (context) {
          final content = switch (state.phase) {
            AuthPhase.loading => SessionSplash(
              status: _controller.isSigningOut
                  ? 'Keluar dari JobTrail…'
                  : 'Memeriksa sesi',
            ),
            AuthPhase.error => _AccountMessage(
              title: 'Pemeriksaan sesi gagal.',
              message: state.issue!.message,
              actions: [
                FilledButton(
                  onPressed: _controller.restore,
                  child: const Text('Coba lagi'),
                ),
                TextButton(
                  onPressed: _controller.signOut,
                  child: const Text('Keluar'),
                ),
              ],
            ),
            _ => AuthScreen(
              key: ValueKey((state.phase, state.userId, state.issue)),
              provider: widget.provider,
              onEnter: () {},
              initialIssue: state.issue,
              onResetComplete: () => _showResetSuccess(state),
              cancelRecovery: state.phase == AuthPhase.recovery
                  ? _controller.signOut
                  : null,
            ),
          };
          return AnimatedSwitcher(
            duration: state.phase == AuthPhase.error
                ? Duration.zero
                : AppMotion.duration(context, AppMotion.page),
            child: content,
          );
        },
      );
      final account = _controller.account;
      if (account != null) {
        return _AccountScope(
          key: ValueKey(_controller.accountGeneration),
          session: account,
          recoveryHome: state.phase == AuthPhase.authenticated
              ? null
              : authHome,
          signOut: _controller.signOut,
          builder: widget.accountHomeBuilder,
          repositoryFactory: widget.repositoryFactory,
        );
      }
      return _AppFrame(home: authHome, messengerKey: _authMessenger);
    },
  );
}

/// The store belongs to one session. Protected routes are removed during retry.
class _AccountScope extends StatefulWidget {
  const _AccountScope({
    super.key,
    required this.session,
    required this.recoveryHome,
    required this.signOut,
    this.builder,
    this.repositoryFactory,
  });

  final AuthSession session;
  final Widget? recoveryHome;
  String get userId => session.userId!;
  final VoidCallback signOut;
  final AccountHomeBuilder? builder;
  final AccountRepositoryFactory? repositoryFactory;

  @override
  State<_AccountScope> createState() => _AccountScopeState();
}

class _AccountScopeState extends State<_AccountScope> {
  late final JobTrailStore _store;

  @override
  void initState() {
    super.initState();
    final factory = widget.repositoryFactory;
    _store = factory == null
        ? JobTrailStore.empty(
            referenceDate: AppDates.wibDate(DateTime.now()),
            clock: DateTime.now,
          )
        : JobTrailStore.connected(factory(widget.userId));
    if (widget.recoveryHome != null) {
      _store.suspendSession();
    } else if (_store.isConnected) {
      unawaited(_store.refresh());
    }
  }

  late final _navigation = AppNavigation(_store);

  @override
  void didUpdateWidget(covariant _AccountScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recoveryHome == null && widget.recoveryHome != null) {
      _store.suspendSession();
    } else if (oldWidget.recoveryHome != null && widget.recoveryHome == null) {
      unawaited(_store.resumeSession());
    }
  }

  @override
  void dispose() {
    _navigation.dispose();
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recoveryHome = widget.recoveryHome;
    if (recoveryHome != null) {
      return _AppFrame(
        key: const ValueKey('account-session-recovery'),
        home: recoveryHome,
      );
    }
    return _AppFrame(
      navigatorKey: _navigation.navigatorKey,
      home: Builder(
        builder: (context) =>
            widget.builder?.call(
              context,
              widget.userId,
              _store,
              _navigation,
              widget.signOut,
            ) ??
            (_store.isConnected
                ? _connectedHome()
                : _AccountMessage(
                    title: 'Akun terhubung',
                    message: 'Penyimpanan JobTrail sedang disiapkan. Lamaran, jadwal, dan dokumen belum tersedia untuk akun ini.',
                    actions: [
                      OutlinedButton(
                        onPressed: widget.signOut,
                        child: const Text('Keluar'),
                      ),
                    ],
                  )),
      ),
    );
  }

  Widget _connectedHome() => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      if (_store.hasSnapshot) {
        return AppShell(
          store: _store,
          navigation: _navigation,
          signOut: widget.signOut,
          displayName: widget.session.displayName,
          email: widget.session.email,
        );
      }
      // Keep the released initial-read gate. The waiting surface shares the
      // Home layout and shell geometry without exposing other destinations.
      return Scaffold(
        body: SafeArea(
          child: HomeScreen(
            store: _store,
            navigation: _navigation,
            displayName: widget.session.displayName,
            exitPendingSnapshot: widget.signOut,
          ),
        ),
        bottomNavigationBar: LegacyContentWidth(
          child: BottomNavbar(
            selectedTab: AppTab.home,
            onSelected: null,
            showIndicator: true,
          ),
        ),
      );
    },
  );
}

class _AccountMessage extends StatelessWidget {
  const _AccountMessage({
    required this.title,
    required this.message,
    this.actions = const [],
  });

  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LegacyContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const AuthBrand(),
            const SizedBox(height: 32),
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text(message, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 24),
            ...actions,
          ],
        ),
      ),
    ),
  );
}
