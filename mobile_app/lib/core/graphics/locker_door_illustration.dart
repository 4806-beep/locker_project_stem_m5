import 'package:flutter/material.dart';
import '../../domain/models/locker_unit.dart';
import '../theme/app_colors.dart';

/// Minimalist geometric compartment illustration harmonized with Kubai Line-Duotone icons
/// in Charcoal Black (#111827), Emerald Green (#0F7A4A), and Pure White (#FFFFFF).
class LockerDoorIllustration extends StatelessWidget {
  const LockerDoorIllustration({
    super.key,
    required this.status,
    this.size = 64,
  });

  final LockerVisualStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LockerDoorPainter(status: status)),
    );
  }
}

class _LockerDoorPainter extends CustomPainter {
  _LockerDoorPainter({required this.status});
  final LockerVisualStatus status;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    final (frameStroke, accent, surface) = switch (status) {
      LockerVisualStatus.locked => (
          AppColors.ink,
          AppColors.brand,
          AppColors.surfaceSubtle,
        ),
      LockerVisualStatus.open => (
          AppColors.openPrimary,
          AppColors.openPrimary,
          AppColors.openSurface,
        ),
      LockerVisualStatus.unlockedWaitOpen => (
          AppColors.waitPrimary,
          AppColors.waitPrimary,
          AppColors.waitSurface,
        ),
      LockerVisualStatus.tamper => (
          AppColors.alertPrimary,
          AppColors.alertPrimary,
          AppColors.alertSurface,
        ),
    };

    // Soft squircle tile backdrop matching Stitch dashboard card
    final backdrop = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, 64 * s, 64 * s),
      Radius.circular(14 * s),
    );
    canvas.drawRRect(backdrop, Paint()..color = surface);

    final stroke = Paint()
      ..color = frameStroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(16 * s, 12 * s, 32 * s, 40 * s),
      Radius.circular(6 * s),
    );
    canvas.drawRRect(body, Paint()..color = Colors.white);
    canvas.drawRRect(body, stroke);

    if (status == LockerVisualStatus.open || status == LockerVisualStatus.tamper) {
      final leaf = Path()
        ..moveTo(18 * s, 14 * s)
        ..lineTo(38 * s, 18 * s)
        ..lineTo(38 * s, 46 * s)
        ..lineTo(18 * s, 50 * s)
        ..close();
      canvas.drawPath(leaf, Paint()..color = surface);
      canvas.drawPath(
        leaf,
        Paint()
          ..color = frameStroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * s
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawCircle(Offset(32.5 * s, 32 * s), 2.4 * s, Paint()..color = accent);
    } else {
      // Minimalist handle bar + status LED dot (matching Stitch formal compartment mark)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(22 * s, 41 * s, 13 * s, 4.5 * s),
          Radius.circular(2.2 * s),
        ),
        Paint()
          ..color = frameStroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s,
      );
      canvas.drawCircle(Offset(41 * s, 31 * s), 2.8 * s, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _LockerDoorPainter oldDelegate) => oldDelegate.status != status;
}
