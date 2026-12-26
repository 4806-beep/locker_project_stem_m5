import 'package:flutter/material.dart';
import '../../../core/graphics/app_vector_icon.dart';
import '../../../core/graphics/locker_door_illustration.dart';
import '../../../core/l10n/thai_copy.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../domain/models/locker_unit.dart';
import 'otp_display_box.dart';

class LockerCard extends StatefulWidget {
  const LockerCard({
    super.key,
    required this.locker,
    this.onGeneratePin,
    this.onPinExpired,
    this.busy = false,
    this.action,
  });

  final LockerUnit locker;
  final VoidCallback? onGeneratePin;
  final VoidCallback? onPinExpired;
  final bool busy;
  final Widget? action;

  @override
  State<LockerCard> createState() => _LockerCardState();
}

class _LockerCardState extends State<LockerCard> {
  bool _localExpired = false;
  bool _hovered = false;

  @override
  void didUpdateWidget(covariant LockerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locker.activeOtp != widget.locker.activeOtp ||
        oldWidget.locker.otpExpiresAt != widget.locker.otpExpiresAt) {
      _localExpired = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locker = widget.locker;
    final showActiveOtp =
        locker.status == LockerVisualStatus.locked && locker.hasValidOtp && !_localExpired;
    final showCardlessPrompt =
        locker.status == LockerVisualStatus.locked && !showActiveOtp;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(
            color: _hovered ? AppColors.brandBorder : AppColors.border,
            width: _hovered ? 1.4 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: _hovered ? 0.06 : 0.025),
              blurRadius: _hovered ? 18 : 8,
              offset: Offset(0, _hovered ? 6 : 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                LockerDoorIllustration(status: locker.status, size: 60),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        locker.label,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      StatusBadge(status: locker.status),
                    ],
                  ),
                ),
              ],
            ),
            if (showActiveOtp) ...[
              const SizedBox(height: AppSpacing.lg),
              OtpDisplayBox(
                otp: locker.activeOtp!,
                expiresAt: locker.otpExpiresAt,
                busy: widget.busy,
                onRegenerate: widget.onGeneratePin,
                onExpired: () {
                  if (mounted) {
                    setState(() => _localExpired = true);
                    widget.onPinExpired?.call();
                  }
                },
              ),
            ] else if (showCardlessPrompt) ...[
              const SizedBox(height: AppSpacing.lg),
              Container(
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
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.brandSoft,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: const AppVectorIcon(
                            AppGlyph.keyRound,
                            size: 18,
                            color: AppColors.ink,
                            duotone: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ThaiCopy.otpTitle,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                ThaiCopy.pinEmptyHint,
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: AppColors.inkSubtle,
                                      fontWeight: FontWeight.w400,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.onGeneratePin != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        key: Key('generate_pin_${locker.id}'),
                        onPressed: widget.busy ? null : widget.onGeneratePin,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppVectorIcon(
                              AppGlyph.keyRound,
                              size: 18,
                              color: Colors.white,
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                ThaiCopy.generatePinButton,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (locker.alertHint != null) ...[
              const SizedBox(height: AppSpacing.md),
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
                        locker.alertHint!,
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
            if (widget.action != null) ...[
              const SizedBox(height: AppSpacing.md),
              widget.action!,
            ],
          ],
        ),
      ),
      ),
    );
  }
}
