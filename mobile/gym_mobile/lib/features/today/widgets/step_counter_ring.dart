import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';

/// Luminous Biometric Step Gauge matching Stitch AI aurum_fitness_today screen
/// Features neon mint glowing circular arc, central telemetry and sub-metrics pill.
class StepCounterRing extends StatelessWidget {
  final int steps;
  final int goalSteps;
  final double distanceKm;
  final int caloriesKcal;
  final int activeMinutes;
  final VoidCallback? onTapEditGoal;

  const StepCounterRing({
    super.key,
    required this.steps,
    this.goalSteps = 10000,
    required this.distanceKm,
    required this.caloriesKcal,
    this.activeMinutes = 42,
    this.onTapEditGoal,
  });

  @override
  Widget build(BuildContext context) {
    final double percentage = (steps / (goalSteps > 0 ? goalSteps : 10000)).clamp(0.0, 1.0);
    final int percentInt = (percentage * 100).toInt();

    return AurumCard(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        children: [
          if (onTapEditGoal != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'BIOMETRIC TELEMETRY',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        letterSpacing: 1.2,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: onTapEditGoal,
                    borderRadius: BorderRadius.circular(9999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.cardHigh,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4), width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.target, size: 12, color: AppColors.gold),
                          const SizedBox(width: 4),
                          Text(
                            'Target: ${(goalSteps / 1000).toStringAsFixed(goalSteps % 1000 == 0 ? 0 : 1)}k',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(LucideIcons.pencil, size: 10, color: AppColors.gold),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Ambient Radial Glow & Circular Arc
          SizedBox(
            width: 220,
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Ambient Radial Glow Backlight
                Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.15),
                        blurRadius: 40,
                        spreadRadius: 10,
                      ),
                      BoxShadow(
                        color: AppColors.gold.withValues(alpha: 0.08),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                ),

                // Custom Painter for Glowing Neon Arc
                CustomPaint(
                  size: const Size(200, 200),
                  painter: _StepRingPainter(
                    percentage: percentage,
                    trackColor: AppColors.cardHighest,
                    progressColor: AppColors.emerald,
                  ),
                ),

                // Center Telemetry Readout
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.footprints, size: 13, color: AppColors.emerald),
                        const SizedBox(width: 4),
                        Text(
                          'DAILY STEPS',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.textSecondary,
                            letterSpacing: 1.6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      steps.toString(),
                      style: AppTypography.headlineXl.copyWith(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.0,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'of ${goalSteps ~/ 1000}k steps',
                          style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: AppColors.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$percentInt%',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.emerald,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Sub-metrics Pill Readout: Distance, Calories, Active Mins (Responsive)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.cardHigh,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: AppColors.cardBorder, width: 0.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SubMetricItem(
                    icon: LucideIcons.ruler,
                    value: distanceKm.toStringAsFixed(1),
                    unit: 'km',
                  ),
                  Container(width: 1, height: 16, margin: const EdgeInsets.symmetric(horizontal: 14), color: AppColors.cardBorder),
                  _SubMetricItem(
                    icon: LucideIcons.flame,
                    value: caloriesKcal.toString(),
                    unit: 'kcal',
                  ),
                  Container(width: 1, height: 16, margin: const EdgeInsets.symmetric(horizontal: 14), color: AppColors.cardBorder),
                  _SubMetricItem(
                    icon: LucideIcons.timer,
                    value: activeMinutes.toString(),
                    unit: 'mins',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubMetricItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String unit;

  const _SubMetricItem({required this.icon, required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.emerald),
        const SizedBox(width: 5),
        Text(
          value,
          style: AppTypography.metricMd.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 3),
        Text(unit, style: AppTypography.bodySm.copyWith(fontSize: 11)),
      ],
    );
  }
}

class _StepRingPainter extends CustomPainter {
  final double percentage;
  final Color trackColor;
  final Color progressColor;

  _StepRingPainter({
    required this.percentage,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 24) / 2;

    // Track Paint
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (percentage <= 0) return;

    // Progress Arc Paint with Glow
    final sweepAngle = 2 * math.pi * percentage;
    const startAngle = -math.pi / 2; // Start from top 12 o'clock

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StepRingPainter oldDelegate) {
    return oldDelegate.percentage != percentage ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.trackColor != trackColor;
  }
}
