import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/kubai_emblem_badge.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';

class WifiSetupGuideScreen extends StatelessWidget {
  const WifiSetupGuideScreen({super.key});

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppHeader(title: ThaiCopy.wifiGuideTitle, showBack: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Row(
                    children: [
                      const KubaiEmblemBadge(
                        glyph: AppGlyph.wifiBars,
                        size: 48,
                        iconSize: 22,
                        tinted: true,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          '3 ขั้นตอนเชื่อม Wi-Fi 2.4 GHz',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _StepCard(
                    step: '1/3',
                    title: 'เปิดโหมดตั้งค่า',
                    body: ThaiCopy.wifiGuideStep1,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _StepCard(
                    step: '2/3',
                    title: 'เชื่อม Wi-Fi ตู้',
                    body: ThaiCopy.wifiGuideStep2,
                    copyLabel: 'SmartLocker-Setup',
                    onCopy: () => _copy(context, 'SmartLocker-Setup'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _StepCard(
                    step: '3/3',
                    title: 'เลือกเครือข่าย',
                    body: ThaiCopy.wifiGuideStep3,
                    copyLabel: '192.168.4.1',
                    onCopy: () => _copy(context, 'http://192.168.4.1'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.title,
    required this.body,
    this.copyLabel,
    this.onCopy,
  });

  final String step;
  final String title;
  final String body;
  final String? copyLabel;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Text(
                    step,
                    style: AppTypography.tabular(
                      Theme.of(context)
                          .textTheme
                          .labelMedium!
                          .copyWith(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(body, style: Theme.of(context).textTheme.bodyMedium),
            if (copyLabel != null && onCopy != null) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: onCopy,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.brandPressed,
                  side: const BorderSide(color: AppColors.brandBorder),
                  backgroundColor: AppColors.brandSoft,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppVectorIcon(
                      AppGlyph.copy,
                      size: 16,
                      color: AppColors.brand,
                    ),
                    const SizedBox(width: 6),
                    Text(copyLabel!),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
