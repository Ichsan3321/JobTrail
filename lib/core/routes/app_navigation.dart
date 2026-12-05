import 'package:flutter/material.dart';

import '../../data/jobtrail_store.dart';
import '../../screens/application_form/application_form_screen.dart';
import '../../screens/detail/application_detail_screen.dart';

enum AppTab { home, board, schedule, documents, statistics }

/// One selected tab and one root Navigator. IDs, never copied entities, cross routes.
class AppNavigation extends ChangeNotifier {
  AppNavigation(this.store);
  final JobTrailStore store;
  final navigatorKey = GlobalKey<NavigatorState>();
  final shellKey = GlobalKey();
  final _detailRoutes = <MaterialPageRoute<void>>{};
  AppTab _selectedTab = AppTab.home;
  bool _disposed = false;
  int _navigationGeneration = 0;
  String? _scheduleApplicationId;
  String? _savedBoardApplicationId;
  String? _updatedBoardApplicationId;
  AppTab get selectedTab => _selectedTab;
  String? get scheduleApplicationId => _scheduleApplicationId;
  String? get savedBoardApplicationId => _savedBoardApplicationId;

  String? get updatedBoardApplicationId => _updatedBoardApplicationId;

  void markApplicationUpdated(String id) {
    if (_disposed || store.applicationById(id) == null) return;
    _updatedBoardApplicationId = id;
    notifyListeners();
  }

  /// Changes when a new tab or application route takes navigation ownership.
  int get intentGeneration => _navigationGeneration;

  /// The optional ID scopes Schedule or reveals an application saved by Add.
  void showTab(AppTab tab, {String? applicationId}) {
    _navigationGeneration++;
    _selectedTab = tab;
    _scheduleApplicationId = tab == AppTab.schedule ? applicationId : null;
    _savedBoardApplicationId = tab == AppTab.board ? applicationId : null;
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    notifyListeners();
  }

  Future<void> openDetail(String applicationId) async {
    final navigator = navigatorKey.currentState;
    if (_disposed || navigator == null) return;
    _navigationGeneration++;
    final route = MaterialPageRoute<void>(
      settings: RouteSettings(
        name: '/application/detail',
        arguments: applicationId,
      ),
      builder: (_) => ApplicationDetailScreen(
        store: store,
        navigation: this,
        applicationId: applicationId,
      ),
    );
    _detailRoutes.removeWhere(
      (detail) => !identical(detail.navigator, navigator),
    );
    _detailRoutes.add(route);
    try {
      await navigator.push(route);
    } finally {
      _detailRoutes.remove(route);
    }
  }

  Future<void> openAdd() async {
    final navigator = navigatorKey.currentState;
    if (_disposed || navigator == null || !store.canAddApplication) return;
    if (store.isConnected) {
      final shell = _shellRoute;
      if (shell == null ||
          !shell.isCurrent ||
          !shell.isFirst ||
          (_selectedTab != AppTab.home && _selectedTab != AppTab.board)) {
        return;
      }
      await _openConnectedForm(navigator, shell);
      return;
    }

    final generation = ++_navigationGeneration;
    final savedId = await navigator.push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/application/add'),
        builder: (_) => ApplicationFormScreen(store: store, navigation: this),
      ),
    );
    // Add starts from the shell. Its result may select Board only while the
    // same shell still owns navigation and no newer route sits above it.
    if (!_disposed &&
        generation == _navigationGeneration &&
        identical(navigatorKey.currentState, navigator) &&
        !navigator.canPop() &&
        savedId != null &&
        store.applicationById(savedId) != null) {
      showTab(AppTab.board, applicationId: savedId);
    }
  }

  /// Call from Detail. Successful save pops back to that same live ID.
  Future<void> openEdit(String applicationId) async {
    final navigator = navigatorKey.currentState;
    if (_disposed || navigator == null) return;
    if (store.isConnected) {
      if (!store.canEditApplication(applicationId)) return;
      for (final detail in _detailRoutes) {
        if (detail.isCurrent && detail.settings.arguments == applicationId) {
          await _openConnectedForm(
            navigator,
            detail,
            applicationId: applicationId,
          );
          return;
        }
      }
      return;
    }
    if (!store.allowsLocalWrites) return;
    _navigationGeneration++;
    final savedId = await navigator.push<String>(
      MaterialPageRoute(
        settings: RouteSettings(
          name: '/application/edit',
          arguments: applicationId,
        ),
        builder: (_) => ApplicationFormScreen(
          store: store,
          navigation: this,
          applicationId: applicationId,
        ),
      ),
    );
    if (savedId == applicationId) markApplicationUpdated(applicationId);
  }

  ModalRoute<dynamic>? get _shellRoute {
    final context = shellKey.currentContext;
    return context == null ? null : ModalRoute.of(context);
  }

  Future<void> _openConnectedForm(
    NavigatorState navigator,
    ModalRoute<dynamic> origin, {
    String? applicationId,
  }) async {
    final generation = ++_navigationGeneration;
    final tab = _selectedTab;
    final revision = applicationId == null
        ? null
        : store.applicationRevision(applicationId);
    final shell = _shellRoute;
    if (shell == null || !shell.isActive) return;

    bool ownsOrigin() =>
        !_disposed &&
        generation == _navigationGeneration &&
        tab == _selectedTab &&
        identical(navigatorKey.currentState, navigator) &&
        identical(_shellRoute, shell) &&
        shell.isActive &&
        origin.isActive;

    late final _ConnectedFormRoute route;
    bool ownsForm() =>
        ownsOrigin() &&
        identical(route.previous, origin) &&
        identical(route.navigator, navigator);

    String? confirmedId;
    bool? authorized;
    route = _ConnectedFormRoute(
      settings: RouteSettings(
        name: applicationId == null ? '/application/add' : '/application/edit',
        arguments: applicationId,
      ),
      builder: (_) {
        // MaterialPageRoute builds asynchronously after push. Recheck the
        // snapshot and the edit revision before constructing a writable draft.
        authorized ??=
            ownsForm() &&
            (applicationId == null
                ? store.canAddApplication
                : store.canEditApplication(applicationId) &&
                      store.applicationRevision(applicationId) == revision);
        if (!authorized!) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (route.isActive && identical(route.navigator, navigator)) {
              navigator.removeRoute(route);
            }
          });
          return const SizedBox.shrink();
        }
        return ApplicationFormScreen(
          store: store,
          navigation: this,
          applicationId: applicationId,
          ownsNavigation: ownsForm,
          onConnectedSaved: (id) {
            if (!ownsForm() || !route.isCurrent) {
              throw StateError('Formulir tidak lagi memiliki navigasi ini.');
            }
            confirmedId = id;
            finishForm(id);
          },
        );
      },
    );

    final savedId = await navigator.push(route);
    if (applicationId != null &&
        savedId == applicationId &&
        savedId == confirmedId &&
        ownsOrigin() &&
        origin.isCurrent) {
      markApplicationUpdated(applicationId);
    }
    if (applicationId == null &&
        savedId != null &&
        savedId == confirmedId &&
        ownsOrigin() &&
        origin.isCurrent &&
        store.canWriteRemote &&
        store.applicationById(savedId) != null) {
      showTab(AppTab.board, applicationId: savedId);
    }
  }

  /// Pop the current form after S04 validates the saved ID and snapshot.
  void finishForm(String savedId) {
    if (store.applicationById(savedId) == null) {
      throw StateError('Lamaran tersimpan tidak ditemukan.');
    }
    navigatorKey.currentState!.pop<String>(savedId);
  }

  void back() => navigatorKey.currentState!.pop();

  @override
  void dispose() {
    _disposed = true;
    _detailRoutes.clear();
    super.dispose();
  }
}

class _ConnectedFormRoute extends MaterialPageRoute<String> {
  _ConnectedFormRoute({required super.builder, required super.settings});

  Route<dynamic>? previous;

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    previous = previousRoute;
  }
}
