import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/kubai_emblem_badge.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import 'widgets/auth_web_showcase.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.authRepository,
    required this.onSignedUp,
    this.restrictToGmail = false,
  });

  final AuthRepository authRepository;
  final ValueChanged<AuthSession> onSignedUp;
  final bool restrictToGmail;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _submitting = false;
  bool _emailSent = false;
  String? _errorText;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _signUpGoogle() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      final session = await widget.authRepository.signInWithGoogle(rememberMe: true);
      if (!mounted) return;
      widget.onSignedUp(session);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = switch (e.reason) {
          AuthFailureReason.disabledAccount => ThaiCopy.loginDisabledAccount,
          AuthFailureReason.googleCanceled => ThaiCopy.loginGoogleCanceled,
          AuthFailureReason.googleFailed => ThaiCopy.loginGoogleFailed,
          _ => ThaiCopy.loginNetworkError,
        };
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _signUpEmail() async {
    if (_submitting) return;
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    final confirm = _confirmCtrl.text;

    if (name.isEmpty) {
      setState(() => _errorText = 'กรุณากรอกชื่อที่แสดง');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _errorText = 'รูปแบบอีเมลไม่ถูกต้อง');
      return;
    }
    if (widget.restrictToGmail && !email.toLowerCase().endsWith('@gmail.com')) {
      setState(() => _errorText = 'กรุณาใช้อีเมล @gmail.com สำหรับการสมัครสมาชิก');
      return;
    }
    if (pass.length < 8) {
      setState(() => _errorText = 'รหัสผ่านอย่างน้อย 8 ตัวอักษร');
      return;
    }
    if (pass != confirm) {
      setState(() => _errorText = 'รหัสผ่านไม่ตรงกัน');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final outcome = await widget.authRepository.signUpWithEmail(
        email: email,
        password: pass,
        displayName: name,
      );
      if (!mounted) return;
      if (outcome.needsEmailConfirmation) {
        setState(() => _emailSent = true);
        return;
      }
      if (outcome.session != null) {
        widget.onSignedUp(outcome.session!);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = switch (e.reason) {
          AuthFailureReason.emailAlreadyUsed => 'อีเมลนี้ถูกใช้งานแล้ว',
          AuthFailureReason.weakPassword => 'รหัสผ่านอย่างน้อย 8 ตัวอักษร',
          AuthFailureReason.invalidEmail => 'รูปแบบอีเมลไม่ถูกต้อง',
          _ => ThaiCopy.loginNetworkError,
        };
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppHeader(title: ThaiCopy.signUpTitle, showBack: true),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Center(
                  child: isWide && !_emailSent
                      ? ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusLg),
                              border: Border.all(color: AppColors.border),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.ink.withValues(alpha: 0.06),
                                  blurRadius: 28,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Expanded(
                                    flex: 5,
                                    child: AuthWebShowcasePanel(),
                                  ),
                                  Expanded(
                                    flex: 6,
                                    child: Padding(
                                      padding: const EdgeInsets.all(32),
                                      child: _buildSignUpFields(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: _emailSent
                              ? Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.xl),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Center(
                                          child: KubaiEmblemBadge(
                                            glyph: AppGlyph.mail,
                                            size: 60,
                                            iconSize: 28,
                                            tinted: true,
                                          ),
                                        ),
                                        const SizedBox(height: AppSpacing.lg),
                                        Text(
                                          ThaiCopy.signUpEmailSentTitle,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: AppSpacing.xs),
                                        Text(
                                          ThaiCopy.signUpEmailSentBody,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: AppSpacing.xl),
                                        FilledButton(
                                          key: const Key('signup_back_to_login'),
                                          onPressed: () =>
                                              Navigator.of(context).pop(),
                                          child: const Text(ThaiCopy.backToLogin),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.xl),
                                    child: _buildSignUpFields(context),
                                  ),
                                ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignUpFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                                  OutlinedButton(
                                    key: const Key('signup_google'),
                                    onPressed: _submitting ? null : _signUpGoogle,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(double.infinity, 52),
                                      foregroundColor: AppColors.ink,
                                      side: const BorderSide(color: AppColors.border, width: 1.3),
                                    ),
                                    child: const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        AppVectorIcon(AppGlyph.googleMark, size: 20),
                                        SizedBox(width: 10),
                                        Flexible(
                                          child: Text(
                                            ThaiCopy.signUpWithGoogle,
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
                                    key: const Key('signup_name'),
                                    controller: _nameCtrl,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      hintText: ThaiCopy.displayNameLabel,
                                      prefixIcon: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: Center(
                                          child: AppVectorIcon(
                                            AppGlyph.users,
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
                                    key: const Key('signup_email'),
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    decoration: const InputDecoration(
                                      hintText: ThaiCopy.emailHint,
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
                                    key: const Key('signup_password'),
                                    controller: _passCtrl,
                                    obscureText: _obscurePass,
                                    textInputAction: TextInputAction.next,
                                    decoration: InputDecoration(
                                      hintText: '${ThaiCopy.passwordLabel} (8+)',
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
                                        label: _obscurePass ? 'แสดงรหัสผ่าน' : 'ซ่อนรหัสผ่าน',
                                        child: InkWell(
                                          onTap: () => setState(
                                            () => _obscurePass = !_obscurePass,
                                          ),
                                          child: SizedBox(
                                            width: AppSpacing.minTouchTarget,
                                            height: AppSpacing.minTouchTarget,
                                            child: Center(
                                              child: AppVectorIcon(
                                                _obscurePass
                                                    ? AppGlyph.eye
                                                    : AppGlyph.eyeOff,
                                                size: 20,
                                                color: AppColors.inkMuted,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  TextField(
                                    key: const Key('signup_confirm_password'),
                                    controller: _confirmCtrl,
                                    obscureText: _obscurePass,
                                    onSubmitted: (_) => _signUpEmail(),
                                    decoration: const InputDecoration(
                                      hintText: ThaiCopy.confirmPasswordLabel,
                                      prefixIcon: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: Center(
                                          child: AppVectorIcon(
                                            AppGlyph.check,
                                            size: 19,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_errorText != null) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    Container(
                                      padding: const EdgeInsets.all(AppSpacing.md),
                                      decoration: BoxDecoration(
                                        color: AppColors.alertSurface,
                                        borderRadius:
                                            BorderRadius.circular(AppSpacing.radiusMd),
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
                                              _errorText!,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(color: AppColors.alertInk),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.lg),
        FilledButton(
          key: const Key('signup_submit'),
          onPressed: _submitting ? null : _signUpEmail,
          style: FilledButton.styleFrom(
            minimumSize: const Size(
              double.infinity,
              AppSpacing.primaryCtaHeight,
            ),
          ),
          child: Text(
            _submitting ? 'กำลังสมัคร...' : ThaiCopy.signUpButton,
          ),
        ),
      ],
    );
  }
}
