import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum MascotMood { secure, open, alert, waiting }

/// Original rounded Smart Locker mascot drawn programmatically with CustomPainter.
class SmartLockerMascot extends StatelessWidget {
  const SmartLockerMascot({
    super.key,
    required this.mood,
    this.size = 64,
  });

  final MascotMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MascotPainter(mood: mood)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({required this.mood});
  final MascotMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    final accent = switch (mood) {
      MascotMood.secure => AppColors.lockedPrimary,
      MascotMood.open => AppColors.openPrimary,
      MascotMood.alert => AppColors.alertPrimary,
      MascotMood.waiting => AppColors.waitPrimary,
    };
    final bodyFill = switch (mood) {
      MascotMood.secure => AppColors.lockedSurface,
      MascotMood.open => AppColors.openSurface,
      MascotMood.alert => AppColors.alertSurface,
      MascotMood.waiting => AppColors.waitSurface,
    };

    // Antenna
    final stroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(32 * s, 6 * s), Offset(32 * s, 14 * s), stroke);
    canvas.drawCircle(Offset(32 * s, 5 * s), 4 * s, Paint()..color = accent);

    // Body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(10 * s, 14 * s, 44 * s, 42 * s),
      Radius.circular(12 * s),
    );
    canvas.drawRRect(bodyRect, Paint()..color = bodyFill);
    canvas.drawRRect(bodyRect, stroke);

    // Face screen
    final screenRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(18 * s, 22 * s, 28 * s, 22 * s),
      Radius.circular(6 * s),
    );
    canvas.drawRRect(screenRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      screenRect,
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * s,
    );

    // Eyes
    final eyePaint = Paint()..color = AppColors.ink;
    canvas.drawCircle(Offset(26 * s, 31 * s), 2.6 * s, eyePaint);
    canvas.drawCircle(Offset(38 * s, 31 * s), 2.6 * s, eyePaint);

    // Mouth by mood
    final mouth = Path();
    final mouthPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * s
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case MascotMood.secure:
        mouth
          ..moveTo(27 * s, 37.5 * s)
          ..quadraticBezierTo(32 * s, 41 * s, 37 * s, 37.5 * s);
        break;
      case MascotMood.open:
        mouth
          ..moveTo(26 * s, 36.5 * s)
          ..quadraticBezierTo(32 * s, 42.5 * s, 38 * s, 36.5 * s);
        break;
      case MascotMood.alert:
        mouth
          ..moveTo(27 * s, 40 * s)
          ..quadraticBezierTo(32 * s, 36 * s, 37 * s, 40 * s);
        break;
      case MascotMood.waiting:
        mouth
          ..moveTo(28 * s, 38.5 * s)
          ..lineTo(36 * s, 38.5 * s);
        break;
    }
    canvas.drawPath(mouth, mouthPaint);

    // Feet
    final footPaint = Paint()..color = accent;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(18 * s, 56 * s, 8 * s, 4 * s), Radius.circular(2 * s)),
      footPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(38 * s, 56 * s, 8 * s, 4 * s), Radius.circular(2 * s)),
      footPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) => oldDelegate.mood != mood;
}
