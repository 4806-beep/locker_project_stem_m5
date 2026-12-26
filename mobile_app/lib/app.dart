import 'dart:async';
import 'package:flutter/material.dart';
import 'core/graphics/app_vector_icon.dart';
import 'core/l10n/thai_copy.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_bottom_nav.dart';
import 'core/widgets/web_workspace_shell.dart';
import 'data/mock_auth_repository.dart';
import 'data/mock_locker_repository.dart';
import 'domain/models/user_profile.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/locker_repository.dart';
import 'features/activity/activity_screen.dart';
import 'features/admin/admin_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/pending_assignment_screen.dart';
import 'features/auth/startup_welcome_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/settings/settings_screen.dart';

typedef AppBootstrapLoader
    = Future<({AuthRepository auth, LockerRepository locker})> Function();

class SmartLockerApp extends StatefulWidget {
  const SmartLockerApp({
    super.key,
    this.authRepository,
    this.lockerRepository,
    this.dependencyLoader,
    this.useMockBackend = false,
    this.restrictSignupToGmail = false,
    this.configurationError,
    this.startupMinDelay = Duration.zero,
  });

  final AuthRepository? authRepository;
  final LockerRepository? lockerRepository;
  final AppBootstrapLoader? dependencyLoader;
  final bool useMockBackend;
  final bool restrictSignupToGmail;
  final String? configurationError;
  final Duration startupMinDelay;

  @override
  State<SmartLockerApp> createState() => _SmartLockerAppState();
}

class _SmartLockerAppState extends State<SmartLockerApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  AuthRepository? _authRepo;
  LockerRepository? _lockerRepo;
  StreamSubscription<AuthSession?>? _authSub;
  AuthSession? _session;
  bool _bootstrapping = true;
  bool _databaseError = false;
  String? _authNotice;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.configurationError != null) {
      _bootstrapping = false;
      return;
    }
    if (widget.dependencyLoader == null) {
      _authRepo = widget.authRepository ??
          MockAuthRepository(sessionStore: InMemorySessionStore());
      _lockerRepo = widget.lockerRepository ?? MockLockerRepository();
    }
    _bootstrap();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _attachAuthListener() {
    if (_authSub != null || _authRepo == null) return;
    _authSub = _authRepo!.authChanges.listen((session) {
      if (!mounted || _bootstrapping) return;
      if (session == null) {
        if (_session != null) {
          _lockerRepo?.clearCache();
          _navigatorKey.currentState?.popUntil((route) => route.isFirst);
          setState(() {
            _session = null;
            _tabIndex = 0;
          });
        }
        return;
      }
      final prev = _session?.user;
      if (prev == null ||
          prev.id != session.user.id ||
          prev.role != session.user.role ||
          prev.assignedLockerId != session.user.assignedLockerId ||
          prev.isActive != session.user.isActive) {
        _handleSignedIn(session);
      }
    });
  }

  Future<void> _bootstrap() async {
    if (mounted) {
      setState(() {
        _bootstrapping = true;
        _databaseError = false;
      });
    }

    final minDelay = widget.startupMinDelay > Duration.zero
        ? Future<void>.delayed(widget.startupMinDelay)
        : Future<void>.value();

    try {
      if (_authRepo == null || _lockerRepo == null) {
        if (widget.dependencyLoader != null) {
          final deps = await widget.dependencyLoader!();
          _authRepo = deps.auth;
          _lockerRepo = deps.locker;
        } else {
          _authRepo ??= widget.authRepository ??
              MockAuthRepository(sessionStore: InMemorySessionStore());
          _lockerRepo ??= widget.lockerRepository ?? MockLockerRepository();
        }
      }

      final dbReady = await _authRepo!.verifyDatabaseReady();
      if (!dbReady) {
        await minDelay;
        if (!mounted) return;
        setState(() => _databaseError = true);
        return;
      }

      AuthSession? restored;
      String? notice;
      try {
        restored = await _authRepo!.restoreSession();
      } on AuthException catch (e) {
        if (e.reason == AuthFailureReason.disabledAccount) {
          notice = ThaiCopy.loginDisabledAccount;
        }
      }

      _attachAuthListener();
      await minDelay;
      if (!mounted) return;

      if (restored != null && !restored.user.isActive) {
        await _authRepo!.signOut();
        if (!mounted) return;
        setState(() {
          _session = null;
          _authNotice = ThaiCopy.loginDisabledAccount;
          _bootstrapping = false;
        });
        return;
      }

      setState(() {
        _session = restored;
        _authNotice = notice;
        _bootstrapping = false;
      });
    } catch (_) {
      await minDelay;
      if (!mounted) return;
      setState(() => _databaseError = true);
    }
  }

  Future<void> _refreshPendingProfile() async {
    final authRepo = _authRepo;
    if (authRepo == null) return;
    try {
      final refreshed = await authRepo.refreshProfile();
      if (!mounted) return;
      if (refreshed != null && !refreshed.user.isActive) {
        await _handleSignOut(notice: ThaiCopy.loginDisabledAccount);
        return;
      }
      setState(() => _session = refreshed);
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.reason == AuthFailureReason.disabledAccount) {
        await _handleSignOut(notice: ThaiCopy.loginDisabledAccount);
      }
    }
  }

  Future<void> _handleSignOut({String? notice}) async {
    await _authRepo?.signOut();
    _lockerRepo?.clearCache();
    if (!mounted) return;
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _session = null;
      _authNotice = notice;
      _tabIndex = 0;
    });
  }

  void _handleSignedIn(AuthSession session) {
    if (!session.user.isActive) {
      _handleSignOut(notice: ThaiCopy.loginDisabledAccount);
      return;
    }
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _session = session;
      _authNotice = null;
      _tabIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (widget.configurationError != null) {
      home = _ConfigErrorScreen(message: widget.configurationError!);
    } else if (_bootstrapping) {
      home = StartupWelcomeScreen(
        hasError: _databaseError,
        onRetry: _bootstrap,
      );
    } else if (_session == null) {
      home = LoginScreen(
        authRepository: _authRepo!,
        useMockBackend: widget.useMockBackend,
        restrictSignupToGmail: widget.restrictSignupToGmail,
        initialError: _authNotice,
        onSignedIn: _handleSignedIn,
      );
    } else if (!_session!.user.isActive) {
      home = LoginScreen(
        authRepository: _authRepo!,
        useMockBackend: widget.useMockBackend,
        restrictSignupToGmail: widget.restrictSignupToGmail,
        initialError: ThaiCopy.loginDisabledAccount,
        onSignedIn: _handleSignedIn,
      );
    } else if (_session!.user.isUnassigned) {
      home = PendingAssignmentScreen(
        user: _session!.user,
        onRefreshStatus: _refreshPendingProfile,
        onSignOut: _handleSignOut,
      );
    } else {
      home = _RoleShell(
        user: _session!.user,
        repository: _lockerRepo!,
        currentIndex: _tabIndex,
        onTabChanged: (i) => setState(() => _tabIndex = i),
        onSignOut: _handleSignOut,
      );
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: ThaiCopy.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: home,
    );
  }
}

class _ConfigErrorScreen extends StatelessWidget {
  const _ConfigErrorScreen({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppVectorIcon(
                      AppGlyph.alertTriangle,
                      size: 36,
                      color: AppColors.alertPrimary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'ยังไม่ได้ตั้งค่าการเชื่อมต่อระบบ',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleShell extends StatelessWidget {
  const _RoleShell({
    required this.user,
    required this.repository,
    required this.currentIndex,
    required this.onTabChanged,
    required this.onSignOut,
  });

  final UserProfile user;
  final LockerRepository repository;
  final int currentIndex;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    // Route guard: admin tab & screen are completely absent for owner accounts.
    final pages = <Widget>[
      DashboardScreen(user: user, repository: repository),
      ActivityScreen(user: user, repository: repository),
      if (user.isAdmin) AdminScreen(repository: repository),
      SettingsScreen(user: user, repository: repository, onSignOut: onSignOut),
    ];

    final navItems = <AppNavItem>[
      const AppNavItem(label: ThaiCopy.navDashboard, glyph: AppGlyph.navHome),
      const AppNavItem(label: ThaiCopy.navActivity, glyph: AppGlyph.navHistory),
      if (user.isAdmin)
        const AppNavItem(label: ThaiCopy.navAdmin, glyph: AppGlyph.navAdmin),
      const AppNavItem(label: ThaiCopy.navSettings, glyph: AppGlyph.navSettings),
    ];

    final safeIndex = currentIndex.clamp(0, pages.length - 1);

    return WebWorkspaceShell(
      user: user,
      items: navItems,
      currentIndex: safeIndex,
      onTap: onTabChanged,
      onSignOut: onSignOut,
      body: pages[safeIndex],
    );
  }
}
