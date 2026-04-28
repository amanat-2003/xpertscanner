import 'package:flutter/material.dart';

/// Brand palette. Single source of truth — never use raw `Color(0x...)` in views.
class AppColors {
  AppColors._();

  static const Color brandSeed = Color(0xFF2E5BFF);

  // Light surfaces
  static const Color lightBackground = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFEEF1F6);

  // Dark surfaces
  static const Color darkBackground = Color(0xFF101113);
  static const Color darkSurface = Color(0xFF181A1F);
  static const Color darkSurfaceMuted = Color(0xFF20232A);

  // Semantic
  static const Color success = Color(0xFF1FAE6A);
  static const Color warning = Color(0xFFE8A317);
  static const Color danger = Color(0xFFE5484D);

  // Feature card accents
  static const Color free = Color(0xFF1FAE6A);
  static const Color paid = Color(0xFF8B5CF6);
  static const Color comingSoon = Color(0xFF8E97A6);
}
