import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/kubai_emblem_badge.dart';
import '../../core/graphics/smart_locker_app_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authRepository,
    required this.onSignedIn,
    this.useMockBackend = false,
    this.restrictSignupToGmail = false,
    this.initialError,
  });

  final AuthRepository authRepository;
  final ValueChanged<AuthSession> onSignedIn;
  final bool useMockBackend;
  final bool restrictSignupToGmail;
  final String? initialError;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _submitting = false;
  bool _showDemoChips = false;
  String? _errorText;
  Timer? _lockoutTimer;
  int _lockoutSec = 0;

  @override
  void initState() {
    super.initState();
    _errorText = widget.initialError;
    _syncLockoutTimer();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _syncLockoutTimer() {
    _lockoutTimer?.cancel();
    if (!widget.authRepository.isLockedOut) {
      if (_lockoutSec != 0 && mounted) {
        setState(() => _lockoutSec = 0);
      }
      return;
    }
    setState(() => _lockoutSec = widget.authRepository.lockoutRemainingSeconds);
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final rem = widget.authRepository.lockoutRemainingSeconds;
      if (rem <= 0) {
        _lockoutTimer?.cancel();
        setState(() {
          _lockoutSec = 0;
          _errorText = null;
        });
      } else {
        setState(() => _lockoutSec = rem);
      }
    });
  }

  String _mapAuthError(AuthException e) {
    return switch (e.reason) {
      AuthFailureReason.invalidCredentials => ThaiCopy.loginInvalidCreds,
      AuthFailureReason.disabledAccount => ThaiCopy.loginDisabledAccount,
      AuthFailureReason.lockedOut =>
        '${ThaiCopy.loginLockedOut} (${e.remainingSeconds} วิ)',
      AuthFailureReason.googleCanceled => ThaiCopy.loginGoogleCanceled,
      AuthFailureReason.googleFailed => ThaiCopy.loginGoogleFailed,
      AuthFailureReason.emailNotConfirmed => ThaiCopy.signUpEmailSentBody,
      AuthFailureReason.networkError => ThaiCopy.loginNetworkError,
      _ => ThaiCopy.loginInvalidCreds,
    };
  }

  Future<void> _submitEmail() async {
    if (_submitting) return;
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'กรุณากรอกอีเมลและรหัสผ่าน');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final session = await widget.authRepository.signInWithEmail(
        email: email,
        password: password,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      widget.onSignedIn(session);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorText = _mapAuthError(e));
      if (e.reason == AuthFailureReason.lockedOut) {
        _syncLockoutTimer();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final session = await widget.authRepository.signInWithGoogle(
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      widget.onSignedIn(session);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorText = _mapAuthError(e));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _openSignUp() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SignUpScreen(
          authRepository: widget.authRepository,
          restrictToGmail: widget.restrictSignupToGmail,
          onSignedUp: (session) {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
            widget.onSignedIn(session);
          },
        ),
      ),
    );
  }

  void _showForgotPasswordDialog() {
    final resetCtrl = TextEditingController(text: _emailCtrl.text.trim());
    bool sent = false;
    bool sending = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: KubaiEmblemBadge(
                    glyph: AppGlyph.mail,
                    size: 48,
                    iconSize: 22,
                    tinted: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  ThaiCopy.forgotPasswordTitle,
                  style: Theme.of(ctx).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  sent ? ThaiCopy.forgotPasswordSent : ThaiCopy.forgotPasswordSubtitle,
                  style: Theme.of(ctx).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (!sent) ...[
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('forgot_email'),
                    controller: resetCtrl,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      hintText: ThaiCopy.emailHint,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                if (sent)
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(ThaiCopy.close),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text(ThaiCopy.cancel),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          key: const Key('forgot_submit'),
                          onPressed: sending
                              ? null
                              : () async {
                                  final email = resetCtrl.text.trim();
                                  if (!email.contains('@')) return;
                                  setDialogState(() => sending = true);
                                  await widget.authRepository
                                      .sendPasswordResetEmail(email: email);
                                  if (ctx.mounted) {
                                    setDialogState(() {
                                      sending = false;
                                      sent = true;
                                    });
                                  }
                                },
                          child: const Text(ThaiCopy.forgotPasswordSend),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(resetCtrl.dispose);
  }

  void _fillDemo(String email, String pass) {
    setState(() {
      _emailCtrl.text = email;
      _passCtrl.text = pass;
      _errorText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.useMockBackend)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.waitSurface,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                          border: Border.all(color: AppColors.waitBorder),
                        ),
                        child: Text(
                          ThaiCopy.demoBadge,
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: AppColors.waitInk),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  const Center(
                    child: ExcludeSemantics(
                      child: SmartLockerAppIcon(size: 72),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ThaiCopy.loginTitle,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OutlinedButton(
                            key: const Key('login_google'),
                            onPressed: _submitting ? null : _submitGoogle,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                double.infinity,
                                52,
                              ),
                              foregroundColor: AppColors.ink,
                              side: const BorderSide(color: AppColors.border, width: 1.3),
                              backgroundColor: AppColors.card,
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppVectorIcon(AppGlyph.googleMark, size: 20),
                                SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    ThaiCopy.continueWithGoogle,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Row(
                            children: [
                              const Expanded(child: Divider()),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'หรือ',
                                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                        color: AppColors.inkSubtle,
                                      ),
                                ),
                              ),
                              const Expanded(child: Divider()),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          TextField(
                            key: const Key('login_email'),
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: const InputDecoration(
                              hintText: ThaiCopy.emailLabel,
                              prefixIcon: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: AppVectorIcon(
                                    AppGlyph.mail,
                                    size: 19,
                                    color: AppColors.inkMuted,
                                    duotone: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            key: const Key('login_password'),
                            controller: _passCtrl,
                            obscureText: _obscurePassword,
                            onSubmitted: (_) => _submitEmail(),
                            decoration: InputDecoration(
                              hintText: ThaiCopy.passwordLabel,
                              prefixIcon: const SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: AppVectorIcon(
                                    AppGlyph.lockClosed,
                                    size: 19,
                                    color: AppColors.inkMuted,
                                    duotone: true,
                                  ),
                                ),
                              ),
                              suffixIcon: Semantics(
                                button: true,
                                label: _obscurePassword ? 'แสดงรหัสผ่าน' : 'ซ่อนรหัสผ่าน',
                                child: InkWell(
                                  onTap: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  child: SizedBox(
                                    width: AppSpacing.minTouchTarget,
                                    height: AppSpacing.minTouchTarget,
                                    child: Center(
                                      child: AppVectorIcon(
                                        _obscurePassword ? AppGlyph.eye : AppGlyph.eyeOff,
                                        size: 20,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                onTap: () => setState(() => _rememberMe = !_rememberMe),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: AppSpacing.minTouchTarget,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: _rememberMe ? AppColors.brand : Colors.white,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: _rememberMe
                                                ? AppColors.brand
                                                : AppColors.border,
                                            width: 1.6,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: _rememberMe
                                            ? const AppVectorIcon(
                                                AppGlyph.check,
                                                size: 13,
                                                color: Colors.white,
                                                strokeWidth: 2.5,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        ThaiCopy.rememberMeLabel,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              color: AppColors.ink,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              TextButton(
                                key: const Key('login_forgot_password'),
                                onPressed: _showForgotPasswordDialog,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(
                                    AppSpacing.minTouchTarget,
                                    AppSpacing.minTouchTarget,
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  foregroundColor: AppColors.brand,
                                ),
                                child: const Text(ThaiCopy.forgotPassword),
                              ),
                            ],
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.alertSurface,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: AppColors.alertBorder),
                              ),
                              child: Row(
                                children: [
                                  const AppVectorIcon(
                                    AppGlyph.alertTriangle,
                                    size: 18,
                                    color: AppColors.alertPrimary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _lockoutSec > 0
                                          ? '${ThaiCopy.loginLockedOut} ($_lockoutSec วิ)'
                                          : _errorText!,
                                      style: AppTypography.tabular(
                                        Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(color: AppColors.alertInk),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          FilledButton(
                            key: const Key('login_submit'),
                            onPressed: _submitting ? null : _submitEmail,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(
                                double.infinity,
                                AppSpacing.primaryCtaHeight,
                              ),
                            ),
                            child: Text(_submitting ? 'กำลังตรวจสอบ...' : ThaiCopy.loginButton),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: TextButton(
                      key: const Key('go_to_signup'),
                      onPressed: _submitting ? null : _openSignUp,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          AppSpacing.minTouchTarget,
                          AppSpacing.minTouchTarget,
                        ),
                        foregroundColor: AppColors.brand,
                      ),
                      child: const Text(ThaiCopy.signUpCtaLink),
                    ),
                  ),
                  if (widget.useMockBackend) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                            onTap: () => setState(() => _showDemoChips = !_showDemoChips),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: AppSpacing.minTouchTarget,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'บัญชี${ThaiCopy.demoBadge}',
                                        style: Theme.of(context).textTheme.labelLarge,
                                      ),
                                    ),
                                    AppVectorIcon(
                                      _showDemoChips
                                          ? AppGlyph.back
                                          : AppGlyph.chevronRight,
                                      size: 18,
                                      color: AppColors.inkMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_showDemoChips)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                0,
                                AppSpacing.lg,
                                AppSpacing.md,
                              ),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () =>
                                        _fillDemo('locker1@gmail.com', 'demo1234'),
                                    child: const Text('ตู้ที่ 1'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () =>
                                        _fillDemo('locker2@gmail.com', 'demo1234'),
                                    child: const Text('ตู้ที่ 2'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () =>
                                        _fillDemo('admin@gmail.com', 'admin1234'),
                                    child: const Text('ผู้ดูแล'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () =>
                                        _fillDemo('newuser@gmail.com', 'demo1234'),
                                    child: const Text('ผู้ใช้ใหม่'),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
