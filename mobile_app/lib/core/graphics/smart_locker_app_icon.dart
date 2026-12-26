import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Signature Smart Locker application icon rendered natively with CustomPainter.
/// Matches the Android/iOS/Web launcher icon using the White-Green-Black palette.
class SmartLockerAppIcon extends StatelessWidget {
  const SmartLockerAppIcon({
    super.key,
    this.size = 64,
    this.elevated = true,
  });

  final double size;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.24;
    return RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: elevated
              ? [
                  BoxShadow(
                    color: AppColors.brand.withValues(alpha: 0.20),
                    blurRadius: size * 0.28,
                    offset: Offset(0, size * 0.10),
                  ),
                ]
              : null,
        ),
        child: CustomPaint(
          painter: _SmartLockerAppIconPainter(),
        ),
      ),
    );
  }
}

class _SmartLockerAppIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2.0;
    final cy = h / 2.0;

    // Outer emerald app icon tile
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(outerRect, Paint()..color = AppColors.brand);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.02, h * 0.02, w * 0.96, h * 0.96),
        Radius.circular(w * 0.22),
      ),
      Paint()
        ..color = AppColors.brandPressed
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.022),
    );

    // Scale unit u so 44u emblem occupies ~68% of tile
    final u = (w * 0.68) / 44.0;

    // White 2-compartment locker cabinet
    final cabRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 21 * u, cy - 20 * u, 42 * u, 40 * u),
      Radius.circular(7.5 * u),
    );
    canvas.drawRRect(cabRect, Paint()..color = Colors.white);

    // Left & right compartment doors
    final pad = 3.2 * u;
    final gap = 2.4 * u;
    final doorFill = Paint()..color = AppColors.brandSoft;
    final doorStroke = Paint()
      ..color = AppColors.lockedBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, 1.1 * u);

    final leftDoor = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        cx - 21 * u + pad,
        cy - 20 * u + pad,
        cx - gap / 2,
        cy + 20 * u - pad,
      ),
      Radius.circular(3.8 * u),
    );
    final rightDoor = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        cx + gap / 2,
        cy - 20 * u + pad,
        cx + 21 * u - pad,
        cy + 20 * u - pad,
      ),
      Radius.circular(3.8 * u),
    );
    canvas.drawRRect(leftDoor, doorFill);
    canvas.drawRRect(leftDoor, doorStroke);
    canvas.drawRRect(rightDoor, doorFill);
    canvas.drawRRect(rightDoor, doorStroke);

    // Door handles
    final handlePaint = Paint()..color = AppColors.ink;
    final hw = math.max(1.1, 1.8 * u);
    final hh = 9.0 * u;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx - 14.5 * u, cy), width: hw, height: hh),
        Radius.circular(hw / 2),
      ),
      handlePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx + 14.5 * u, cy), width: hw, height: hh),
        Radius.circular(hw / 2),
      ),
      handlePaint,
    );

    // Status LED dots
    final rDot = math.max(1.0, 1.3 * u);
    canvas.drawCircle(
      Offset(cx - 15.0 * u, cy - 13.6 * u),
      rDot,
      Paint()..color = AppColors.brand,
    );
    canvas.drawCircle(
      Offset(cx + 15.0 * u, cy - 13.6 * u),
      rDot,
      Paint()..color = AppColors.ink,
    );

    // Central charcoal security badge
    final badgeR = 10.6 * u;
    canvas.drawCircle(Offset(cx, cy), badgeR, Paint()..color = AppColors.ink);
    canvas.drawCircle(
      Offset(cx, cy),
      badgeR,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 2.2 * u),
    );

    // Padlock shackle
    final shR = 4.0 * u;
    final shCy = cy - 3.6 * u;
    final shPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.3, 1.9 * u)
      ..strokeCap = StrokeCap.round;
    final shacklePath = Path()
      ..moveTo(cx - shR, cy - 1.0 * u)
      ..lineTo(cx - shR, shCy)
      ..arcTo(
        Rect.fromCircle(center: Offset(cx, shCy), radius: shR),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(cx + shR, cy - 1.0 * u);
    canvas.drawPath(shacklePath, shPaint);

    // Padlock body
    final lockRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - 5.7 * u, cy - 1.6 * u, 11.4 * u, 8.4 * u),
      Radius.circular(2.1 * u),
    );
    canvas.drawRRect(lockRect, Paint()..color = AppColors.brand);
    canvas.drawRRect(
      lockRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.9, 1.3 * u),
    );

    // White keyhole
    final khY = cy + 1.8 * u;
    final khPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx, khY), math.max(0.9, 1.55 * u), khPaint);
    final keySlot = Path()
      ..moveTo(cx - 0.85 * u, khY + 0.5 * u)
      ..lineTo(cx + 0.85 * u, khY + 0.5 * u)
      ..lineTo(cx + 1.15 * u, khY + 3.6 * u)
      ..lineTo(cx - 1.15 * u, khY + 3.6 * u)
      ..close();
    canvas.drawPath(keySlot, khPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
