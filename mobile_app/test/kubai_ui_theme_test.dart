import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_locker/core/graphics/app_vector_icon.dart';
import 'package:smart_locker/core/graphics/kubai_emblem_badge.dart';
import 'package:smart_locker/core/graphics/smart_locker_app_icon.dart';
import 'package:smart_locker/core/theme/app_colors.dart';
import 'package:smart_locker/core/theme/app_theme.dart';

double _relativeLuminance(Color c) {
  double linearize(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('White-Green-Black palette meets WCAG 2.2 AA (>= 4.5:1) contrast', () {
    expect(_contrastRatio(AppColors.brand, Colors.white), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.brandPressed, Colors.white), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.ink, AppColors.card), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.inkMuted, AppColors.card), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.inkSubtle, AppColors.card), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.openInk, AppColors.openSurface), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.waitInk, AppColors.waitSurface), greaterThanOrEqualTo(4.5));
    expect(_contrastRatio(AppColors.alertPrimary, Colors.white), greaterThanOrEqualTo(4.5));
  });

  testWidgets('all 25 Kubai Line & Line-Duotone glyphs render without exceptions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final glyph in AppGlyph.values) ...[
                  AppVectorIcon(glyph, size: 24, duotone: true),
                  AppVectorIcon(glyph, size: 20, duotone: false, color: AppColors.brand),
                ],
                const KubaiEmblemBadge(glyph: AppGlyph.shieldLock),
                const KubaiEmblemBadge(glyph: AppGlyph.clock, tinted: true),
                const SmartLockerAppIcon(size: 72),
                const SmartLockerAppIcon(size: 30, elevated: false),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
