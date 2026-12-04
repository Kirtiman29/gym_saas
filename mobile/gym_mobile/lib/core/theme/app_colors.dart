import 'package:flutter/material.dart';

/// Obsidian Aurum Design Tokens based on stitch_luxury_mobile_design_system/DESIGN.md
class AppColors {
  AppColors._();

  // Canvas & Backgrounds
  static const Color canvas = Color(0xFF0D0F0E); // Deep matte obsidian
  static const Color surface = Color(0xFF141715); // Secondary recessed base
  static const Color card = Color(0xFF1A1E1C); // Glassmorphic card surface
  static const Color cardHigh = Color(0xFF282A29); // Elevated card element
  static const Color cardHighest = Color(0xFF333534); // Highest surface element

  // Structural 1px Borders
  static const Color cardBorder = Color(0xFF2A312D);
  static const Color borderSubtle = Color(0xFF1F2421);
  static const Color borderGold = Color(0x66D4AF37); // Subtle gold edge

  // Primary - Aurum Champagne Gold (High-value CTAs & badges)
  static const Color gold = Color(0xFFD4AF37);
  static const Color goldLight = Color(0xFFF2CA50);
  static const Color goldDark = Color(0xFF554300);
  static const Color goldContainer = Color(0x26D4AF37); // 15% opacity gold wash

  // Secondary - Neon Mint Emerald (Biometrics, Steps & Uptrends)
  static const Color emerald = Color(0xFF34D399);
  static const Color emeraldBright = Color(0xFF45DFA4);
  static const Color emeraldContainer = Color(0x2634D399); // 15% opacity emerald wash

  // Utility Accents
  static const Color cyanWater = Color(0xFF38BDF8); // Water hydration
  static const Color cyanContainer = Color(0x2638BDF8);
  static const Color crimson = Color(0xFFFF5C5C); // Warning & Injury alert
  static const Color crimsonContainer = Color(0x26FF5C5C);

  // Typography Colors
  static const Color textPrimary = Color(0xFFF0EDE4); // High-contrast Ivory
  static const Color textSecondary = Color(0xFF94A3B8); // Slate muted copy
  static const Color textMuted = Color(0xFF64748B); // Low priority hints
  static const Color textGold = Color(0xFFF2CA50);
  static const Color textEmerald = Color(0xFF45DFA4);
}
