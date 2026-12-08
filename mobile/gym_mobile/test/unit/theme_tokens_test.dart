import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/theme/app_colors.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/core/theme/app_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('OnyxFit Volt Graphite Theme Tokens Unit Tests', () {
    test('AppColors matches onyxfit_volt_graphite_design_system.md tokens', () {
      expect(AppColors.canvas, const Color(0xFF0B0D10));
      expect(AppColors.surface, const Color(0xFF11141A));
      expect(AppColors.card, const Color(0xFF14181F));
      expect(AppColors.cardBorder, const Color(0xFF262C36));
      expect(AppColors.gold, const Color(0xFFC8FF00));
      expect(AppColors.emerald, const Color(0xFF34D399));
      expect(AppColors.cyanWater, const Color(0xFF38BDF8));
      expect(AppColors.crimson, const Color(0xFFFF5C5C));
      expect(AppColors.textPrimary, const Color(0xFFF8FAFC));
      expect(AppColors.textSecondary, const Color(0xFF94A3B8));
    });

    test('AppTypography loads Plus Jakarta Sans and Inter fonts', () {
      expect(AppTypography.headlineXl.fontFamily, contains('PlusJakartaSans'));
      expect(AppTypography.bodyMd.fontFamily, contains('Inter'));
      expect(AppTypography.metricHero.fontFamily, contains('PlusJakartaSans'));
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
