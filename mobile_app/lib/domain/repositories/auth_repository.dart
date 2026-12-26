import '../models/user_profile.dart';

enum AuthFailureReason {
  invalidCredentials,
  disabledAccount,
  lockedOut,
  invalidEmail,
  weakPassword,
  emailAlreadyUsed,
  googleCanceled,
  googleFailed,
  emailNotConfirmed,
  networkError,
}

class AuthException implements Exception {
  const AuthException(this.reason, {this.remainingSeconds = 0});

  final AuthFailureReason reason;
  final int remainingSeconds;
}

abstract class SessionStore {
  Future<AuthSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

abstract class AuthRepository {
  Stream<AuthSession?> get authChanges => const Stream<AuthSession?>.empty();

  bool get isLockedOut;
  int get lockoutRemainingSeconds;
  int get failedAttempts;

  Future<bool> verifyDatabaseReady() async => true;

  Future<AuthSession?> restoreSession();

  Future<AuthSession> signInWithEmail({
    required String email,
    required String password,
    required bool rememberMe,
  });

  Future<SignUpOutcome> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  });

  Future<AuthSession> signInWithGoogle({required bool rememberMe});

  Future<void> sendPasswordResetEmail({required String email});

  Future<AuthSession?> refreshProfile();

  Future<void> signOut();
}
