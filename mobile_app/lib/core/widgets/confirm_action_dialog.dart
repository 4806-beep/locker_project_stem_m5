import 'package:flutter/material.dart';
import '../graphics/app_vector_icon.dart';
import '../l10n/thai_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Reusable minimalist formal Thai confirmation dialog with >= 48dp buttons.
class ConfirmActionDialog extends StatelessWidget {
  const ConfirmActionDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = ThaiCopy.confirm,
    this.cancelLabel = ThaiCopy.cancel,
    this.isDestructive = false,
    this.glyph = AppGlyph.lockClosed,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;
  final AppGlyph glyph;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = ThaiCopy.confirm,
    String cancelLabel = ThaiCopy.cancel,
    bool isDestructive = false,
    AppGlyph glyph = AppGlyph.lockClosed,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ConfirmActionDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDestructive: isDestructive,
        glyph: glyph,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final accent = isDestructive ? AppColors.alertPrimary : AppColors.brand;
    final tint = isDestructive ? AppColors.alertSurface : AppColors.brandSoft;

    return Dialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              alignment: Alignment.center,
              child: AppVectorIcon(
                glyph,
                size: 26,
                color: isDestructive ? accent : AppColors.ink,
                accentColor: accent,
                duotone: !isDestructive,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(cancelLabel),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
