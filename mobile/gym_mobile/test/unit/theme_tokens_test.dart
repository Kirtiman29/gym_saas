import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/theme/app_colors.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/core/theme/app_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Obsidian Aurum Theme Tokens Unit Tests', () {
    test('AppColors matches Stitch AI DESIGN.md specification exactly', () {
      expect(AppColors.canvas, const Color(0xFF0D0F0E));
      expect(AppColors.card, const Color(0xFF1A1E1C));
      expect(AppColors.cardBorder, const Color(0xFF2A312D));
      expect(AppColors.gold, const Color(0xFFD4AF37));
      expect(AppColors.emerald, const Color(0xFF34D399));
      expect(AppColors.cyanWater, const Color(0xFF38BDF8));
      expect(AppColors.textPrimary, const Color(0xFFF0EDE4));
      expect(AppColors.textSecondary, const Color(0xFF94A3B8));
    });

    test('AppTypography loads Sora, Plus Jakarta Sans, and Space Grotesk fonts', () {
      expect(AppTypography.headlineXl.fontFamily, contains('Sora'));
      expect(AppTypography.bodyMd.fontFamily, contains('PlusJakartaSans'));
      expect(AppTypography.metricHero.fontFamily, contains('SpaceGrotesk'));
    });

    test('AppTheme creates a valid dark Material 3 theme', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppColors.canvas);
      expect(theme.colorScheme.primary, AppColors.gold);
      expect(theme.colorScheme.secondary, AppColors.emerald);
    });
  });
}
