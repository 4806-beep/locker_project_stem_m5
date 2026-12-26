import 'package:flutter/material.dart';
import '../../domain/models/locker_unit.dart';
import '../graphics/app_vector_icon.dart';
import '../l10n/thai_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Colorblind-safe minimalist status pill paired with formal Kubai vector glyphs.
/// - Locked: Solid Charcoal Black pill with crisp white text/icon (matches Stitch UI).
/// - Open: Soft Emerald Green pill with deep emerald ink.
/// - Waiting Open: Soft Warm Amber pill.
/// - Tamper: Soft Crimson Alert pill.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final LockerVisualStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, border, ink, glyph, label) = switch (status) {
      LockerVisualStatus.locked => (
          AppColors.ink,
          AppColors.ink,
          Colors.white,
          AppGlyph.lockClosed,
          ThaiCopy.statusLocked,
        ),
      LockerVisualStatus.open => (
          AppColors.openSurface,
          AppColors.openBorder,
          AppColors.openInk,
          AppGlyph.doorOpen,
          ThaiCopy.statusOpen,
        ),
      LockerVisualStatus.unlockedWaitOpen => (
          AppColors.waitSurface,
          AppColors.waitBorder,
          AppColors.waitInk,
          AppGlyph.openArrow,
          ThaiCopy.statusWaitOpen,
        ),
      LockerVisualStatus.tamper => (
          AppColors.alertSurface,
          AppColors.alertBorder,
          AppColors.alertInk,
          AppGlyph.alertTriangle,
          ThaiCopy.statusTamper,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppVectorIcon(glyph, size: 15, color: ink, strokeWidth: 2.0),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
