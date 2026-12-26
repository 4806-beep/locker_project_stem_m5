import 'package:flutter/material.dart';
import '../graphics/app_vector_icon.dart';
import '../graphics/smart_locker_app_icon.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Minimalist mobile-first header with app icon or Kubai leading/back icon and trailing pill.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = false,
    this.showAppIcon = true,
    this.leadingGlyph,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final bool showBack;
  final bool showAppIcon;
  final AppGlyph? leadingGlyph;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          if (showBack) ...[
            Semantics(
              button: true,
              label: 'ย้อนกลับ',
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                onTap: () => Navigator.of(context).maybePop(),
                child: const SizedBox(
                  width: AppSpacing.minTouchTarget,
                  height: AppSpacing.minTouchTarget,
                  child: Center(
                    child: AppVectorIcon(AppGlyph.back, size: 22, color: AppColors.ink),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
          ] else if (leadingGlyph != null) ...[
            AppVectorIcon(
              leadingGlyph!,
              size: 22,
              color: AppColors.ink,
              accentColor: AppColors.brand,
              duotone: true,
            ),
            const SizedBox(width: AppSpacing.sm),
          ] else if (showAppIcon) ...[
            const ExcludeSemantics(
              child: SmartLockerAppIcon(size: 30, elevated: false),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkSubtle,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
