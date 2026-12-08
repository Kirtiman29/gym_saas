import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/services/pedometer_service.dart';
import '../widgets/step_counter_ring.dart';
import '../widgets/consistency_cadence_bar.dart';
import '../widgets/hydration_card.dart';
import '../widgets/step_goal_bottom_sheet.dart';
import '../../workouts/data/bundled_programs.dart';
import '../../workouts/screens/active_workout_session_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  @override
  void initState() {
    super.initState();
    // Rule 2: Event-driven hardware sensor listener initialization after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        PedometerService.initialize();
      }
    });
  }

  @override
  void dispose() {
    // Keep PedometerService active 24/7 across tabs and background sessions
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            HiveService.dailyMetricsListenable,
            HiveService.runHistoryListenable,
            HiveService.workoutHistoryListenable,
          ]),
          builder: (context, _) {
            final metrics = HiveService.getTodayMetrics();
            final steps = (metrics['steps'] as num?)?.toInt() ?? 0;
            final distanceKm = (metrics['distance_km'] as num?)?.toDouble() ?? 0.0;
            final calories = (metrics['calories_kcal'] as num?)?.toInt() ?? 0;
            final waterMl = (metrics['water_ml'] as num?)?.toInt() ?? 0;
            final activeMinutes = HiveService.getTodayActiveMinutes();

            final profile = HiveService.getUserProfile();
            final userName = (profile['name'] as String?)?.split(' ').first ?? 'Alex';
            final stepGoal = HiveService.getStepGoal();

            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                // Top Header Row (Responsive & Overflow-Safe on all phone sizes)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Brand Logo (Scales down gracefully on ultra-compact viewports)
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'ONYXFIT',
                              style: AppTypography.headlineMd.copyWith(
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'TODAY',
                              style: AppTypography.headlineMd.copyWith(
                                letterSpacing: 1.0,
                                color: AppColors.gold,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Actions: Notifications & Profile
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(LucideIcons.bell, size: 18, color: AppColors.textSecondary),
                          onPressed: () {},
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.gold, width: 1.5),
                            color: AppColors.cardHigh,
                          ),
                          child: const Icon(LucideIcons.user, size: 15, color: AppColors.gold),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Greeting Module
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(LucideIcons.sunMedium, size: 16, color: AppColors.gold),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Good Morning, $userName',
                                  style: AppTypography.headlineLg,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ready for your daily peak?',
                            style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const AurumPill(
                      label: '14D STREAK',
                      icon: LucideIcons.flame,
                      style: PillStyle.gold,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Diagnostic & Sensor Status Banner (Shown only if permission denied or sensor missing)
                ValueListenableBuilder<String>(
                  valueListenable: PedometerService.sensorStatus,
                  builder: (context, status, _) {
                    if (status == 'permission_denied') {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: AurumCard(
                          padding: const EdgeInsets.all(14),
                          borderColor: AppColors.gold.withValues(alpha: 0.6),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.shieldAlert, color: AppColors.gold, size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Step Tracking Permission Required',
                                        style: AppTypography.labelMd.copyWith(color: AppColors.gold)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Grant "Physical Activity" permission in App Settings to track steps.',
                                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => openAppSettings(),
                                child: const Text('Allow', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      );
                    } else if (status == 'sensor_unavailable') {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: AurumCard(
                          padding: const EdgeInsets.all(14),
                          borderColor: AppColors.gold.withValues(alpha: 0.4),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.info, color: AppColors.gold, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Hardware Sensor Unavailable',
                                        style: AppTypography.labelMd.copyWith(color: AppColors.gold)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'This device has no step counter chip. You can add simulated steps.',
                                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                ),
                                onPressed: () => PedometerService.addSimulatedSteps(500),
                                child: const Text('+500', style: TextStyle(color: AppColors.gold, fontSize: 12)),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),

                // Hero Luminous Biometric Step Gauge
                StepCounterRing(
                  steps: steps,
                  goalSteps: stepGoal,
                  distanceKm: distanceKm,
                  caloriesKcal: calories,
                  activeMinutes: activeMinutes,
                  onTapEditGoal: () async {
                    final newGoal = await StepGoalBottomSheet.show(context, stepGoal);
                    if (newGoal != null && mounted) {
                      setState(() {});
                    }
                  },
                ),
                const SizedBox(height: 18),

                // Consistency Cadence 7-Day Habit Tracker
                const ConsistencyCadenceBar(),
                const SizedBox(height: 18),

                // Daily Hydration Card
                HydrationCard(currentMl: waterMl, goalMl: 3000),
                const SizedBox(height: 18),

                // Today's Focus Workout Card
                AurumCard(
                  borderColor: AppColors.borderGold,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const AurumPill(label: "TODAY'S FOCUS", style: PillStyle.gold),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: const [
                                  Icon(LucideIcons.clock, size: 13, color: AppColors.gold),
                                  SizedBox(width: 4),
                                  Text('45 MINS', style: TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text('Push Power & Core', style: AppTypography.headlineLg),
                      const SizedBox(height: 4),
                      Text(
                        '5 Exercises • Intermediate Intensity • 480 kcal burn',
                        style: AppTypography.bodySm,
                      ),
                      const SizedBox(height: 14),
                      const Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          AurumPill(label: 'Bench Press'),
                          AurumPill(label: 'Incline Dumbbell'),
                          AurumPill(label: 'Hanging Leg Raises'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AurumGoldButton(
                        label: 'Start Session',
                        icon: LucideIcons.arrowRight,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => ActiveWorkoutSessionScreen(
                                workoutDay: BundledPrograms.todayDefaultDay,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Recovery & Biometric Tiles Row (Sleep & Resting HR)
                Row(
                  children: [
                    Expanded(
                      child: AurumCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('SLEEP', style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                                Icon(LucideIcons.moon, size: 14, color: AppColors.emerald),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('7h 48m', style: AppTypography.metricMd),
                            const SizedBox(height: 4),
                            Text('• 92% Recovery', style: AppTypography.bodySm.copyWith(color: AppColors.emerald, fontSize: 11), overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AurumCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('RESTING HR', style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                                Icon(LucideIcons.heart, size: 14, color: AppColors.crimson),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('58 bpm', style: AppTypography.metricMd),
                            const SizedBox(height: 4),
                            Text('↘ Optimal Range', style: AppTypography.bodySm.copyWith(color: AppColors.emerald, fontSize: 11), overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
              ],
            );
          },
        ),
      ),
    );
  }
}
