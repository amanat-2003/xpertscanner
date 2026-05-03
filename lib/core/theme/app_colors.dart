import 'package:flutter/material.dart';

/// App color palette — single source of truth for light and dark themes.
class AppColors {
  AppColors._();

  // ── Primary ──
  static const Color primary = Color(0xFF1A73E8);
  static const Color primaryLight = Color(0xFF4DA3FF);
  static const Color primaryDark = Color(0xFF0D47A1);

  // ── Accent / Secondary ──
  static const Color secondary = Color(0xFF00BFA5);

  // ── Light Mode Surfaces ──
  static const Color background = Color(0xFFF8F9FA);
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF1F3F4);
  static const Color card = Colors.white;

  // ── Light Mode Text ──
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

  // ── Dark Mode Surfaces ──
  static const Color darkBackground = Color(0xFF0A0A0F);
  static const Color darkSurface = Color(0xFF13131A);
  static const Color darkSurfaceVar = Color(0xFF1E1E2A);
  static const Color darkCard = Color(0xFF1A1A24);

  // ── Dark Mode Text ──
  static const Color darkTextPrimary = Color(0xFFF0F0F5);
  static const Color darkTextSecondary = Color(0xFF9090A8);
  static const Color darkTextHint = Color(0xFF5A5A72);
  static const Color darkDivider = Color(0xFF2A2A38);

  // ── Accent (brighter for dark bg legibility) ──
  static const Color accentBlue = Color(0xFF4B8EFF);
  static const Color accentGlow = Color(0x334B8EFF);

  // ── Glassmorphism tints ──
  static const Color glassLight = Color.fromARGB(231, 255, 255, 255);       // white/90% — readable in light mode
  static const Color glassDark = Color(0x1AFFFFFF);        // white/10%
  static const Color glassBorderLight = Color(0x1A000000); // black/10% border for light mode
  static const Color glassBorderDark = Color(0x1AFFFFFF);
}
