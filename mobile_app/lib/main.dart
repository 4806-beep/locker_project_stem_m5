import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/config/app_config.dart';
import 'data/mock_auth_repository.dart';
import 'data/mock_locker_repository.dart';
import 'data/supabase_auth_repository.dart';
import 'data/supabase_locker_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final configError = AppConfig.validateConfiguration(isReleaseMode: kReleaseMode);
  if (configError != null) {
    runApp(
      SmartLockerApp(
        useMockBackend: false,
        configurationError: configError,
      ),
    );
    return;
  }

  if (AppConfig.useMock) {
    runApp(
      SmartLockerApp(
        authRepository: MockAuthRepository(sessionStore: SharedPrefsSessionStore()),
        lockerRepository: MockLockerRepository(),
        useMockBackend: true,
        restrictSignupToGmail: AppConfig.restrictSignupToGmail,
        startupMinDelay: const Duration(milliseconds: 900),
      ),
    );
    return;
  }

  runApp(
    SmartLockerApp(
      dependencyLoader: () async {
        await Supabase.initialize(
          url: AppConfig.supabaseUrl,
          publishableKey: AppConfig.supabaseAnonKey,
        );
        final client = Supabase.instance.client;
        return (
          auth: SupabaseAuthRepository(client: client),
          locker: SupabaseLockerRepository(client: client),
        );
      },
      useMockBackend: false,
      restrictSignupToGmail: AppConfig.restrictSignupToGmail,
      startupMinDelay: const Duration(milliseconds: 900),
    ),
  );
}
