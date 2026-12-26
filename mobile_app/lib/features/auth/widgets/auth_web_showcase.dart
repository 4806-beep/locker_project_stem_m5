import 'package:flutter/material.dart';
import '../../../core/graphics/app_vector_icon.dart';
import '../../../core/graphics/smart_locker_app_icon.dart';
import '../../../core/l10n/thai_copy.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';

/// Formal Charcoal & Emerald architectural showcase panel rendered beside
/// Login / Sign-Up forms on desktop Web viewports (>= 960px).
class AuthWebShowcasePanel extends StatelessWidget {
  const AuthWebShowcasePanel({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.horizontal(
        left: Radius.circular(AppSpacing.radiusLg),
      ),
      child: Container(
        key: const Key('auth_web_showcase'),
        color: AppColors.ink,
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _LockerGridPatternPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          ExcludeSemantics(
                            child: SmartLockerAppIcon(
                              size: 52,
                              elevated: false,
                            ),
                          ),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ThaiCopy.appTitle,
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontFamilyFallback:
                                        AppTypography.fontFamilyFallback,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Text(
                                  'Smart Locker Web Console',
                                  style: TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontFamilyFallback:
                                        AppTypography.fontFamilyFallback,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF9CA3AF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brand.withValues(alpha: 0.22),
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusPill),
                          border: Border.all(
                            color: AppColors.brand.withValues(alpha: 0.6),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 7,
                              height: 7,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xFF34D399),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'ระบบควบคุมตู้ล็อกเกอร์อัจฉริยะ',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontFamilyFallback:
                                      AppTypography.fontFamilyFallback,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFA7F3D0),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'ปลอดภัย โปร่งใส\nควบคุมได้ทุกที่แบบเรียลไทม์',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontFamilyFallback: AppTypography.fontFamilyFallback,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'จัดการตู้ล็อกเกอร์ สร้างรหัสเปิดตู้ใช้ครั้งเดียว และติดตามสถานะความปลอดภัยได้จากเบราว์เซอร์และมือถือ',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontFamilyFallback: AppTypography.fontFamilyFallback,
                          fontSize: 14,
                          height: 1.5,
                          color: Color(0xFFD1D5DB),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Column(
                    children: [
                      _FeatureRow(
                        glyph: AppGlyph.keyRound,
                        title: 'รหัสเปิดตู้ใช้ครั้งเดียว 60 วินาที',
                        subtitle: 'สร้างรหัส 4 หลักใหม่ทุกครั้ง ลดความเสี่ยงรหัสซ้ำ',
                      ),
                      SizedBox(height: 14),
                      _FeatureRow(
                        glyph: AppGlyph.shieldLock,
                        title: 'แจ้งเตือนการงัดแงะทันที',
                        subtitle: 'ตรวจจับสถานะประตูและบันทึกประวัติอัตโนมัติ',
                      ),
                      SizedBox(height: 14),
                      _FeatureRow(
                        glyph: AppGlyph.wifiBars,
                        title: 'ซิงก์สถานะกับ ESP32 แบบเรียลไทม์',
                        subtitle: 'ตรวจสอบสถานะออนไลน์ของตู้ได้ตลอด 24 ชั่วโมง',
                      ),
                    ],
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

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.glyph,
    required this.title,
    required this.subtitle,
  });

  final AppGlyph glyph;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          alignment: Alignment.center,
          child: AppVectorIcon(
            glyph,
            size: 17,
            color: Colors.white,
            accentColor: const Color(0xFF34D399),
            duotone: true,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontFamilyFallback: AppTypography.fontFamilyFallback,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontFamilyFallback: AppTypography.fontFamilyFallback,
                  fontSize: 12.5,
                  color: Color(0xFF9CA3AF),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LockerGridPatternPainter extends CustomPainter {
  const _LockerGridPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const step = 36.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Subtle geometric emerald accent ring at bottom-right
    final accentPaint = Paint()
      ..color = AppColors.brand.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;
    canvas.drawCircle(
      Offset(size.width * 0.92, size.height * 0.94),
      96,
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
