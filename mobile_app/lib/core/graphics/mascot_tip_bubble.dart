import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'smart_locker_mascot.dart';

/// Pairs the Smart Locker mascot with a concise single-sentence Thai speech bubble.
class MascotTipBubble extends StatelessWidget {
  const MascotTipBubble({
    super.key,
    required this.mood,
    required this.message,
    this.mascotSize = 52,
  });

  final MascotMood mood;
  final String message;
  final double mascotSize;

  @override
  Widget build(BuildContext context) {
    final borderColor = switch (mood) {
      MascotMood.secure => AppColors.lockedBorder,
      MascotMood.open => AppColors.openBorder,
      MascotMood.alert => AppColors.alertBorder,
      MascotMood.waiting => AppColors.waitBorder,
    };
    final bgColor = switch (mood) {
      MascotMood.secure => AppColors.lockedSurface,
      MascotMood.open => AppColors.openSurface,
      MascotMood.alert => AppColors.alertSurface,
      MascotMood.waiting => AppColors.waitSurface,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SmartLockerMascot(mood: mood, size: mascotSize),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ),
      ],
    );
  }
}
