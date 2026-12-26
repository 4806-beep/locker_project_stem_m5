import 'package:flutter/material.dart';
import '../graphics/app_vector_icon.dart';
import '../l10n/thai_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class EspOnlinePill extends StatelessWidget {
  const EspOnlinePill({
    super.key,
    required this.isOnline,
    required this.lastSeenAt,
  });

  final bool isOnline;
  final DateTime? lastSeenAt;

  @override
  Widget build(BuildContext context) {
    final bg = isOnline ? AppColors.openSurface : AppColors.alertSurface;
    final border = isOnline ? AppColors.openBorder : AppColors.alertBorder;
    final ink = isOnline ? AppColors.openInk : AppColors.alertInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppVectorIcon(
            AppGlyph.wifiBars,
            size: 15,
            color: ink,
            accentColor: AppColors.brand,
            duotone: isOnline,
            wifiLevel: isOnline ? 4 : 1,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              isOnline ? ThaiCopy.formatLastSeen(lastSeenAt) : 'ออฟไลน์',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: ink),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
