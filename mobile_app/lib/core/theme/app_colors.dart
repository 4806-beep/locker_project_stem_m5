import 'package:flutter/material.dart';

/// Formal White-Green-Black palette with WCAG 2.2 AA (>= 4.5:1) colorblind-safe tokens.
/// - 70% White / Off-White surfaces (#FFFFFF / #F7F9F8)
/// - 20% Charcoal Black typography & primary Kubai icon strokes (#111827)
/// - 10% Formal Emerald Green primary CTAs & Kubai accent strokes (#0F7A4A)
class AppColors {
  AppColors._();

  // Brand Primary — Formal Emerald Green (5.38:1 with white)
  static const Color brand = Color(0xFF0F7A4A);
  static const Color brandPressed = Color(0xFF0A5C36);
  static const Color brandSoft = Color(0xFFECFDF3);
  static const Color brandBorder = Color(0xFFB7E4CE);

  // Neutral Surfaces & Hairline Borders
  static const Color canvas = Color(0xFFF7F9F8);
  static const Color card = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF2F5F3);
  static const Color border = Color(0xFFE3EAE6);
  static const Color divider = Color(0xFFEDF2EF);

  // Charcoal Black Ink Hierarchy
  static const Color ink = Color(0xFF111827);
  static const Color inkMuted = Color(0xFF374151);
  static const Color inkSubtle = Color(0xFF52606D);

  // Locked / Secure (Formal Charcoal Black framing)
  static const Color lockedPrimary = Color(0xFF111827);
  static const Color lockedSurface = Color(0xFFF2F4F3);
  static const Color lockedBorder = Color(0xFFD1D9D5);
  static const Color lockedInk = Color(0xFF111827);

  // Open / Ready / Online (Formal Emerald Green)
  static const Color openPrimary = Color(0xFF0F7A4A);
  static const Color openSurface = Color(0xFFECFDF3);
  static const Color openBorder = Color(0xFFA7E8C8);
  static const Color openInk = Color(0xFF084C2E);

  // Unlocked Waiting Open / PIN Countdown (Warm Amber)
  static const Color waitPrimary = Color(0xFFB45309);
  static const Color waitSurface = Color(0xFFFFFBEB);
  static const Color waitBorder = Color(0xFFFCD34D);
  static const Color waitInk = Color(0xFF78350F);

  // Tamper / Lockout / Emergency Stop (High-Contrast Crimson)
  static const Color alertPrimary = Color(0xFFB91C1C);
  static const Color alertSurface = Color(0xFFFEF2F2);
  static const Color alertBorder = Color(0xFFFECACA);
  static const Color alertInk = Color(0xFF7F1D1D);
}
