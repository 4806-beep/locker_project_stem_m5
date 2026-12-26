import 'package:flutter/material.dart';
import '../graphics/app_vector_icon.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class AppNavItem {
  const AppNavItem({required this.label, required this.glyph});
  final String label;
  final AppGlyph glyph;
}

/// Role-adaptive mobile-first bottom navigation using formal Kubai Line-Duotone icons.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (i) {
            final selected = i == currentIndex;
            final iconColor = selected ? AppColors.ink : AppColors.inkSubtle;
            final labelColor = selected ? AppColors.brandPressed : AppColors.inkSubtle;
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: items[i].label,
                child: InkWell(
                  onTap: () => onTap(i),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 62),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: selected ? AppColors.brandSoft : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                            ),
                            child: AppVectorIcon(
                              items[i].glyph,
                              size: 22,
                              color: iconColor,
                              accentColor: AppColors.brand,
                              duotone: selected,
                              strokeWidth: selected ? 2.15 : 1.85,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            items[i].label,
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: labelColor,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
