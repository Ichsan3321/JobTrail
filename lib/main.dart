import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_preference.dart';
import 'screens/auth/session_splash.dart';
import 'screens/auth/auth_configuration.dart';
import 'screens/auth/supabase_auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  for (final font in {
    'Poppins': 'assets/fonts/poppins/OFL.txt',
    'Plus Jakarta Sans': 'assets/fonts/plus_jakarta_sans/OFL.txt',
  }.entries) {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([
        font.key,
      ], await rootBundle.loadString(font.value));
    });
  }
  final themePreference = await ThemePreference.restore();
  final AuthConfiguration configuration;
  try {
    configuration = AuthConfiguration.fromEnvironment();
  } on FormatException catch (error) {
    runApp(
      JobTrailApp(
        configurationError: error.message,
        themePreference: themePreference,
      ),
    );
    return;
  }
  if (configuration.isMock) {
    runApp(JobTrailApp(themePreference: themePreference));
    return;
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.midnight,
      themeMode: themePreference.mode,
      home: const SessionSplash(),
    ),
  );
  try {
    final provider = await SupabaseAuthProvider.initialize(configuration);
    runApp(
      JobTrailApp(
        authProvider: provider,
        repositoryFactory: provider.repositoryFor,
        disposeSessionProvider: true,
        themePreference: themePreference,
      ),
    );
  } catch (_) {
    runApp(
      JobTrailApp(
        themePreference: themePreference,
        configurationError: 'Layanan akun gagal dimulai. Periksa konfigurasi dan buka kembali JobTrail.',
      ),
    );
  }
}
