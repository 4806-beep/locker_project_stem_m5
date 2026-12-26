import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'kubai_icon_paths.dart';

enum AppGlyph {
  lockClosed,
  doorOpen,
  openArrow,
  keyRound,
  alertTriangle,
  wifiBars,
  navHome,
  navHistory,
  navAdmin,
  navSettings,
  eye,
  eyeOff,
  copy,
  check,
  back,
  shield,
  shieldLock,
  clock,
  wrench,
  logout,
  chevronRight,
  googleMark,
  users,
  refresh,
  mail,
}

/// Formal Kubai Line / Line-Duotone vector icon renderer (zero icon font dependencies).
/// Renders authentic 24x24 optical-grid Kubai Line geometry via CustomPainter.
class AppVectorIcon extends StatelessWidget {
  const AppVectorIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color = AppColors.ink,
    this.accentColor,
    this.duotone = false,
    this.strokeWidth = 2.0,
    this.wifiLevel = 4,
  });

  final AppGlyph glyph;
  final double size;
  final Color color;
  /// Secondary/detail color used when [duotone] is true (defaults to [AppColors.brand]).
  final Color? accentColor;
  /// Enables Kubai Line-Duotone styling (primary strokes in [color], details in [accentColor]).
  final bool duotone;
  final double strokeWidth;
  final int wifiLevel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KubaiGlyphPainter(
          glyph: glyph,
          color: color,
          accentColor: accentColor ?? AppColors.brand,
          duotone: duotone,
          strokeWidth: strokeWidth,
          wifiLevel: wifiLevel,
        ),
      ),
    );
  }
}

class _KubaiGlyphPainter extends CustomPainter {
  _KubaiGlyphPainter({
    required this.glyph,
    required this.color,
    required this.accentColor,
    required this.duotone,
    required this.strokeWidth,
    required this.wifiLevel,
  });

  final AppGlyph glyph;
  final Color color;
  final Color accentColor;
  final bool duotone;
  final double strokeWidth;
  final int wifiLevel;

  String? _kubaiKey() {
    return switch (glyph) {
      AppGlyph.lockClosed => 'lock',
      AppGlyph.doorOpen => 'door-open',
      AppGlyph.openArrow => 'lock-open',
      AppGlyph.keyRound => 'key-round',
      AppGlyph.alertTriangle => 'triangle-alert',
      AppGlyph.wifiBars => wifiLevel <= 1 ? 'wifi-off' : 'wifi',
      AppGlyph.navHome => 'home',
      AppGlyph.navHistory => 'history',
      AppGlyph.navAdmin => 'shield-check',
      AppGlyph.navSettings => 'sliders',
      AppGlyph.eye => 'eye',
      AppGlyph.eyeOff => 'eye-off',
      AppGlyph.copy => 'copy',
      AppGlyph.check => 'check',
      AppGlyph.back => 'chevron-left',
      AppGlyph.shield => 'shield',
      AppGlyph.shieldLock => 'shield-lock',
      AppGlyph.clock => 'clock',
      AppGlyph.wrench => 'wrench',
      AppGlyph.logout => 'log-out',
      AppGlyph.chevronRight => 'chevron-right',
      AppGlyph.users => 'users',
      AppGlyph.refresh => 'rotate-cw',
      AppGlyph.mail => 'mail',
      AppGlyph.googleMark => null,
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    if (glyph == AppGlyph.googleMark) {
      _paintGoogleMark(canvas, s);
      return;
    }

    final key = _kubaiKey();
    final spec = key != null ? kKubaiLineIcons[key] : null;
    if (spec == null) return;

    final hasSlashCut = spec.slashCutD != null && spec.layers.length >= 2;
    if (hasSlashCut) {
      canvas.saveLayer(Rect.fromLTWH(0, 0, size.width, size.height), Paint());
    }

    final bodyCount = hasSlashCut ? spec.layers.length - 1 : spec.layers.length;
    for (var i = 0; i < bodyCount; i++) {
      _paintLayer(canvas, spec.layers[i], s);
    }

    if (hasSlashCut) {
      final cutPath = _parseSvgPath(spec.slashCutD!, s);
      final cutPaint = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.75 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(cutPath, cutPaint);
      _paintLayer(canvas, spec.layers.last, s);
      canvas.restore();
    }
  }

  void _paintLayer(Canvas canvas, KubaiPathLayer layer, double s) {
    final layerColor = (duotone && layer.isAccent) ? accentColor : color;
    final path = _parseSvgPath(layer.d, s);
    if (layer.evenOdd) {
      path.fillType = PathFillType.evenOdd;
    }
    if (layer.isFilled) {
      final fillPaint = Paint()
        ..color = layerColor
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, fillPaint);
    }
    if (layer.isStroked) {
      final strokePaint = Paint()
        ..color = layerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * s
        ..strokeCap = layer.buttCap ? StrokeCap.butt : StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, strokePaint);
    }
  }

  void _paintGoogleMark(Canvas canvas, double s) {
    final rect = Rect.fromCircle(center: Offset(12 * s, 12 * s), radius: 7.4 * s);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.butt;
    arcPaint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 0.56, false, arcPaint);
    arcPaint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.44, false, arcPaint);
    arcPaint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.14, math.pi * 0.64, false, arcPaint);
    arcPaint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi * 0.04, math.pi * 0.34, false, arcPaint);
    canvas.drawLine(
      Offset(12 * s, 12 * s),
      Offset(19.5 * s, 12 * s),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = 3.1 * s
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant _KubaiGlyphPainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.color != color ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.duotone != duotone ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.wifiLevel != wifiLevel;
  }
}

/// Zero-dependency SVG path `d` parser for 24x24 Kubai Line vector geometry.
Path _parseSvgPath(String d, double s) {
  final path = Path();
  var i = 0;
  final n = d.length;
  var cx = 0.0;
  var cy = 0.0;
  var sx = 0.0;
  var sy = 0.0;
  var lastCtrlX = 0.0;
  var lastCtrlY = 0.0;
  var prevCmd = '';

  void skipSeparators() {
    while (i < n) {
      final code = d.codeUnitAt(i);
      if (code == 32 || code == 9 || code == 10 || code == 13 || code == 44) {
        i++;
      } else {
        break;
      }
    }
  }

  bool isLetter(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122);

  bool hasNumber() {
    skipSeparators();
    if (i >= n) return false;
    final c = d.codeUnitAt(i);
    return (c >= 48 && c <= 57) || c == 45 || c == 43 || c == 46;
  }

  double readNum() {
    skipSeparators();
    final start = i;
    if (i < n && (d[i] == '-' || d[i] == '+')) i++;
    var seenDot = false;
    while (i < n) {
      final c = d.codeUnitAt(i);
      if (c >= 48 && c <= 57) {
        i++;
      } else if (c == 46 && !seenDot) {
        seenDot = true;
        i++;
      } else {
        break;
      }
    }
    if (i < n && (d[i] == 'e' || d[i] == 'E')) {
      i++;
      if (i < n && (d[i] == '-' || d[i] == '+')) i++;
      while (i < n && d.codeUnitAt(i) >= 48 && d.codeUnitAt(i) <= 57) {
        i++;
      }
    }
    return double.parse(d.substring(start, i));
  }

  int readFlag() {
    skipSeparators();
    if (i >= n) return 0;
    final ch = d[i];
    if (ch == '0' || ch == '1') {
      i++;
      return ch == '1' ? 1 : 0;
    }
    return readNum().round();
  }

  var cmd = '';
  while (i < n) {
    skipSeparators();
    if (i >= n) break;
    if (isLetter(d.codeUnitAt(i))) {
      cmd = d[i];
      i++;
    } else if (cmd.isEmpty) {
      break;
    }

    switch (cmd) {
      case 'M':
      case 'm':
        final rel = cmd == 'm';
        var first = true;
        while (hasNumber()) {
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          if (first) {
            path.moveTo(x * s, y * s);
            sx = x;
            sy = y;
            first = false;
          } else {
            path.lineTo(x * s, y * s);
          }
          cx = x;
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'L':
      case 'l':
        final rel = cmd == 'l';
        while (hasNumber()) {
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          path.lineTo(x * s, y * s);
          cx = x;
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'H':
      case 'h':
        final rel = cmd == 'h';
        while (hasNumber()) {
          final x = readNum() + (rel ? cx : 0.0);
          path.lineTo(x * s, cy * s);
          cx = x;
        }
        prevCmd = cmd;
        break;
      case 'V':
      case 'v':
        final rel = cmd == 'v';
        while (hasNumber()) {
          final y = readNum() + (rel ? cy : 0.0);
          path.lineTo(cx * s, y * s);
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'C':
      case 'c':
        final rel = cmd == 'c';
        while (hasNumber()) {
          final x1 = readNum() + (rel ? cx : 0.0);
          final y1 = readNum() + (rel ? cy : 0.0);
          final x2 = readNum() + (rel ? cx : 0.0);
          final y2 = readNum() + (rel ? cy : 0.0);
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          path.cubicTo(x1 * s, y1 * s, x2 * s, y2 * s, x * s, y * s);
          lastCtrlX = x2;
          lastCtrlY = y2;
          cx = x;
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'S':
      case 's':
        final rel = cmd == 's';
        while (hasNumber()) {
          final isPrevCubic = prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's';
          final x1 = isPrevCubic ? 2 * cx - lastCtrlX : cx;
          final y1 = isPrevCubic ? 2 * cy - lastCtrlY : cy;
          final x2 = readNum() + (rel ? cx : 0.0);
          final y2 = readNum() + (rel ? cy : 0.0);
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          path.cubicTo(x1 * s, y1 * s, x2 * s, y2 * s, x * s, y * s);
          lastCtrlX = x2;
          lastCtrlY = y2;
          cx = x;
          cy = y;
          prevCmd = cmd;
        }
        break;
      case 'Q':
      case 'q':
        final rel = cmd == 'q';
        while (hasNumber()) {
          final x1 = readNum() + (rel ? cx : 0.0);
          final y1 = readNum() + (rel ? cy : 0.0);
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          path.quadraticBezierTo(x1 * s, y1 * s, x * s, y * s);
          lastCtrlX = x1;
          lastCtrlY = y1;
          cx = x;
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'T':
      case 't':
        final rel = cmd == 't';
        while (hasNumber()) {
          final isPrevQuad = prevCmd == 'Q' || prevCmd == 'q' || prevCmd == 'T' || prevCmd == 't';
          final x1 = isPrevQuad ? 2 * cx - lastCtrlX : cx;
          final y1 = isPrevQuad ? 2 * cy - lastCtrlY : cy;
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          path.quadraticBezierTo(x1 * s, y1 * s, x * s, y * s);
          lastCtrlX = x1;
          lastCtrlY = y1;
          cx = x;
          cy = y;
          prevCmd = cmd;
        }
        break;
      case 'A':
      case 'a':
        final rel = cmd == 'a';
        while (hasNumber()) {
          final rx = readNum().abs();
          final ry = readNum().abs();
          final rot = readNum();
          final largeArc = readFlag();
          final sweep = readFlag();
          final x = readNum() + (rel ? cx : 0.0);
          final y = readNum() + (rel ? cy : 0.0);
          if (rx == 0 || ry == 0) {
            path.lineTo(x * s, y * s);
          } else {
            path.arcToPoint(
              Offset(x * s, y * s),
              radius: Radius.elliptical(rx * s, ry * s),
              rotation: rot,
              largeArc: largeArc != 0,
              clockwise: sweep != 0,
            );
          }
          cx = x;
          cy = y;
        }
        prevCmd = cmd;
        break;
      case 'Z':
      case 'z':
        path.close();
        cx = sx;
        cy = sy;
        prevCmd = cmd;
        cmd = '';
        break;
      default:
        cmd = '';
        break;
    }
  }
  return path;
}
