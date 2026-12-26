import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../core/config/app_config.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/auth_repository.dart';
import 'google_sign_in_adapter.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required this._client,
    required this._googleAdapter,
    DateTime Function()? clock,
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now;

  static const String _rememberMeKey = 'smart_locker_remember_me';

  final sb.SupabaseClient _client;
  final GoogleSignInAdapter _googleAdapter;
  final DateTime Function() _clock;
  final int maxFailedAttempts;
  final Duration lockoutDuration;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  @override
  bool get isLockedOut {
    if (_lockedUntil == null) return false;
    if (!_clock().isBefore(_lockedUntil!)) {
      _lockedUntil = null;
      _failedAttempts = 0;
      return false;
    }
    return true;
  }

  @override
  int get lockoutRemainingSeconds {
    if (!isLockedOut || _lockedUntil == null) return 0;
    final remMs = _lockedUntil!.difference(_clock()).inMilliseconds;
    return ((remMs + 999) ~/ 1000).clamp(0, 999);
  }

  @override
  int get failedAttempts => _failedAttempts;

  Future<void> _setRememberMe(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, value);
  }

  Future<bool> _getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? true;
  }

  UserRole _parseRole(String? raw) {
    return switch (raw) {
      'admin' => UserRole.admin,
      'owner' => UserRole.owner,
      _ => UserRole.user,
    };
  }

  Future<UserProfile> _fetchProfile(String userId, String fallbackEmail) async {
    final row = await _client
        .from('profiles')
        .select('id, email, display_name, role, assigned_locker_id, is_active')
        .eq('id', userId)
        .single();

    final lockerRaw = row['assigned_locker_id'];
    final lockerId = lockerRaw is num ? lockerRaw.toInt() : null;
    final profile = UserProfile(
      id: row['id'] as String,
      email: (row['email'] as String?) ?? fallbackEmail,
      displayName: (row['display_name'] as String?)?.trim().isNotEmpty == true
          ? (row['display_name'] as String).trim()
          : fallbackEmail,
      role: _parseRole(row['role'] as String?),
      assignedLockerId: lockerId,
      isActive: (row['is_active'] as bool?) ?? true,
    );

    if (!profile.isActive) {
      await signOut();
      throw const AuthException(AuthFailureReason.disabledAccount);
    }
    return profile;
  }

  @override
  Stream<AuthSession?> get authChanges {
    return _client.auth.onAuthStateChange.asyncExpand((state) async* {
      final session = state.session;
      if (state.event == sb.AuthChangeEvent.signedOut) {
        yield null;
        return;
      }
      if (session == null) {
        return;
      }
      if (state.event == sb.AuthChangeEvent.signedIn ||
          state.event == sb.AuthChangeEvent.initialSession ||
          state.event == sb.AuthChangeEvent.tokenRefreshed ||
          state.event == sb.AuthChangeEvent.userUpdated) {
        final remember = await _getRememberMe();
        if (state.event == sb.AuthChangeEvent.initialSession &&
            !remember &&
            !(kIsWeb && Uri.base.queryParameters.containsKey('code'))) {
          return;
        }
        try {
          final profile = await _fetchProfile(
            session.user.id,
            session.user.email ?? '',
          );
          yield AuthSession(
            user: profile,
            token: session.accessToken,
            rememberMe: remember,
            signedInAt: _clock(),
          );
        } on AuthException catch (e) {
          if (e.reason == AuthFailureReason.disabledAccount) {
            yield null;
          }
        } catch (_) {
          // Ignore transient network errors on background auth state refreshes.
        }
      }
    });
  }

  @override
  Future<AuthSession?> restoreSession() async {
    var session = _client.auth.currentSession;
    if (session == null && kIsWeb && Uri.base.queryParameters.containsKey('code')) {
      try {
        final state = await _client.auth.onAuthStateChange
            .firstWhere((s) => s.session != null)
            .timeout(const Duration(seconds: 6));
        session = state.session;
      } catch (_) {
        session = _client.auth.currentSession;
      }
    }
    if (session == null) return null;

    final remember = await _getRememberMe();
    if (!remember && !(kIsWeb && Uri.base.queryParameters.containsKey('code'))) {
      await signOut();
      return null;
    }

    try {
      final profile = await _fetchProfile(
        session.user.id,
        session.user.email ?? '',
      );
      return AuthSession(
        user: profile,
        token: session.accessToken,
        rememberMe: remember,
        signedInAt: _clock(),
      );
    } on AuthException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AuthSession> signInWithEmail({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    if (isLockedOut) {
      throw AuthException(
        AuthFailureReason.lockedOut,
        remainingSeconds: lockoutRemainingSeconds,
      );
    }

    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final session = res.session;
      final user = res.user;
      if (session == null || user == null) {
        throw const AuthException(AuthFailureReason.invalidCredentials);
      }

      _failedAttempts = 0;
      _lockedUntil = null;
      await _setRememberMe(rememberMe);

      final profile = await _fetchProfile(user.id, user.email ?? email.trim());
      return AuthSession(
        user: profile,
        token: session.accessToken,
        rememberMe: rememberMe,
        signedInAt: _clock(),
      );
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('email not confirmed')) {
        throw const AuthException(AuthFailureReason.emailNotConfirmed);
      }
      _failedAttempts++;
      if (_failedAttempts >= maxFailedAttempts) {
        _lockedUntil = _clock().add(lockoutDuration);
        throw AuthException(
          AuthFailureReason.lockedOut,
          remainingSeconds: lockoutRemainingSeconds,
        );
      }
      throw const AuthException(AuthFailureReason.invalidCredentials);
    } catch (_) {
      throw const AuthException(AuthFailureReason.networkError);
    }
  }

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@')) {
      throw const AuthException(AuthFailureReason.invalidEmail);
    }
    if (password.length < 8) {
      throw const AuthException(AuthFailureReason.weakPassword);
    }

    try {
      final res = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        emailRedirectTo: kIsWeb ? null : AppConfig.oauthCallbackUrl,
        data: <String, dynamic>{'full_name': displayName.trim()},
      );

      final session = res.session;
      final user = res.user;
      if (user == null) {
        throw const AuthException(AuthFailureReason.networkError);
      }
      if (session == null) {
        return const SignUpOutcome(needsEmailConfirmation: true);
      }

      await _setRememberMe(true);
      final profile = await _fetchProfile(user.id, user.email ?? cleanEmail);
      return SignUpOutcome(
        session: AuthSession(
          user: profile,
          token: session.accessToken,
          rememberMe: true,
          signedInAt: _clock(),
        ),
      );
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('already registered') ||
          msg.contains('already exists')) {
        throw const AuthException(AuthFailureReason.emailAlreadyUsed);
      }
      if (msg.contains('password')) {
        throw const AuthException(AuthFailureReason.weakPassword);
      }
      throw const AuthException(AuthFailureReason.invalidEmail);
    } catch (_) {
      throw const AuthException(AuthFailureReason.networkError);
    }
  }

  @override
  Future<AuthSession> signInWithGoogle({required bool rememberMe}) async {
    try {
      if (kIsWeb) {
        await _setRememberMe(rememberMe);
        await _client.auth.signInWithOAuth(
          sb.OAuthProvider.google,
          redirectTo: '${Uri.base.origin}/',
        );
        final session = _client.auth.currentSession;
        final user = _client.auth.currentUser;
        if (session == null || user == null) {
          throw const AuthException(AuthFailureReason.googleCanceled);
        }
        await _setRememberMe(rememberMe);
        final profile = await _fetchProfile(user.id, user.email ?? '');
        return AuthSession(
          user: profile,
          token: session.accessToken,
          rememberMe: rememberMe,
          signedInAt: _clock(),
        );
      }

      final tokens = await _googleAdapter.authenticate();
      if (tokens == null) {
        throw const AuthException(AuthFailureReason.googleCanceled);
      }

      final res = await _client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: tokens.idToken,
        accessToken: tokens.accessToken,
      );
      final session = res.session;
      final user = res.user;
      if (session == null || user == null) {
        throw const AuthException(AuthFailureReason.networkError);
      }

      _failedAttempts = 0;
      _lockedUntil = null;
      await _setRememberMe(rememberMe);

      final profile = await _fetchProfile(user.id, user.email ?? '');
      return AuthSession(
        user: profile,
        token: session.accessToken,
        rememberMe: rememberMe,
        signedInAt: _clock(),
      );
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthFailureReason.networkError);
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb ? null : AppConfig.oauthCallbackUrl,
      );
    } catch (_) {
      // Do not leak account existence or email enumeration errors.
    }
  }

  @override
  Future<AuthSession?> refreshProfile() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    await _client.auth.refreshSession();
    final updatedSession = _client.auth.currentSession;
    if (updatedSession == null) return null;

    final profile = await _fetchProfile(
      updatedSession.user.id,
      updatedSession.user.email ?? '',
    );
    return AuthSession(
      user: profile,
      token: updatedSession.accessToken,
      rememberMe: await _getRememberMe(),
      signedInAt: _clock(),
    );
  }

  @override
  Future<void> signOut() async {
    await _googleAdapter.signOut();
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Continue clearing local preference even if network signOut fails.
    }
    await _setRememberMe(false);
  }
}
