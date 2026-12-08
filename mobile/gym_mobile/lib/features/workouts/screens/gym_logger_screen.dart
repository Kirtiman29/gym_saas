import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../models/workout_models.dart';
import '../widgets/custom_workout_builder_sheet.dart';
import 'active_workout_session_screen.dart';

/// Gym Workout Logger + Custom Workouts + Personal Records (PR) Hub
/// Replaces the Profile tab as the 5th destination in MainShellScreen.
class GymLoggerScreen extends StatefulWidget {
  const GymLoggerScreen({super.key});

  @override
  State<GymLoggerScreen> createState() => _GymLoggerScreenState();
}

class _GymLoggerScreenState extends State<GymLoggerScreen> {
  int _selectedSegment = 0; // 0 = Logger & Custom, 1 = Personal Records (PR)

  Future<void> _openCustomWorkoutBuilder() async {
    final createdDay = await showModalBottomSheet<WorkoutDay>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (_) => const CustomWorkoutBuilderSheet(),
    );

    if (createdDay != null && mounted) {
      await _launchWorkoutSession(createdDay);
    }
  }

  Future<void> _launchQuickFreestyleSession() async {
    const freestyleDay = WorkoutDay(
      id: 'freestyle_quick_log',
      programId: 'freestyle_logger',
      dayTitle: 'Quick Gym Session',
      focusDescription: 'Full Body • Freestyle Logger',
      targetMuscles: ['Chest', 'Back', 'Legs'],
      estimatedMinutes: 40,
      exercises: [
        WorkoutExercise(
          id: 'ex_barbell_bench_press',
          name: 'Barbell Bench Press',
          targetMuscle: 'Chest',
          equipment: 'Barbell',
          targetSets: 3,
          targetReps: '8-10',
        ),
        WorkoutExercise(
          id: 'ex_barbell_back_squat',
          name: 'Barbell Back Squat',
          targetMuscle: 'Legs',
          equipment: 'Barbell',
          targetSets: 3,
          targetReps: '8-10',
        ),
        WorkoutExercise(
          id: 'ex_lat_pulldown',
          name: 'Lat Pulldown',
          targetMuscle: 'Back',
          equipment: 'Cable',
          targetSets: 3,
          targetReps: '10-12',
        ),
      ],
    );
    await _launchWorkoutSession(freestyleDay);
  }

  Future<void> _launchWorkoutSession(WorkoutDay day) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutSessionScreen(workoutDay: day),
      ),
    );
  }

  WorkoutDay _customMapToWorkoutDay(Map<String, dynamic> map) {
    final rawExercises = map['exercises'] as List<dynamic>? ?? const [];
    final exercises = rawExercises.map((e) {
      final ex = Map<String, dynamic>.from(e as Map);
      final name = ex['name'] as String? ?? 'Exercise';
      final prev = HiveService.getLastExerciseRecord(name);
      String? prevBest;
      if (prev != null) {
        final sets = prev['sets'] as List<dynamic>? ?? const [];
        if (sets.isNotEmpty) {
          final first = Map<String, dynamic>.from(sets.first as Map);
          final w = (first['weight_kg'] as num?)?.toDouble() ?? 0;
          final r = (first['reps'] as num?)?.toInt() ?? 0;
          if (w > 0 && r > 0) prevBest = '${w.toStringAsFixed(w % 1 == 0 ? 0 : 1)}kg x $r';
        }
      }

      return WorkoutExercise(
        id: ex['id'] as String? ?? name,
        name: name,
        targetMuscle: ex['target_muscle'] as String? ?? 'Custom',
        equipment: ex['equipment'] as String? ?? 'Custom',
        targetSets: (ex['target_sets'] as num?)?.toInt() ?? 3,
        targetReps: ex['target_reps'] as String? ?? '8-12',
        previousBest: prevBest,
      );
    }).toList();

    final muscles = (map['target_muscles'] as List<dynamic>?)
            ?.map((m) => m.toString())
            .toList() ??
        ['Custom'];

    return WorkoutDay(
      id: map['id'] as String? ?? 'custom_day',
      programId: 'custom_workout',
      dayTitle: map['title'] as String? ?? 'Custom Workout',
      focusDescription: muscles.join(' • '),
      targetMuscles: muscles,
      estimatedMinutes: (map['estimated_minutes'] as num?)?.toInt() ?? 35,
      exercises: exercises,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Gym Logger', style: AppTypography.headlineMd),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: _openCustomWorkoutBuilder,
              icon: const Icon(LucideIcons.plus, size: 16, color: AppColors.gold),
              label: Text(
                'Custom',
                style: AppTypography.labelMd.copyWith(color: AppColors.gold),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.cardBorder, width: 1)),
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  _SegmentButton(
                    label: 'LOGGER & CUSTOM',
                    icon: LucideIcons.dumbbell,
                    isSelected: _selectedSegment == 0,
                    onTap: () => setState(() => _selectedSegment = 0),
                  ),
                  _SegmentButton(
                    label: 'PERSONAL RECORDS (PR)',
                    icon: LucideIcons.trophy,
                    isSelected: _selectedSegment == 1,
                    onTap: () => setState(() => _selectedSegment = 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ValueListenableBuilder(
        valueListenable: HiveService.workoutHistoryListenable,
        builder: (context, _, _) {
          return ValueListenableBuilder(
            valueListenable: HiveService.customWorkoutsListenable,
            builder: (context, _, _) {
              final completedWorkouts = HiveService.getCompletedWorkouts();
              final customWorkouts = HiveService.getCustomWorkouts();
              final prs = HiveService.getExercisePRs();

              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                children: [
                  // Top Summary Stats Row
                  Row(
                    children: [
                      Expanded(
                        child: _LoggerStatCard(
                          label: 'SESSIONS',
                          value: '${completedWorkouts.length}',
                          subtext: 'Completed',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _LoggerStatCard(
                          label: 'EXERCISE PRs',
                          value: '${prs.length}',
                          subtext: 'Tracked',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _LoggerStatCard(
                          label: 'CUSTOM',
                          value: '${customWorkouts.length}',
                          subtext: 'Templates',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (_selectedSegment == 0)
                    ..._buildLoggerAndCustomView(customWorkouts, completedWorkouts)
                  else
                    ..._buildPersonalRecordsView(prs),
                ],
              );
            },
          );
        },
      ),
    );
  }

  List<Widget> _buildLoggerAndCustomView(
    List<Map<String, dynamic>> customWorkouts,
    List<Map<String, dynamic>> completedWorkouts,
  ) {
    return [
      // Quick Action Card
      AurumCard(
        borderColor: AppColors.borderGold,
        backgroundColor: AppColors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AurumPill(label: 'GYM WORKOUT LOGGER', style: PillStyle.gold),
            const SizedBox(height: 12),
            Text('Log Your Sets, Reps & PRs', style: AppTypography.headlineSm),
            const SizedBox(height: 6),
            Text(
              'Build your own custom routine from 28+ exercises or start a quick freestyle gym session.',
              style: AppTypography.bodySm,
            ),
            const SizedBox(height: 14),
            AurumGoldButton(
              label: 'Create Custom Workout',
              icon: LucideIcons.plusCircle,
              onPressed: _openCustomWorkoutBuilder,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _launchQuickFreestyleSession,
                icon: const Icon(LucideIcons.zap, size: 16),
                label: const Text('Quick Freestyle Session'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),

      // Saved Custom Workouts Section
      Text('MY CUSTOM WORKOUTS', style: AppTypography.labelSm),
      const SizedBox(height: 10),
      if (customWorkouts.isEmpty)
        AurumCard(
          child: Row(
            children: [
              const Icon(LucideIcons.layers, size: 20, color: AppColors.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No custom workouts saved yet. Tap "Create Custom Workout" to build your routine.',
                  style: AppTypography.bodySm,
                ),
              ),
            ],
          ),
        )
      else
        ...customWorkouts.map((cw) {
          final id = cw['id'] as String? ?? '';
          final title = cw['title'] as String? ?? 'Custom Workout';
          final exercises = cw['exercises'] as List<dynamic>? ?? const [];
          final muscles = (cw['target_muscles'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .join(' • ');

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AurumCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppTypography.headlineSm),
                        const SizedBox(height: 4),
                        Text(
                          '${exercises.length} exercises${muscles.isNotEmpty ? ' • $muscles' : ''}',
                          style: AppTypography.bodySm,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 18, color: AppColors.textMuted),
                    tooltip: 'Delete Template',
                    onPressed: () => HiveService.deleteCustomWorkout(id),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.canvas,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _launchWorkoutSession(_customMapToWorkoutDay(cw)),
                    icon: const Icon(LucideIcons.play, size: 14),
                    label: const Text('Start'),
                  ),
                ],
              ),
            ),
          );
        }),
      const SizedBox(height: 20),

      // Recent Logged Sessions
      Text('RECENT WORKOUT LOGS', style: AppTypography.labelSm),
      const SizedBox(height: 10),
      if (completedWorkouts.isEmpty)
        AurumCard(
          child: Row(
            children: [
              const Icon(LucideIcons.history, size: 20, color: AppColors.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Complete a gym session to see your logged sets, volume, and PRs here.',
                  style: AppTypography.bodySm,
                ),
              ),
            ],
          ),
        )
      else
        ...completedWorkouts.take(10).map((session) {
          final title = session['day_title'] as String? ?? 'Gym Session';
          final startStr = session['start_time'] as String? ?? '';
          final startDt = DateTime.tryParse(startStr);
          final dateLabel = startDt != null ? DateFormat('MMM d, h:mm a').format(startDt) : 'Recent';
          final mins = ((session['duration_seconds'] as num?)?.toInt() ?? 0) ~/ 60;
          final volume = ((session['total_volume_kg'] as num?)?.toDouble() ?? 0).toInt();
          final sets = (session['total_sets'] as num?)?.toInt() ?? 0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AurumCard(
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.cardHigh,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderGold),
                    ),
                    child: const Icon(LucideIcons.checkCircle2, size: 18, color: AppColors.gold),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('$dateLabel • ${mins}m', style: AppTypography.bodySm.copyWith(fontSize: 11)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$volume kg', style: AppTypography.labelMd.copyWith(color: AppColors.gold)),
                      Text('$sets sets', style: AppTypography.bodySm.copyWith(fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
    ];
  }

  List<Widget> _buildPersonalRecordsView(List<Map<String, dynamic>> prs) {
    if (prs.isEmpty) {
      return [
        AurumCard(
          borderColor: AppColors.borderGold,
          child: Column(
            children: [
              const Icon(LucideIcons.trophy, size: 36, color: AppColors.gold),
              const SizedBox(height: 12),
              Text('No Personal Records Yet', style: AppTypography.headlineSm),
              const SizedBox(height: 6),
              Text(
                'Log sets with weight and reps in any workout to automatically track your Personal Records (PR) and estimated 1RM.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 16),
              AurumGoldButton(
                label: 'Start Logging Now',
                icon: LucideIcons.play,
                onPressed: _launchQuickFreestyleSession,
              ),
            ],
          ),
        ),
      ];
    }

    return [
      Text('ALL-TIME EXERCISE PRs', style: AppTypography.labelSm),
      const SizedBox(height: 10),
      ...prs.map((pr) {
        final name = pr['name'] as String? ?? '';
        final muscle = pr['target_muscle'] as String? ?? '';
        final equipment = pr['equipment'] as String? ?? '';
        final weight = (pr['max_weight_kg'] as num?)?.toDouble() ?? 0;
        final reps = (pr['best_reps'] as num?)?.toInt() ?? 0;
        final est1rm = (pr['estimated_1rm'] as num?)?.toDouble() ?? 0;
        final achievedStr = pr['achieved_at'] as String? ?? '';
        final achievedDt = DateTime.tryParse(achievedStr);
        final dateText = achievedDt != null ? DateFormat('MMM d, y').format(achievedDt) : '';

        final weightLabel = weight % 1 == 0 ? weight.toInt().toString() : weight.toStringAsFixed(1);

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AurumCard(
            borderColor: AppColors.borderGold.withValues(alpha: 0.6),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.trophy, size: 18, color: AppColors.canvas),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$muscle • $equipment${dateText.isNotEmpty ? ' • $dateText' : ''}',
                        style: AppTypography.bodySm.copyWith(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$weightLabel kg × $reps',
                      style: AppTypography.labelMd.copyWith(color: AppColors.gold),
                    ),
                    Text(
                      'Est. 1RM: ${est1rm.toStringAsFixed(1)} kg',
                      style: AppTypography.bodySm.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.cardHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: isSelected ? AppColors.gold : AppColors.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm.copyWith(
                    fontSize: 9.5,
                    color: isSelected ? AppColors.gold : AppColors.textSecondary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoggerStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtext;

  const _LoggerStatCard({
    required this.label,
    required this.value,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return AurumCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        children: [
          Text(label, style: AppTypography.labelSm.copyWith(fontSize: 8)),
          const SizedBox(height: 6),
          Text(value, style: AppTypography.metricMd.copyWith(color: AppColors.gold)),
          const SizedBox(height: 4),
          Text(subtext, style: AppTypography.bodySm.copyWith(fontSize: 10)),
        ],
      ),
    );
  }
}
