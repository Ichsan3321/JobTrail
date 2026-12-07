import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A device preference, independent of account and navigator lifetimes.
class ThemePreference extends ChangeNotifier {
  ThemePreference({
    ThemeMode initialMode = ThemeMode.system,
    Future<void> Function(ThemeMode mode)? persist,
  }) : _mode = initialMode,
       _persist = persist;

  static const storageKey = 'jobtrail.theme.v2';
  final Future<void> Function(ThemeMode mode)? _persist;
  ThemeMode _mode;
  Future<void> _lastWrite = Future.value();

  ThemeMode get mode => _mode;

  static Future<ThemePreference> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final initial = switch (prefs.getString(storageKey)) {
        'light' => ThemeMode.light,
        'midnight' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      return ThemePreference(
        initialMode: initial,
        persist: (mode) async {
          switch (mode) {
            case ThemeMode.system:
              await prefs.remove(storageKey);
            case ThemeMode.light:
              await prefs.setString(storageKey, 'light');
            case ThemeMode.dark:
              await prefs.setString(storageKey, 'midnight');
          }
        },
      );
    } catch (_) {
      return ThemePreference();
    }
  }

  Future<void> setMode(ThemeMode mode) {
    if (mode == _mode) return _lastWrite;
    _mode = mode;
    _lastWrite = _lastWrite.then((_) async {
      try {
        await _persist?.call(mode);
      } catch (_) {
        // The current device session still uses the requested appearance.
      }
    });
    notifyListeners();
    return _lastWrite;
  }
}

class ThemePreferenceScope extends InheritedNotifier<ThemePreference> {
  const ThemePreferenceScope({
    super.key,
    required ThemePreference preference,
    required super.child,
  }) : super(notifier: preference);

  static ThemePreference? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ThemePreferenceScope>()
      ?.notifier;
}
