import 'package:flutter/material.dart';

/// Approved Checkin corporate palette. Presentation code must use these
/// semantic names instead of repeating hexadecimal values.
abstract final class AppColors {
  static const primary = Color(0xFF0B478F);
  static const navy = Color(0xFF07366F);
  static const gold = Color(0xFFF5A800);
  static const goldDark = Color(0xFFD99000);

  static const background = Color(0xFFF6F8FB);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF1D2B3A);
  static const textSecondary = Color(0xFF667085);
  static const border = Color(0xFFE4E9F0);
  static const inputBorder = Color(0xFFD9E1EA);
  static const disabled = Color(0xFF98A2B3);

  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);
  static const info = Color(0xFF3B82F6);

  // Accessible foreground variants for normal-sized semantic text on light
  // surfaces. The base status colors remain available for fills and icons.
  static const successText = Color(0xFF166534);
  static const warningText = Color(0xFF92400E);
  static const dangerText = Color(0xFF991B1B);
  static const infoText = Color(0xFF1D4ED8);

  static Color semanticText(Color color) {
    if (color == success) return successText;
    if (color == warning) return warningText;
    if (color == danger) return dangerText;
    if (color == info) return infoText;
    return color;
  }

  static const primarySoft = Color(0xFFE8F0FA);
  static const goldSoft = Color(0xFFFFF3D6);
  static const successSoft = Color(0xFFDCFCE7);
  static const warningSoft = Color(0xFFFEF3C7);
  static const dangerSoft = Color(0xFFFEE2E2);
}
