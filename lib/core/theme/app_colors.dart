import 'package:flutter/material.dart';

/// App color palette — single source of truth.
class AppColors {
  AppColors._();

  // ── Primary ──
  static const Color primary = Color(0xFF1A73E8);
  static const Color primaryLight = Color(0xFF4DA3FF);
  static const Color primaryDark = Color(0xFF0D47A1);

  // ── Accent / Secondary ──
  static const Color secondary = Color(0xFF00BFA5);

  // ── Surfaces ──
  static const Color background = Color(0xFFF8F9FA);
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF1F3F4);
  static const Color card = Colors.white;

  // ── Text ──
  static const Color textPrimary = Color(0xFF202124);
  static const Color textSecondary = Color(0xFF5F6368);
  static const Color textHint = Color(0xFF9AA0A6);

  // ── Status ──
  static const Color error = Color(0xFFD93025);
  static const Color success = Color(0xFF34A853);
  static const Color warning = Color(0xFFFBBC04);

  // ── Misc ──
  static const Color divider = Color(0xFFDADCE0);
  static const Color shadow = Color(0x1A000000);
  static const Color premiumBadge = Color(0xFFFF9800);
  static const Color freeBadge = Color(0xFF34A853);
}
