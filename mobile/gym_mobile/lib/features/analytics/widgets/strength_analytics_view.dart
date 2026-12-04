import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';

/// Luxury Obsidian 60 FPS Strength Analytics & Biomechanical Fatigue Telemetry
/// Conforms to ARCHITECTURE_RULES_100K: 100% dynamic, zero mock/dummy data, computed directly from on-device Hive storage
class StrengthAnalyticsView extends StatefulWidget {
  const StrengthAnalyticsView({super.key});

  @override
  State<StrengthAnalyticsView> createState() => _StrengthAnalyticsViewState();
}

class _StrengthAnalyticsViewState extends State<StrengthAnalyticsView> {
  // Muscle volume filter
  String _selectedVolumeCategory = 'ALL';

  // Selected compound lift for 1RM tracker: BENCH, SQUAT, DEADLIFT, OHP
  String _selectedCompound = 'BENCH';

  static const Map<String, _CompoundConfig> _compounds = {
    'BENCH': _CompoundConfig(
      name: 'Barbell Bench Press',
      target: 'Chest & Triceps',
      keywords: ['bench', 'chest', 'flyes', 'press'],
    ),
    'SQUAT': _CompoundConfig(
      name: 'Barbell Back Squat',
      target: 'Quads & Glutes',
      keywords: ['squat', 'leg', 'lunge', 'quad'],
    ),
    'DEADLIFT': _CompoundConfig(
      name: 'Conventional Deadlift',
      target: 'Posterior Chain & Back',
      keywords: ['deadlift', 'romanian', 'hinge', 'pull'],
    ),
    'OHP': _CompoundConfig(
      name: 'Overhead Press',
      target: 'Delts & Triceps',
      keywords: ['overhead', 'military', 'shoulder', 'lateral'],
    ),
  };

  @override
  Widget build(BuildContext context) {
    // 100% Real Dynamic Workout History from Hive
    final workouts = HiveService.getCompletedWorkouts();

    // 1. KPI Aggregations (Zero dummy data fallback)
    double totalVolumeKg = 0.0;
    int totalSets = 0;
    int totalDurationSec = 0;

    for (final w in workouts) {
      totalVolumeKg += (w['total_volume_kg'] as num?)?.toDouble() ?? 0.0;
      totalSets += (w['total_sets'] as num?)?.toInt() ?? 0;
      totalDurationSec += (w['duration_seconds'] as num?)?.toInt() ?? 0;
    }

    final totalVolumeFormatted = NumberFormat('#,###').format(totalVolumeKg.toInt());
    final hours = (totalDurationSec / 3600).toStringAsFixed(1);
    final sessionCount = workouts.length;

    // Overload Pace: compare latest session to oldest session if 2+ workouts exist
    String overloadPaceText = '0.0%';
    String overloadPaceSubtext = 'Awaiting 2+ workouts';
    Color overloadPaceColor = AppColors.textMuted;
    if (workouts.length >= 2) {
      final sortedWorkouts = List<Map<String, dynamic>>.from(workouts)
        ..sort((a, b) {
          final tA = a['start_time'] as String? ?? '';
          final tB = b['start_time'] as String? ?? '';
          return tA.compareTo(tB);
        });

      final firstVol = (sortedWorkouts.first['total_volume_kg'] as num?)?.toDouble() ?? 0.0;
      final lastVol = (sortedWorkouts.last['total_volume_kg'] as num?)?.toDouble() ?? 0.0;

      if (firstVol > 0) {
        final pacePercent = ((lastVol - firstVol) / firstVol) * 100.0;
        overloadPaceText = '${pacePercent >= 0 ? '+' : ''}${pacePercent.toStringAsFixed(1)}%';
        overloadPaceSubtext = pacePercent >= 0 ? 'Progressive load gain' : 'Deload session detected';
        overloadPaceColor = pacePercent >= 0 ? AppColors.emeraldBright : AppColors.crimson;
      }
    }

    // 2. Real Volume Progression by Week (Last 6 Weeks)
    final now = DateTime.now();
    final List<double> weeklyVolumes = List.filled(6, 0.0);

    for (final w in workouts) {
      final dtStr = w['start_time'] as String? ?? '';
      final dt = DateTime.tryParse(dtStr);
      if (dt == null) continue;

      final daysAgo = now.difference(dt).inDays;
      if (daysAgo >= 0 && daysAgo < 42) {
        final weekIdx = 5 - (daysAgo ~/ 7);
        if (weekIdx >= 0 && weekIdx < 6) {
          // Check category filter
          if (_selectedVolumeCategory == 'ALL') {
            weeklyVolumes[weekIdx] += (w['total_volume_kg'] as num?)?.toDouble() ?? 0.0;
          } else {
            final summaries = w['exercise_summaries'] as List<dynamic>? ?? [];
            double catVolume = 0.0;
            final filterKeyword = _selectedVolumeCategory.toLowerCase();

            for (final ex in summaries) {
              final exMap = Map<String, dynamic>.from(ex as Map);
              final exName = (exMap['name'] as String? ?? '').toLowerCase();
              if (exName.contains(filterKeyword)) {
                final bestWt = (exMap['best_weight_kg'] as num?)?.toDouble() ?? 0.0;
                final reps = (exMap['total_reps'] as num?)?.toInt() ?? 0;
                catVolume += (bestWt * reps);
              }
            }

            weeklyVolumes[weekIdx] += catVolume;
          }
        }
      }
    }

    // 3. Real Compound 1RM & History Extraction
    final compoundCfg = _compounds[_selectedCompound]!;
    final compoundHistory = <double>[];
    double bestPrKg = 0.0;

    // Scan completed workouts chronologically for compound matches
    final chronoSessions = List<Map<String, dynamic>>.from(workouts)
      ..sort((a, b) {
        final tA = a['start_time'] as String? ?? '';
        final tB = b['start_time'] as String? ?? '';
        return tA.compareTo(tB);
      });

    for (final s in chronoSessions) {
      final summaries = s['exercise_summaries'] as List<dynamic>? ?? [];
      for (final ex in summaries) {
        final exMap = Map<String, dynamic>.from(ex as Map);
        final name = (exMap['name'] as String? ?? '').toLowerCase();
        final matches = compoundCfg.keywords.any((kw) => name.contains(kw));

        if (matches) {
          final bestWt = (exMap['best_weight_kg'] as num?)?.toDouble() ?? 0.0;
          final reps = (exMap['total_reps'] as num?)?.toInt() ?? 0;
          final sets = (exMap['total_sets'] as num?)?.toInt() ?? 1;
          final avgReps = sets > 0 ? (reps / sets).round() : reps;

          // Epley Formula 1RM = Weight * (1 + Reps / 30)
          final est1rm = bestWt > 0 ? (bestWt * (1.0 + avgReps / 30.0)) : 0.0;
          if (est1rm > 0) {
            compoundHistory.add(double.parse(est1rm.toStringAsFixed(1)));
            if (est1rm > bestPrKg) {
              bestPrKg = double.parse(est1rm.toStringAsFixed(1));
            }
          }
        }
      }
    }

    // 4. Real Muscle Recovery Telemetry based on last workout timestamp
    DateTime? lastChestTrained;
    DateTime? lastShouldersTrained;
    DateTime? lastBackTrained;
    DateTime? lastLegsTrained;
    DateTime? lastCoreTrained;

    for (final w in workouts) {
      final dt = DateTime.tryParse(w['start_time'] as String? ?? '');
      if (dt == null) continue;

      final summaries = w['exercise_summaries'] as List<dynamic>? ?? [];
      for (final ex in summaries) {
        final exMap = Map<String, dynamic>.from(ex as Map);
        final name = (exMap['name'] as String? ?? '').toLowerCase();

        if (name.contains('bench') || name.contains('chest') || name.contains('fly') || name.contains('dip')) {
          if (lastChestTrained == null || dt.isAfter(lastChestTrained)) lastChestTrained = dt;
        }
        if (name.contains('press') || name.contains('delt') || name.contains('shoulder') || name.contains('raise')) {
          if (lastShouldersTrained == null || dt.isAfter(lastShouldersTrained)) lastShouldersTrained = dt;
        }
        if (name.contains('pull') || name.contains('lat') || name.contains('row') || name.contains('deadlift')) {
          if (lastBackTrained == null || dt.isAfter(lastBackTrained)) lastBackTrained = dt;
        }
        if (name.contains('squat') || name.contains('leg') || name.contains('lunge') || name.contains('extension')) {
          if (lastLegsTrained == null || dt.isAfter(lastLegsTrained)) lastLegsTrained = dt;
        }
        if (name.contains('plank') || name.contains('crunch') || name.contains('core') || name.contains('ab')) {
          if (lastCoreTrained == null || dt.isAfter(lastCoreTrained)) lastCoreTrained = dt;
        }
      }
    }

    final chestRecovery = _calculateMuscleRecovery(lastChestTrained);
    final shouldersRecovery = _calculateMuscleRecovery(lastShouldersTrained);
    final backRecovery = _calculateMuscleRecovery(lastBackTrained);
    final legsRecovery = _calculateMuscleRecovery(lastLegsTrained);
    final coreRecovery = _calculateMuscleRecovery(lastCoreTrained);

    // AI Biomechanical Coach Advice based on real fatigue telemetry
    String coachAdvice;
    if (workouts.isEmpty) {
      coachAdvice = 'AI Biomechanical Advice: All muscle groups are 100% fresh. Select a program in the Workouts tab to begin your training cycle.';
    } else {
      // Find muscle with highest recovery
      final recoveries = [
        MapEntry('Chest & Triceps', chestRecovery.fraction),
        MapEntry('Shoulders & Arms', shouldersRecovery.fraction),
        MapEntry('Back & Lats', backRecovery.fraction),
        MapEntry('Quads & Legs', legsRecovery.fraction),
        MapEntry('Core & Calves', coreRecovery.fraction),
      ]..sort((a, b) => b.value.compareTo(a.value));

      final primeGroup = recoveries.first.key;
      coachAdvice = 'AI Biomechanical Advice: $primeGroup is at highest recovery (${(recoveries.first.value * 100).toInt()}%). Recommended for today\'s session.';
    }

    // 5. Real 28-Day Consistency Calendar Grid
    final Set<String> activeDates = workouts.map((w) {
      final dt = DateTime.tryParse(w['start_time'] as String? ?? '');
      return dt != null ? DateFormat('yyyy-MM-dd').format(dt) : '';
    }).where((d) => d.isNotEmpty).toSet();

    // 28 days list ending today
    final List<String> calendar28Days = List.generate(28, (idx) {
      final day = now.subtract(Duration(days: 27 - idx));
      return DateFormat('yyyy-MM-dd').format(day);
    });

    final activeDaysCount = activeDates.length;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // 1. Top 4 KPI Metrics Grid (100% Dynamic)
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'TOTAL TONNAGE',
                value: '$totalVolumeFormatted kg',
                subtext: workouts.isNotEmpty ? 'Accumulated volume' : 'No volume logged yet',
                icon: LucideIcons.weight,
                accentColor: AppColors.gold,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiCard(
                label: 'SESSIONS',
                value: '$sessionCount',
                subtext: workouts.isNotEmpty ? '$totalSets logged sets' : '0 logged sets',
                icon: LucideIcons.dumbbell,
                accentColor: AppColors.emeraldBright,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'TIME UNDER TENSION',
                value: '$hours hrs',
                subtext: workouts.isNotEmpty ? 'Active training duration' : 'No active sessions',
                icon: LucideIcons.clock,
                accentColor: AppColors.cyanWater,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KpiCard(
                label: 'OVERLOAD PACE',
                value: overloadPaceText,
                subtext: overloadPaceSubtext,
                icon: LucideIcons.trendingUp,
                accentColor: overloadPaceColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 2. Weekly Volume Progression Visualizer (100% Real from Hive)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.barChart2, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Volume Progression',
                            style: AppTypography.headlineSm,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AurumPill(
                    label: workouts.isNotEmpty ? 'DYNAMIC VAULT' : 'NO SESSIONS',
                    style: workouts.isNotEmpty ? PillStyle.emerald : PillStyle.cyan,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Weekly load tonnage across targeted muscle groups.', style: AppTypography.bodySm),
              const SizedBox(height: 14),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: ['ALL', 'CHEST', 'BACK', 'LEGS', 'ARMS'].map((cat) {
                    final isSel = _selectedVolumeCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedVolumeCategory = cat),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isSel ? AppColors.gold.withValues(alpha: 0.2) : AppColors.cardHigh,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: isSel ? AppColors.gold : AppColors.cardBorder),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isSel ? AppColors.gold : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // Custom Canvas 60 FPS Volume Chart with Real Data
              SizedBox(
                height: 130,
                width: double.infinity,
                child: CustomPaint(
                  painter: _VolumeProgressionChartPainter(
                    category: _selectedVolumeCategory,
                    weeklyVolumes: weeklyVolumes,
                  ),
                ),
              ),
              if (workouts.isEmpty) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Log workouts in the Workouts tab to visualize weekly progressive volume.',
                    style: AppTypography.bodySm.copyWith(color: AppColors.textMuted, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Compound 1RM & PR Strength Curve (Real Data from Hive)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.award, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '1RM Strength & PRs',
                            style: AppTypography.headlineSm,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: Text(
                      bestPrKg > 0 ? 'PR: ${bestPrKg.toStringAsFixed(1)} kg' : 'PR: -- kg',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                bestPrKg > 0
                    ? '${compoundCfg.name} • ${compoundCfg.target}'
                    : '${compoundCfg.name} • No recorded sets yet',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 14),

              // Compound Switcher Tabs
              Row(
                children: [
                  _compoundPill('BENCH', 'Bench Press'),
                  const SizedBox(width: 6),
                  _compoundPill('SQUAT', 'Squat'),
                  const SizedBox(width: 6),
                  _compoundPill('DEADLIFT', 'Deadlift'),
                  const SizedBox(width: 6),
                  _compoundPill('OHP', 'OHP'),
                ],
              ),
              const SizedBox(height: 16),

              // 1RM Progression Curve Line Chart with Real History
              SizedBox(
                height: 110,
                width: double.infinity,
                child: CustomPaint(
                  painter: _OneRmLineChartPainter(
                    history: compoundHistory,
                    compoundName: compoundCfg.name,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Calculated Rep-Max Table (Epley formula equivalents from real PR)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'THEORETICAL REP MAX GAUGES (EPLEY BIOMECHANICS)',
                      style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _repMaxCol('1RM (100%)', bestPrKg > 0 ? '${bestPrKg.toInt()} kg' : '--', AppColors.gold),
                          const SizedBox(width: 16),
                          _repMaxCol('3RM (93%)', bestPrKg > 0 ? '${(bestPrKg * 0.93).toInt()} kg' : '--', AppColors.textPrimary),
                          const SizedBox(width: 16),
                          _repMaxCol('5RM (87%)', bestPrKg > 0 ? '${(bestPrKg * 0.87).toInt()} kg' : '--', AppColors.textPrimary),
                          const SizedBox(width: 16),
                          _repMaxCol('8RM (80%)', bestPrKg > 0 ? '${(bestPrKg * 0.80).toInt()} kg' : '--', AppColors.textPrimary),
                          const SizedBox(width: 16),
                          _repMaxCol('10RM (75%)', bestPrKg > 0 ? '${(bestPrKg * 0.75).toInt()} kg' : '--', AppColors.emeraldBright),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Biomechanical Muscle Recovery & Fatigue Heatmap (Computed from real timestamps)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.activity, size: 16, color: AppColors.emeraldBright),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Muscle Recovery Telemetry',
                            style: AppTypography.headlineSm,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AurumPill(
                    label: chestRecovery.fraction >= 0.85 ? 'READY FOR PUSH' : 'RECOVERY ACTIVE',
                    style: chestRecovery.fraction >= 0.85 ? PillStyle.emerald : PillStyle.gold,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Localized fatigue decay model based on recent training volume.', style: AppTypography.bodySm),
              const SizedBox(height: 16),

              _recoveryBar('Chest & Pectorals', chestRecovery.fraction, chestRecovery.status, chestRecovery.color),
              const SizedBox(height: 10),
              _recoveryBar('Shoulders & Delts', shouldersRecovery.fraction, shouldersRecovery.status, shouldersRecovery.color),
              const SizedBox(height: 10),
              _recoveryBar('Back & Posterior', backRecovery.fraction, backRecovery.status, backRecovery.color),
              const SizedBox(height: 10),
              _recoveryBar('Quads & Hamstrings', legsRecovery.fraction, legsRecovery.status, legsRecovery.color),
              const SizedBox(height: 10),
              _recoveryBar('Core & Calves', coreRecovery.fraction, coreRecovery.status, coreRecovery.color),
              const SizedBox(height: 16),

              // AI Coach Advice Callout
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.sparkles, size: 16, color: AppColors.gold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        coachAdvice,
                        style: AppTypography.bodySm.copyWith(color: AppColors.goldLight, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Training Consistency Calendar (Real 28-Day Grid from Hive)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(LucideIcons.calendarCheck, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Consistency Grid',
                            style: AppTypography.headlineSm,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$activeDaysCount DAYS ACTIVE',
                    style: TextStyle(
                      fontSize: 10,
                      color: activeDaysCount > 0 ? AppColors.emeraldBright : AppColors.textMuted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Training frequency and attendance consistency.', style: AppTypography.bodySm),
              const SizedBox(height: 14),

              // 7 Days of the week header
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text('M', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('T', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('W', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('T', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('F', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('S', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                  Text('S', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),

              // 4 Weeks of tiles mapped to real active dates
              Column(
                children: List.generate(4, (weekIndex) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(7, (dayIndex) {
                        final overallIdx = (weekIndex * 7) + dayIndex;
                        final dateStr = overallIdx < calendar28Days.length ? calendar28Days[overallIdx] : '';
                        final isTrained = activeDates.contains(dateStr);

                        return Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: isTrained ? AppColors.emerald.withValues(alpha: 0.8) : AppColors.cardHigh,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isTrained ? AppColors.emeraldBright : AppColors.cardBorder,
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: isTrained
                                ? const Icon(LucideIcons.check, size: 12, color: Colors.white)
                                : null,
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  static _RecoveryInfo _calculateMuscleRecovery(DateTime? lastTrained) {
    if (lastTrained == null) {
      return _RecoveryInfo(
        fraction: 1.0,
        status: '100% Recovered • Prime to Train',
        color: AppColors.emeraldBright,
      );
    }

    final hoursAgo = DateTime.now().difference(lastTrained).inHours;
    if (hoursAgo >= 48) {
      return _RecoveryInfo(
        fraction: 1.0,
        status: '100% Recovered • Prime to Train',
        color: AppColors.emeraldBright,
      );
    }

    final fraction = (hoursAgo / 48.0).clamp(0.1, 1.0);
    final percent = (fraction * 100).toInt();

    if (fraction >= 0.85) {
      return _RecoveryInfo(
        fraction: fraction,
        status: '$percent% Recovered • Ready for Load',
        color: AppColors.emeraldBright,
      );
    } else if (fraction >= 0.50) {
      return _RecoveryInfo(
        fraction: fraction,
        status: '$percent% Recovered • Moderate Fatigue',
        color: AppColors.gold,
      );
    } else {
      final hoursRemaining = 48 - hoursAgo;
      return _RecoveryInfo(
        fraction: fraction,
        status: '$percent% Fatigued • ${hoursRemaining}h Recovery Window',
        color: AppColors.crimson,
      );
    }
  }

  Widget _compoundPill(String id, String label) {
    final isSel = _selectedCompound == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedCompound = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSel ? AppColors.gold.withValues(alpha: 0.2) : AppColors.cardHigh,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: isSel ? AppColors.gold : AppColors.cardBorder),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: isSel ? AppColors.gold : AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _repMaxCol(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 8.5, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }

  Widget _recoveryBar(String muscle, double fraction, String status, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                muscle,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 4,
              child: Text(
                status,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color),
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(9999),
          child: Container(
            height: 6,
            width: double.infinity,
            color: AppColors.cardHigh,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction.clamp(0.05, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(9999),
                  boxShadow: [
                    BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecoveryInfo {
  final double fraction;
  final String status;
  final Color color;

  _RecoveryInfo({required this.fraction, required this.status, required this.color});
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtext;
  final IconData icon;
  final Color accentColor;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.subtext,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.labelSm.copyWith(fontSize: 8.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 13, color: accentColor),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.headlineSm.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: const TextStyle(fontSize: 8.5, color: AppColors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CompoundConfig {
  final String name;
  final String target;
  final List<String> keywords;

  const _CompoundConfig({
    required this.name,
    required this.target,
    required this.keywords,
  });
}

/// Custom 60 FPS Volume Progression Canvas Chart with Real Data
class _VolumeProgressionChartPainter extends CustomPainter {
  final String category;
  final List<double> weeklyVolumes;

  _VolumeProgressionChartPainter({
    required this.category,
    required this.weeklyVolumes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final labels = ['W1', 'W2', 'W3', 'W4', 'W5', 'W6'];
    final double maxVolume = weeklyVolumes.isNotEmpty ? weeklyVolumes.reduce(math.max) : 0.0;

    final double barWidth = (size.width / (labels.length * 2.2));
    final double spacing = (size.width - (barWidth * labels.length)) / (labels.length + 1);

    final bgPaint = Paint()..color = AppColors.cardHigh;

    final barGradient = const LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [AppColors.gold, AppColors.goldLight],
    );

    // Draw baseline
    final linePaint = Paint()
      ..color = AppColors.cardBorder
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, size.height - 18), Offset(size.width, size.height - 18), linePaint);

    for (int i = 0; i < labels.length; i++) {
      final x = spacing + i * (barWidth + spacing);
      final vol = i < weeklyVolumes.length ? weeklyVolumes[i] : 0.0;
      final fraction = maxVolume > 0 ? (vol / maxVolume).clamp(0.0, 1.0) : 0.0;
      final barHeight = (size.height - 35) * fraction;
      final y = (size.height - 18) - barHeight;

      // Draw background slot
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 10, barWidth, size.height - 28),
        const Radius.circular(5),
      );
      canvas.drawRRect(bgRect, bgPaint);

      // Draw active gradient bar if volume > 0
      if (barHeight > 0) {
        final barRect = Rect.fromLTWH(x, y, barWidth, barHeight);
        final activePaint = Paint()..shader = barGradient.createShader(barRect);
        canvas.drawRRect(RRect.fromRectAndRadius(barRect, const Radius.circular(5)), activePaint);
      }

      // Draw label
      final textPainter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(x + (barWidth - textPainter.width) / 2, size.height - 14));
    }
  }

  @override
  bool shouldRepaint(covariant _VolumeProgressionChartPainter oldDelegate) =>
      oldDelegate.category != category || oldDelegate.weeklyVolumes != weeklyVolumes;
}

/// Custom 60 FPS 1RM Progression Curve Line Painter with Real History
class _OneRmLineChartPainter extends CustomPainter {
  final List<double> history;
  final String compoundName;

  _OneRmLineChartPainter({required this.history, required this.compoundName});

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) {
      // Clean zero-state baseline
      final baselinePaint = Paint()
        ..color = AppColors.cardBorder
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), baselinePaint);

      final tp = TextPainter(
        text: TextSpan(
          text: 'No sets recorded yet for $compoundName',
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 20);
      tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2 - 14));
      return;
    }

    if (history.length == 1) {
      // Single record: draw horizontal line with point
      final y = size.height / 2;
      final linePaint = Paint()
        ..color = AppColors.gold
        ..strokeWidth = 2.0;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);

      final dotPaint = Paint()..color = AppColors.gold;
      canvas.drawCircle(Offset(size.width / 2, y), 5, dotPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '${history.first.toInt()} kg (1 Session)',
          style: const TextStyle(fontSize: 9.5, color: AppColors.goldLight, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((size.width - tp.width) / 2, y - 18));
      return;
    }

    final double minVal = history.reduce(math.min) * 0.9;
    final double maxVal = history.reduce(math.max) * 1.05;
    final double range = (maxVal - minVal) > 0 ? (maxVal - minVal) : 1.0;

    final path = Path();
    final fillPath = Path();

    final stepX = size.width / (history.length - 1);

    for (int i = 0; i < history.length; i++) {
      final x = i * stepX;
      final y = size.height - 15 - (((history[i] - minVal) / range) * (size.height - 25));

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height - 15);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height - 15);
    fillPath.close();

    // Fill below curve
    final fillGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.gold.withValues(alpha: 0.35), AppColors.gold.withValues(alpha: 0.0)],
    );
    final fillPaint = Paint()..shader = fillGradient.createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    // Stroke line
    final linePaint = Paint()
      ..color = AppColors.gold
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    // Draw data points & values
    for (int i = 0; i < history.length; i++) {
      final x = i * stepX;
      final y = size.height - 15 - (((history[i] - minVal) / range) * (size.height - 25));

      final dotBgPaint = Paint()..color = Colors.black;
      final dotPaint = Paint()..color = AppColors.gold;

      canvas.drawCircle(Offset(x, y), 4, dotBgPaint);
      canvas.drawCircle(Offset(x, y), 2.5, dotPaint);

      if (i == 0 || i == history.length - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${history[i].toInt()}kg',
            style: const TextStyle(fontSize: 8.5, color: AppColors.goldLight, fontWeight: FontWeight.w800),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset((x - tp.width / 2).clamp(0.0, size.width - tp.width), y - 14));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OneRmLineChartPainter oldDelegate) =>
      oldDelegate.history != history || oldDelegate.compoundName != compoundName;
}
