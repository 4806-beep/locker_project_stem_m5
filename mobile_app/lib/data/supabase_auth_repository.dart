import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../core/config/app_config.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/auth_repository.dart';
import 'google_sign_in_adapter.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required this._client,
    this.googleAdapter,
    DateTime Function()? clock,
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now;

  static const String _rememberMeKey = 'smart_locker_remember_me';

  final sb.SupabaseClient _client;
  final GoogleSignInAdapter? googleAdapter;
  final DateTime Function() _clock;
  final int maxFailedAttempts;
  final Duration lockoutDuration;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  bool _inMemoryRememberMe = true;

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
    _inMemoryRememberMe = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, value);
  }

  Future<bool> _getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? true;
  }

  Future<void> _clearRememberMePreference() async {
    _inMemoryRememberMe = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_rememberMeKey);
  }

  UserRole _parseRole(String? raw) {
    return switch (raw) {
      'admin' => UserRole.admin,
      'owner' => UserRole.owner,
      _ => UserRole.user,
    };
  }

  Future<UserProfile> _fetchProfile(String userId, String fallbackEmail) async {
    Map<String, dynamic>? row = await _client
        .from('profiles')
        .select('id, email, display_name, role, assigned_locker_id, is_active')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) {
      // Allow handle_new_user() trigger a short moment after initial OAuth sign-up.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      row = await _client
          .from('profiles')
          .select('id, email, display_name, role, assigned_locker_id, is_active')
          .eq('id', userId)
          .maybeSingle();
    }

    if (row == null) {
      return UserProfile(
        id: userId,
        email: fallbackEmail,
        displayName: fallbackEmail.isNotEmpty ? fallbackEmail : 'ผู้ใช้ใหม่',
        role: UserRole.user,
        assignedLockerId: null,
        isActive: true,
      );
    }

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
  Future<bool> verifyDatabaseReady() async {
    try {
      await _client
          .from('profiles')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 8));
      return true;
    } on sb.PostgrestException catch (e) {
      final code = e.code ?? '';
      // RLS/permission or JWT status proves Postgres + PostgREST responded normally.
      if (code == '42501' || code == 'PGRST301' || code == 'PGRST302') {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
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
        final isOAuthWebReturn =
            kIsWeb && Uri.base.queryParameters.containsKey('code');
        if (state.event == sb.AuthChangeEvent.initialSession &&
            !remember &&
            !isOAuthWebReturn) {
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
            rememberMe: remember && _inMemoryRememberMe,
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
    if (session == null) {
      try {
        final state = await _client.auth.onAuthStateChange
            .firstWhere(
              (s) =>
                  s.session != null ||
                  s.event == sb.AuthChangeEvent.initialSession,
            )
            .timeout(const Duration(seconds: 3));
        session = state.session ?? _client.auth.currentSession;
      } catch (_) {
        session = _client.auth.currentSession;
      }
    }
    if (session == null) return null;

    final isOAuthWebReturn =
        kIsWeb && Uri.base.queryParameters.containsKey('code');
    final remember = await _getRememberMe();
    if (!remember && !isOAuthWebReturn) {
      await signOut();
      return null;
    }

    // Proactively refresh expired or nearly-expired JWTs so remembered sessions stay alive.
    final expiresAtEpoch = session.expiresAt;
    final nowEpoch = _clock().millisecondsSinceEpoch ~/ 1000;
    final needsRefresh = session.isExpired ||
        (expiresAtEpoch != null && expiresAtEpoch <= nowEpoch + 60);
    if (needsRefresh) {
      try {
        final refreshed = await _client.auth.refreshSession();
        session = refreshed.session ?? _client.auth.currentSession;
      } on sb.AuthException {
        await signOut();
        return null;
      } catch (_) {
        // Keep trying with existing session or fallback below.
      }
    }
    if (session == null) return null;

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
    } on sb.AuthException {
      try {
        final retryRes = await _client.auth.refreshSession();
        final retrySession = retryRes.session ?? _client.auth.currentSession;
        if (retrySession == null) {
          await signOut();
          return null;
        }
        final profile = await _fetchProfile(
          retrySession.user.id,
          retrySession.user.email ?? '',
        );
        return AuthSession(
          user: profile,
          token: retrySession.accessToken,
          rememberMe: remember,
          signedInAt: _clock(),
        );
      } catch (_) {
        await signOut();
        return null;
      }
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
    if (googleAdapter != null) {
      return _signInWithNativeAdapter(rememberMe: rememberMe);
    }
    return _signInWithSupabaseOAuth(rememberMe: rememberMe);
  }

  Future<AuthSession> _signInWithNativeAdapter({
    required bool rememberMe,
  }) async {
    try {
      final tokens = await googleAdapter!.authenticate();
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
        throw const AuthException(AuthFailureReason.googleFailed);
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
      throw const AuthException(AuthFailureReason.googleFailed);
    }
  }

  Future<AuthSession> _signInWithSupabaseOAuth({
    required bool rememberMe,
  }) async {
    await _setRememberMe(rememberMe);

    if (kIsWeb) {
      final launched = await _client.auth.signInWithOAuth(
        sb.OAuthProvider.google,
        redirectTo: '${Uri.base.origin}/',
        queryParams: const <String, String>{'prompt': 'select_account'},
      );
      if (!launched) {
        throw const AuthException(AuthFailureReason.googleFailed);
      }
      // On web, navigation redirects away; only fail if still on page after wait.
      await Future<void>.delayed(const Duration(seconds: 4));
      final session = _client.auth.currentSession;
      if (session == null) {
        throw const AuthException(AuthFailureReason.googleFailed);
      }
      final profile = await _fetchProfile(
        session.user.id,
        session.user.email ?? '',
      );
      return AuthSession(
        user: profile,
        token: session.accessToken,
        rememberMe: rememberMe,
        signedInAt: _clock(),
      );
    }

    final completer = Completer<AuthSession>();
    StreamSubscription<sb.AuthState>? authSub;
    AppLifecycleListener? lifecycle;
    Timer? resumeGraceTimer;
    Timer? overallTimer;

    Future<void> completeFromSession(sb.Session session) async {
      if (completer.isCompleted) return;
      try {
        _failedAttempts = 0;
        _lockedUntil = null;
        await _setRememberMe(rememberMe);
        final profile = await _fetchProfile(
          session.user.id,
          session.user.email ?? '',
        );
        if (!completer.isCompleted) {
          completer.complete(
            AuthSession(
              user: profile,
              token: session.accessToken,
              rememberMe: rememberMe,
              signedInAt: _clock(),
            ),
          );
        }
      } on AuthException catch (e) {
        if (!completer.isCompleted) completer.completeError(e);
      } catch (_) {
        if (!completer.isCompleted) {
          completer.completeError(
            const AuthException(AuthFailureReason.googleFailed),
          );
        }
      }
    }

    authSub = _client.auth.onAuthStateChange.listen(
      (state) {
        final session = state.session;
        if (session != null &&
            (state.event == sb.AuthChangeEvent.signedIn ||
                state.event == sb.AuthChangeEvent.tokenRefreshed ||
                state.event == sb.AuthChangeEvent.userUpdated)) {
          resumeGraceTimer?.cancel();
          unawaited(completeFromSession(session));
        }
      },
      onError: (Object error, StackTrace _) {
        if (completer.isCompleted) return;
        resumeGraceTimer?.cancel();
        if (error is sb.AuthException &&
            error.message.toLowerCase().contains('access_denied')) {
          completer.completeError(
            const AuthException(AuthFailureReason.googleCanceled),
          );
        } else {
          completer.completeError(
            const AuthException(AuthFailureReason.googleFailed),
          );
        }
      },
    );

    lifecycle = AppLifecycleListener(
      onResume: () {
        if (completer.isCompleted) return;
        resumeGraceTimer?.cancel();
        // Allow time for AppLinks + PKCE code exchange after browser returns.
        resumeGraceTimer = Timer(const Duration(seconds: 4), () {
          if (completer.isCompleted) return;
          final current = _client.auth.currentSession;
          if (current != null) {
            unawaited(completeFromSession(current));
          } else {
            completer.completeError(
              const AuthException(AuthFailureReason.googleCanceled),
            );
          }
        });
      },
    );

    overallTimer = Timer(const Duration(minutes: 3), () {
      if (!completer.isCompleted) {
        completer.completeError(
          const AuthException(AuthFailureReason.googleFailed),
        );
      }
    });

    try {
      final launched = await _client.auth.signInWithOAuth(
        sb.OAuthProvider.google,
        redirectTo: AppConfig.oauthCallbackUrl,
        queryParams: const <String, String>{'prompt': 'select_account'},
      );
      if (!launched) {
        throw const AuthException(AuthFailureReason.googleFailed);
      }
      return await completer.future;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthFailureReason.googleFailed);
    } finally {
      overallTimer.cancel();
      resumeGraceTimer?.cancel();
      lifecycle.dispose();
      await authSub.cancel();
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
    await googleAdapter?.signOut();
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Continue clearing local preference even if network signOut fails.
    }
    await _clearRememberMePreference();
  }
}
