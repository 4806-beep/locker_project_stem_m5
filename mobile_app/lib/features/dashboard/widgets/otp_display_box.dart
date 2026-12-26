import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../../core/graphics/app_vector_icon.dart';
import '../../../core/l10n/thai_copy.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';

/// High-contrast single-line 4-digit PIN box (••••) with 10s auto-hide,
/// live 60s expiry countdown pill, lifecycle re-mask, and 1-tap copy.
class OtpDisplayBox extends StatefulWidget {
  const OtpDisplayBox({
    super.key,
    required this.otp,
    this.expiresAt,
    this.onExpired,
    this.onRegenerate,
    this.busy = false,
  });

  final String otp;
  final DateTime? expiresAt;
  final VoidCallback? onExpired;
  final VoidCallback? onRegenerate;
  final bool busy;

  @override
  State<OtpDisplayBox> createState() => _OtpDisplayBoxState();
}

class _OtpDisplayBoxState extends State<OtpDisplayBox> {
  static const int _revealSeconds = 10;

  bool _revealed = false;
  bool _copied = false;
  bool _notifiedExpired = false;
  int _remaining = 0;
  int? _ttlSeconds;
  Timer? _timer;
  Timer? _ttlTimer;
  Timer? _copyTimer;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onInactive: _hideOtp,
      onPause: _hideOtp,
    );
    _syncExpiryTimer();
  }

  @override
  void didUpdateWidget(covariant OtpDisplayBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.otp != widget.otp) {
      _timer?.cancel();
      _timer = null;
      _revealed = false;
      _remaining = 0;
      _notifiedExpired = false;
    } else if (widget.expiresAt != null && widget.expiresAt!.isAfter(DateTime.now())) {
      _notifiedExpired = false;
    }
    if (oldWidget.expiresAt != widget.expiresAt || oldWidget.otp != widget.otp) {
      _syncExpiryTimer();
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _timer?.cancel();
    _ttlTimer?.cancel();
    _copyTimer?.cancel();
    super.dispose();
  }

  void _notifyExpiredOnce() {
    if (_notifiedExpired) return;
    _notifiedExpired = true;
    widget.onExpired?.call();
  }

  void _syncExpiryTimer() {
    _ttlTimer?.cancel();
    final exp = widget.expiresAt;
    if (exp == null) {
      _ttlSeconds = null;
      return;
    }

    int computeRem() {
      final remMs = exp.difference(DateTime.now()).inMilliseconds;
      return remMs <= 0 ? 0 : (remMs + 999) ~/ 1000;
    }

    final initialRem = computeRem();
    _ttlSeconds = initialRem;
    if (initialRem <= 0) {
      _revealed = false;
      _remaining = 0;
      _timer?.cancel();
      _timer = null;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyExpiredOnce();
      });
      return;
    }

    _ttlTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final rem = computeRem();
      if (!mounted) return;
      setState(() => _ttlSeconds = rem);
      if (rem <= 0) {
        _ttlTimer?.cancel();
        _hideOtp();
        _notifyExpiredOnce();
      }
    });
  }

  void _toggleReveal() {
    if (_revealed) {
      _hideOtp();
      return;
    }
    _timer?.cancel();
    setState(() {
      _revealed = true;
      _remaining = _revealSeconds;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _hideOtp();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _hideOtp() {
    _timer?.cancel();
    _timer = null;
    if (!_revealed || !mounted) return;
    setState(() {
      _revealed = false;
      _remaining = 0;
    });
  }

  Future<void> _copyOtp() async {
    await Clipboard.setData(ClipboardData(text: widget.otp));
    if (!mounted) return;
    final view = View.of(context);
    SemanticsService.sendAnnouncement(view, ThaiCopy.otpCopied, TextDirection.ltr);
    _copyTimer?.cancel();
    setState(() => _copied = true);
    _copyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  String _formatCountdown(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final expired = _ttlSeconds != null && _ttlSeconds! <= 0;
    final display = _revealed ? widget.otp.split('').join(' ') : '• • • •';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  ThaiCopy.otpTitle,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                ),
              ),
              if (_ttlSeconds != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: expired ? AppColors.alertSurface : AppColors.waitSurface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    border: Border.all(
                      color: expired ? AppColors.alertBorder : AppColors.waitBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppVectorIcon(
                        AppGlyph.clock,
                        size: 13,
                        color: expired ? AppColors.alertInk : AppColors.waitInk,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        expired
                            ? 'หมดอายุแล้ว'
                            : 'เหลือเวลา ${_formatCountdown(_ttlSeconds!)}',
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelMedium!.copyWith(
                                color: expired ? AppColors.alertInk : AppColors.waitInk,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_ttlSeconds != null && !expired) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: LinearProgressIndicator(
                value: (_ttlSeconds! / 60).clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _ttlSeconds! <= 15 ? AppColors.waitPrimary : AppColors.brand,
                ),
              ),
            ),
          ],
          if (_revealed) ...[
            const SizedBox(height: 4),
            Text(
              'ซ่อนใน $_remaining วิ',
              style: AppTypography.tabular(
                Theme.of(context)
                    .textTheme
                    .labelMedium!
                    .copyWith(color: AppColors.brand),
              ),
            ),
          ],
          if (!expired) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label: _revealed ? 'ซ่อนรหัส OTP' : ThaiCopy.otpTapToReveal,
                    child: InkWell(
                      key: const Key('otp_reveal_button'),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      onTap: _toggleReveal,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        child: Row(
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  display,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: AppTypography.tabular(
                                    const TextStyle(
                                      fontFamily: AppTypography.fontFamily,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 3.5,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            AppVectorIcon(
                              _revealed ? AppGlyph.eyeOff : AppGlyph.eye,
                              size: 20,
                              color: AppColors.inkMuted,
                              duotone: !_revealed,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Semantics(
                  button: true,
                  label: _copied ? ThaiCopy.otpCopied : ThaiCopy.otpCopy,
                  child: InkWell(
                    key: const Key('otp_copy_button'),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    onTap: _copyOtp,
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 40,
                        minWidth: AppSpacing.minTouchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: _copied ? AppColors.brandSoft : AppColors.card,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                        border: Border.all(
                          color: _copied ? AppColors.brandBorder : AppColors.brand,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppVectorIcon(
                            _copied ? AppGlyph.check : AppGlyph.copy,
                            size: 16,
                            color: AppColors.brand,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _copied ? ThaiCopy.otpCopied : ThaiCopy.otpCopy,
                            maxLines: 1,
                            softWrap: false,
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: AppColors.brandPressed,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              ThaiCopy.pinReadyHint,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.inkSubtle,
                    fontWeight: FontWeight.w400,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
          if (widget.onRegenerate != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              key: const Key('otp_regenerate_button'),
              onPressed: widget.busy ? null : widget.onRegenerate,
              child: const Text(ThaiCopy.regeneratePinButton),
            ),
          ],
        ],
      ),
    );
  }
}
