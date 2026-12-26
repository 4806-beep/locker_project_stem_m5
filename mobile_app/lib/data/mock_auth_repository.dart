import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/models/user_profile.dart';
import '../domain/repositories/auth_repository.dart';

class InMemorySessionStore implements SessionStore {
  AuthSession? _stored;

  @override
  Future<AuthSession?> read() async => _stored;

  @override
  Future<void> write(AuthSession session) async {
    _stored = session;
  }

  @override
  Future<void> clear() async {
    _stored = null;
  }
}

/// Persistent session store backed by SharedPreferences for demo/mock mode.
class SharedPrefsSessionStore implements SessionStore {
  static const String _sessionKey = 'smart_locker_mock_session_v1';

  @override
  Future<AuthSession?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final roleStr = map['role'] as String?;
      final role = switch (roleStr) {
        'admin' => UserRole.admin,
        'owner' => UserRole.owner,
        _ => UserRole.user,
      };
      return AuthSession(
        user: UserProfile(
          id: map['id'] as String,
          email: map['email'] as String,
          displayName: map['displayName'] as String? ?? '',
          role: role,
          assignedLockerId: (map['assignedLockerId'] as num?)?.toInt(),
          isActive: map['isActive'] as bool? ?? true,
        ),
        token: map['token'] as String? ?? '',
        rememberMe: map['rememberMe'] as bool? ?? true,
        signedInAt: DateTime.tryParse(map['signedInAt'] as String? ?? '') ??
            DateTime.now(),
      );
    } catch (_) {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(<String, dynamic>{
      'id': session.user.id,
      'email': session.user.email,
      'displayName': session.user.displayName,
      'role': session.user.role.name,
      'assignedLockerId': session.user.assignedLockerId,
      'isActive': session.user.isActive,
      'token': session.token,
      'rememberMe': session.rememberMe,
      'signedInAt': session.signedInAt.toIso8601String(),
    });
    await prefs.setString(_sessionKey, payload);
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }
}

class _DemoAccount {
  const _DemoAccount({required this.profile, required this.passcode});
  final UserProfile profile;
  final String passcode;
}

/// Deterministic local mock auth repository supporting Email/Password, Google OAuth
/// simulation, unassigned `user` state, disabled accounts, and 5-failure / 30s lockout.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({
    required this.sessionStore,
    DateTime Function()? clock,
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
    this.googleSignInResult,
    this.simulateGoogleCancel = false,
    this.simulateGoogleFail = false,
    this.simulateDatabaseFailure = false,
  }) : _clock = clock ?? DateTime.now;

  final SessionStore sessionStore;
  final DateTime Function() _clock;
  final int maxFailedAttempts;
  final Duration lockoutDuration;
  final UserProfile? googleSignInResult;
  final bool simulateGoogleCancel;
  final bool simulateGoogleFail;
  bool simulateDatabaseFailure;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  AuthSession? _current;

  final Map<String, _DemoAccount> _accounts = {
    'locker1@gmail.com': const _DemoAccount(
      profile: UserProfile(
        id: 'u-l1',
        email: 'locker1@gmail.com',
        displayName: 'เจ้าของตู้ที่ 1',
        role: UserRole.owner,
        assignedLockerId: 1,
      ),
      passcode: 'demo1234',
    ),
    'locker2@gmail.com': const _DemoAccount(
      profile: UserProfile(
        id: 'u-l2',
        email: 'locker2@gmail.com',
        displayName: 'เจ้าของตู้ที่ 2',
        role: UserRole.owner,
        assignedLockerId: 2,
      ),
      passcode: 'demo1234',
    ),
    'admin@gmail.com': const _DemoAccount(
      profile: UserProfile(
        id: 'u-admin',
        email: 'admin@gmail.com',
        displayName: 'ผู้ดูแลระบบ',
        role: UserRole.admin,
      ),
      passcode: 'admin1234',
    ),
    'newuser@gmail.com': const _DemoAccount(
      profile: UserProfile(
        id: 'u-new',
        email: 'newuser@gmail.com',
        displayName: 'ผู้ใช้ใหม่',
        role: UserRole.user,
      ),
      passcode: 'demo1234',
    ),
    'disabled@gmail.com': const _DemoAccount(
      profile: UserProfile(
        id: 'u-dis',
        email: 'disabled@gmail.com',
        displayName: 'บัญชีถูกระงับ',
        role: UserRole.owner,
        assignedLockerId: 1,
        isActive: false,
      ),
      passcode: 'demo1234',
    ),
  };

  @override
  Stream<AuthSession?> get authChanges => const Stream<AuthSession?>.empty();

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

  @override
  Future<bool> verifyDatabaseReady() async => !simulateDatabaseFailure;

  @override
  Future<AuthSession?> restoreSession() async {
    final stored = await sessionStore.read();
    if (stored == null) return null;
    if (!stored.rememberMe || !stored.user.isActive) {
      await sessionStore.clear();
      return null;
    }
    _current = stored;
    return stored;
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

    final normalized = email.trim().toLowerCase();
    final acc = _accounts[normalized];
    if (acc == null || acc.passcode != password) {
      _failedAttempts++;
      if (_failedAttempts >= maxFailedAttempts) {
        _lockedUntil = _clock().add(lockoutDuration);
        throw AuthException(
          AuthFailureReason.lockedOut,
          remainingSeconds: lockoutRemainingSeconds,
        );
      }
      throw const AuthException(AuthFailureReason.invalidCredentials);
    }

    if (!acc.profile.isActive) {
      throw const AuthException(AuthFailureReason.disabledAccount);
    }

    _failedAttempts = 0;
    _lockedUntil = null;

    final session = AuthSession(
      user: acc.profile,
      token: 'mock-tok-${acc.profile.id}',
      rememberMe: rememberMe,
      signedInAt: _clock(),
    );
    _current = session;

    if (rememberMe) {
      await sessionStore.write(session);
    } else {
      await sessionStore.clear();
    }
    return session;
  }

  @override
  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!normalized.contains('@')) {
      throw const AuthException(AuthFailureReason.invalidEmail);
    }
    if (password.length < 8) {
      throw const AuthException(AuthFailureReason.weakPassword);
    }
    if (_accounts.containsKey(normalized)) {
      throw const AuthException(AuthFailureReason.emailAlreadyUsed);
    }

    final profile = UserProfile(
      id: 'u-${DateTime.now().microsecondsSinceEpoch}',
      email: normalized,
      displayName: displayName.trim().isNotEmpty ? displayName.trim() : normalized,
      role: UserRole.user,
    );
    _accounts[normalized] = _DemoAccount(profile: profile, passcode: password);

    final session = AuthSession(
      user: profile,
      token: 'mock-tok-${profile.id}',
      rememberMe: true,
      signedInAt: _clock(),
    );
    _current = session;
    await sessionStore.write(session);
    return SignUpOutcome(session: session);
  }

  @override
  Future<AuthSession> signInWithGoogle({required bool rememberMe}) async {
    if (simulateGoogleFail) {
      throw const AuthException(AuthFailureReason.googleFailed);
    }
    if (simulateGoogleCancel) {
      throw const AuthException(AuthFailureReason.googleCanceled);
    }
    final profile = googleSignInResult ?? _accounts['newuser@gmail.com']!.profile;
    if (!profile.isActive) {
      throw const AuthException(AuthFailureReason.disabledAccount);
    }
    final session = AuthSession(
      user: profile,
      token: 'mock-google-${profile.id}',
      rememberMe: rememberMe,
      signedInAt: _clock(),
    );
    _current = session;
    if (rememberMe) {
      await sessionStore.write(session);
    } else {
      await sessionStore.clear();
    }
    return session;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    // Non-enumerating mock no-op
  }

  @override
  Future<AuthSession?> refreshProfile() async {
    final cur = _current;
    if (cur == null) return null;
    final acc = _accounts[cur.user.email.toLowerCase()];
    if (acc == null) return cur;
    if (!acc.profile.isActive) {
      await signOut();
      throw const AuthException(AuthFailureReason.disabledAccount);
    }
    final updated = AuthSession(
      user: acc.profile,
      token: cur.token,
      rememberMe: cur.rememberMe,
      signedInAt: cur.signedInAt,
    );
    _current = updated;
    if (cur.rememberMe) {
      await sessionStore.write(updated);
    }
    return updated;
  }

  /// Helper for tests to simulate an admin updating a user's assignment in the backend.
  void updateDemoProfile(UserProfile updated) {
    final existing = _accounts[updated.email.toLowerCase()];
    _accounts[updated.email.toLowerCase()] = _DemoAccount(
      profile: updated,
      passcode: existing?.passcode ?? 'demo1234',
    );
  }

  @override
  Future<void> signOut() async {
    _current = null;
    await sessionStore.clear();
  }
}
