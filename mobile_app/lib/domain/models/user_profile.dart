enum UserRole { user, owner, admin }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.assignedLockerId,
    this.isActive = true,
  });

  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final int? assignedLockerId;
  final bool isActive;

  bool get isAdmin => role == UserRole.admin;

  bool get isOwner => role == UserRole.owner && assignedLockerId != null;

  bool get isUnassigned =>
      role == UserRole.user || (role == UserRole.owner && assignedLockerId == null);

  UserProfile copyWith({
    String? displayName,
    UserRole? role,
    int? assignedLockerId,
    bool clearAssignedLocker = false,
    bool? isActive,
  }) {
    return UserProfile(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      assignedLockerId:
          clearAssignedLocker ? null : (assignedLockerId ?? this.assignedLockerId),
      isActive: isActive ?? this.isActive,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.user,
    required this.token,
    required this.rememberMe,
    required this.signedInAt,
  });

  final UserProfile user;
  final String token;
  final bool rememberMe;
  final DateTime signedInAt;
}

class SignUpOutcome {
  const SignUpOutcome({
    this.session,
    this.needsEmailConfirmation = false,
  });

  final AuthSession? session;
  final bool needsEmailConfirmation;
}
