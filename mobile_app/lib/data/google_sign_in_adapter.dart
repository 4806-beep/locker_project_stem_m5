import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config/app_config.dart';

class GoogleTokenPair {
  const GoogleTokenPair({
    required this.idToken,
    this.accessToken,
  });

  final String idToken;
  final String? accessToken;
}

abstract class GoogleSignInAdapter {
  Future<GoogleTokenPair?> authenticate();
  Future<void> signOut();
}

/// Bridges google_sign_in ^7.2.0 singleton API into an injectable adapter for tests.
class PluginGoogleSignInAdapter implements GoogleSignInAdapter {
  PluginGoogleSignInAdapter({
    this.webClientId = '',
    this.iosClientId = '',
  });

  final String webClientId;
  final String iosClientId;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final cleanIos = AppConfig.cleanClientId(iosClientId);
    final cleanWeb = AppConfig.cleanClientId(webClientId);
    final isApple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    await GoogleSignIn.instance.initialize(
      clientId: (isApple && cleanIos.isNotEmpty) ? cleanIos : null,
      serverClientId: cleanWeb.isNotEmpty ? cleanWeb : null,
    );
    _initialized = true;
  }

  @override
  Future<GoogleTokenPair?> authenticate() async {
    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return null;
      }
      String? accessToken;
      try {
        final authz = await account.authorizationClient
            .authorizationForScopes(const <String>['email', 'profile']);
        accessToken = authz?.accessToken;
      } catch (_) {
        // Access token is optional when idToken is valid for Supabase signInWithIdToken.
      }
      return GoogleTokenPair(idToken: idToken, accessToken: accessToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    if (!_initialized) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore signOut cleanup errors when native Google Sign-In wasn't active.
    }
  }
}
