import 'package:flutter/material.dart';

/// OnyxFit — Volt Graphite Minimalist Design Tokens
/// Based on onyxfit_volt_graphite_design_system.md
class AppColors {
  AppColors._();

  // Canvas & Surfaces
  static const Color canvas = Color(0xFF0B0D10); // Deep matte obsidian charcoal
  static const Color surface = Color(0xFF11141A); // Header & bottom navigation bar
  static const Color card = Color(0xFF14181F); // Primary card surface
  static const Color cardHigh = Color(0xFF1D222B); // Elevated interactive tile
  static const Color cardHighest = Color(0xFF262C36); // Highest tonal surface

  // Structural 1px Hairline Borders
  static const Color cardBorder = Color(0xFF262C36);
  static const Color outlineElevated = Color(0xFF2E3542);
  static const Color borderSubtle = Color(0xFF1B2028);
  static const Color borderGold = Color(0x4DC8FF00); // 30% Volt Lime outline

  // Primary - Electric Volt Lime (High-visibility CTAs, rings, routes & PRs)
  static const Color gold = Color(0xFFC8FF00);
  static const Color goldLight = Color(0xFFD9FF4D);
  static const Color goldDark = Color(0xFF7FA300);
  static const Color goldContainer = Color(0xFF161F00);

  // Secondary - Mint Emerald (Live GPS active state & completed sets)
  static const Color emerald = Color(0xFF34D399);
  static const Color emeraldBright = Color(0xFF34D399);
  static const Color emeraldContainer = Color(0xFF06281E);

  // Utility Accents
  static const Color cyanWater = Color(0xFF38BDF8); // Hydration & body sliders
  static const Color cyanContainer = Color(0xFF001E2C);
  static const Color crimson = Color(0xFFFF5C5C); // Map finish pin & warnings
  static const Color crimsonContainer = Color(0xFF2D0F12);

  // Typography Colors
  static const Color textPrimary = Color(0xFFF8FAFC); // Crisp off-white
  static const Color textSecondary = Color(0xFF94A3B8); // Cool slate
  static const Color textMuted = Color(0xFF64748B); // Muted hints
  static const Color textGold = Color(0xFFC8FF00);
  static const Color textEmerald = Color(0xFF34D399);
}
