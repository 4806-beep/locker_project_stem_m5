import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_vector_icon.dart';

/// Formal Kubai Emblem Badge replacing playful mascot speech bubbles.
/// Clean White / Soft-Emerald rounded square housing a Kubai Line-Duotone glyph.
class KubaiEmblemBadge extends StatelessWidget {
  const KubaiEmblemBadge({
    super.key,
    required this.glyph,
    this.size = 56,
    this.iconSize = 28,
    this.tinted = false,
  });

  final AppGlyph glyph;
  final double size;
  final double iconSize;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tinted ? AppColors.brandSoft : AppColors.card,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: tinted ? AppColors.brandBorder : AppColors.border,
          width: 1.2,
        ),
      ),
      alignment: Alignment.center,
      child: AppVectorIcon(
        glyph,
        size: iconSize,
        color: AppColors.ink,
        accentColor: AppColors.brand,
        duotone: true,
      ),
    );
  }
}
