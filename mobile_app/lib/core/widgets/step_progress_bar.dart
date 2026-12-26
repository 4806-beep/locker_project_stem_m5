import 'package:flutter/material.dart';
import '../../domain/models/unlock_command.dart';
import '../graphics/app_vector_icon.dart';
import '../l10n/thai_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Animated 0–100% progress bar tracking real command states (sending -> ack -> done/error).
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({
    super.key,
    required this.command,
    this.onRetry,
  });

  final UnlockCommandState command;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (command.phase == CommandPhase.idle) {
      return const SizedBox.shrink();
    }

    final isErr = command.phase == CommandPhase.failed;
    final isOk = command.phase == CommandPhase.succeeded;
    final barColor = isErr
        ? AppColors.alertPrimary
        : isOk
            ? AppColors.openPrimary
            : AppColors.ink;
    final bgColor = isErr
        ? AppColors.alertSurface
        : isOk
            ? AppColors.openSurface
            : AppColors.card;
    final borderColor = isErr
        ? AppColors.alertBorder
        : isOk
            ? AppColors.openBorder
            : AppColors.border;
    final pct = (command.progress * 100).round();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      liveRegion: true,
      label: '${command.message} $pct เปอร์เซ็นต์',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (isOk)
                  AppVectorIcon(AppGlyph.check, size: 18, color: barColor)
                else if (isErr)
                  AppVectorIcon(AppGlyph.alertTriangle, size: 18, color: barColor),
                if (isOk || isErr) const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    command.message,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(color: barColor),
                  ),
                ),
                Text(
                  '$pct%',
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelLarge!.copyWith(color: barColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: Container(
                height: 8,
                color: AppColors.surfaceSubtle,
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: command.progress),
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  builder: (_, value, _) {
                    return FractionallySizedBox(
                      widthFactor: value.clamp(0.0, 1.0),
                      child: Container(color: barColor),
                    );
                  },
                ),
              ),
            ),
            if (isErr && onRetry != null) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.alertInk,
                  side: const BorderSide(color: AppColors.alertPrimary),
                ),
                child: const Text(ThaiCopy.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
