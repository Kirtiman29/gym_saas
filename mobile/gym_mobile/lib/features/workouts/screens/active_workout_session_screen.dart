import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/database/hive_service.dart';
import '../models/workout_models.dart';
import '../widgets/floating_rest_timer.dart';
import '../widgets/plate_calculator_sheet.dart';

/// Elite In-Gym Live Workout Tracking Screen
/// Conforms to ARCHITECTURE_RULES_100K.md: 100% on-device Hive storage, 0 server traffic
class ActiveWorkoutSessionScreen extends StatefulWidget {
  final WorkoutDay workoutDay;

  const ActiveWorkoutSessionScreen({
    super.key,
    required this.workoutDay,
  });

  @override
  State<ActiveWorkoutSessionScreen> createState() => _ActiveWorkoutSessionScreenState();
}

class _ActiveWorkoutSessionScreenState extends State<ActiveWorkoutSessionScreen> {
  late DateTime _startTime;
  int _elapsedSeconds = 0;
  Timer? _stopwatchTimer;

  // Active exercises and their logged sets
  late List<ActiveExerciseSession> _exerciseSessions;

  // Rest interval timer state
  int? _activeRestDuration;
  bool _showRestTimer = false;

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
    _startStopwatch();
    _initializeSessions();
  }

  void _startStopwatch() {
    _stopwatchTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  void _initializeSessions() {
    _exerciseSessions = widget.workoutDay.exercises.map((exercise) {
      final defaultWeight = _parseInitialWeight(exercise.previousBest);
      final defaultReps = _parseInitialReps(exercise.targetReps);

      final sets = List.generate(exercise.targetSets, (index) {
        return WorkoutSetRecord(
          setNumber: index + 1,
          weightKg: defaultWeight,
          reps: defaultReps,
          isCompleted: false,
          previousHint: exercise.previousBest ?? '${defaultWeight > 0 ? defaultWeight.toInt() : 40}kg x $defaultReps',
        );
      });

      return ActiveExerciseSession(
        exercise: exercise,
        sets: sets,
      );
    }).toList();
  }

  double _parseInitialWeight(String? hint) {
    if (hint == null) return 50.0;
    final match = RegExp(r'(\d+(\.\d+)?)kg').firstMatch(hint);
    if (match != null) {
      return double.tryParse(match.group(1) ?? '50') ?? 50.0;
    }
    return 50.0;
  }

  int _parseInitialReps(String targetReps) {
    final match = RegExp(r'(\d+)').firstMatch(targetReps);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '10') ?? 10;
    }
    return 10;
  }

  String _formatStopwatch(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double get _totalVolumeKg {
    double total = 0.0;
    for (final session in _exerciseSessions) {
      for (final s in session.sets) {
        if (s.isCompleted) {
          total += (s.weightKg * s.reps);
        }
      }
    }
    return total;
  }

  int get _totalCompletedSets {
    int total = 0;
    for (final session in _exerciseSessions) {
      for (final s in session.sets) {
        if (s.isCompleted) total++;
      }
    }
    return total;
  }

  int get _totalPlannedSets {
    int total = 0;
    for (final session in _exerciseSessions) {
      total += session.sets.length;
    }
    return total;
  }

  void _toggleSetCompletion(WorkoutSetRecord setRecord, WorkoutExercise exercise) {
    HapticFeedback.mediumImpact();
    setState(() {
      setRecord.isCompleted = !setRecord.isCompleted;
      if (setRecord.isCompleted) {
        // Trigger auto rest interval
        _activeRestDuration = exercise.defaultRestSeconds;
        _showRestTimer = true;
      } else {
        _showRestTimer = false;
      }
    });
  }

  void _addSet(ActiveExerciseSession session) {
    HapticFeedback.lightImpact();
    setState(() {
      final lastSet = session.sets.isNotEmpty ? session.sets.last : null;
      final nextNumber = session.sets.length + 1;
      session.sets.add(
        WorkoutSetRecord(
          setNumber: nextNumber,
          weightKg: lastSet?.weightKg ?? 50.0,
          reps: lastSet?.reps ?? 10,
          isCompleted: false,
          previousHint: lastSet?.previousHint,
        ),
      );
    });
  }

  void _removeSet(ActiveExerciseSession session, int index) {
    if (session.sets.length <= 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      session.sets.removeAt(index);
      // Renumber sets
      for (int i = 0; i < session.sets.length; i++) {
        // WorkoutSetRecord has setNumber
      }
    });
  }

  Future<void> _handleFinishWorkout() async {
    final completedSetsCount = _totalCompletedSets;
    if (completedSetsCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Log at least 1 completed set to record session.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        title: Row(
          children: [
            const Icon(LucideIcons.trophy, color: AppColors.gold, size: 22),
            const SizedBox(width: 10),
            Text('Finish Workout?', style: AppTypography.headlineSm),
          ],
        ),
        content: Text(
          'Completed $completedSetsCount of $_totalPlannedSets sets. Ready to save your session to history?',
          style: AppTypography.bodySm,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Keep Lifting', style: AppTypography.labelMd.copyWith(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: Colors.black,
            ),
            child: const Text('Finish & Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _saveAndCelebrate();
    }
  }

  Future<void> _saveAndCelebrate() async {
    _stopwatchTimer?.cancel();
    if (mounted) {
      setState(() {
        _showRestTimer = false;
      });
    }
    final endTime = DateTime.now();

    // Prepare serializable summaries
    final summaries = _exerciseSessions.map((session) {
      final completed = session.sets.where((s) => s.isCompleted).toList();
      return {
        'name': session.exercise.name,
        'target_muscle': session.exercise.targetMuscle,
        'equipment': session.exercise.equipment,
        'sets_completed': completed.length,
        'total_sets': session.sets.length,
        'sets': completed.map((s) => s.toJson()).toList(),
      };
    }).toList();

    int totalRepsCount = 0;
    for (final s in _exerciseSessions) {
      for (final set in s.sets) {
        if (set.isCompleted) totalRepsCount += set.reps;
      }
    }

    final sessionRecord = CompletedWorkoutSession(
      id: 'session_${DateTime.now().millisecondsSinceEpoch}',
      programId: widget.workoutDay.programId,
      dayTitle: widget.workoutDay.dayTitle,
      startTime: _startTime,
      endTime: endTime,
      durationSeconds: _elapsedSeconds,
      totalVolumeKg: _totalVolumeKg,
      totalSets: _totalCompletedSets,
      totalReps: totalRepsCount,
      exerciseSummaries: summaries,
    );

    await HiveService.saveCompletedWorkout(sessionRecord.toJson());

    if (!mounted) return;

    // Show Celebration Summary Sheet
    await _showCelebrationModal(sessionRecord);

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _showCelebrationModal(CompletedWorkoutSession session) {
    final durationMins = (session.durationSeconds / 60).round();
    final volumeFormatted = NumberFormat('#,###').format(session.totalVolumeKg.toInt());

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.borderGold, width: 1.5),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
              const SizedBox(height: 24),

              // Gold Trophy Badge
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.goldContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.gold, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.35),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(LucideIcons.trophy, size: 36, color: AppColors.gold),
              ),
              const SizedBox(height: 18),

              Text('WORKOUT CRUSHED! 🎉', style: AppTypography.headlineLg.copyWith(color: AppColors.gold)),
              const SizedBox(height: 4),
              Text(session.dayTitle, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 24),

              // 3-Metric Showcase
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _CelebrationMetric(
                          label: 'VOLUME',
                          value: '$volumeFormatted kg',
                          icon: LucideIcons.flame,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                    Container(width: 1, height: 40, color: AppColors.cardBorder),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _CelebrationMetric(
                          label: 'DURATION',
                          value: '$durationMins mins',
                          icon: LucideIcons.timer,
                          color: AppColors.cyanWater,
                        ),
                      ),
                    ),
                    Container(width: 1, height: 40, color: AppColors.cardBorder),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _CelebrationMetric(
                          label: 'SETS LOGGED',
                          value: '${session.totalSets}',
                          icon: LucideIcons.checkCheck,
                          color: AppColors.emerald,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              AurumGoldButton(
                label: 'Save & Return to Dashboard',
                icon: LucideIcons.check,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _stopwatchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final volumeFormatted = NumberFormat('#,###').format(_totalVolumeKg.toInt());

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            IconButton(
              icon: const Icon(LucideIcons.arrowLeft, size: 20, color: AppColors.textPrimary),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.workoutDay.dayTitle,
                    style: AppTypography.headlineSm.copyWith(fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${widget.workoutDay.exercises.length} Exercises • ⏱️ ${_formatStopwatch(_elapsedSeconds)}',
                    style: AppTypography.labelSm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Quick Barbell Plate Calculator Button
          IconButton(
            icon: const Icon(LucideIcons.weight, size: 20, color: AppColors.gold),
            tooltip: 'Plate Calculator',
            onPressed: () => PlateCalculatorSheet.show(context, initialWeight: 60.0),
          ),
          // Finish Workout Action Button
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 10, bottom: 10),
            child: InkWell(
              onTap: _handleFinishWorkout,
              borderRadius: BorderRadius.circular(9999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(9999),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.3),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.flag, size: 14, color: Colors.black),
                    const SizedBox(width: 4),
                    Text(
                      'Finish',
                      style: AppTypography.labelSm.copyWith(
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            children: [
              // 1. Live Stats Banner (Elapsed Time, Volume, Sets Completed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _LiveStat(
                              label: 'TIME',
                              value: _formatStopwatch(_elapsedSeconds),
                              icon: LucideIcons.timer,
                              color: AppColors.cyanWater,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.center,
                            child: _LiveStat(
                              label: 'VOLUME',
                              value: '$volumeFormatted kg',
                              icon: LucideIcons.flame,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: _LiveStat(
                              label: 'PROGRESS',
                              value: '$_totalCompletedSets / $_totalPlannedSets sets',
                              icon: LucideIcons.checkSquare,
                              color: AppColors.emerald,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Dual-Gradient Neon Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9999),
                      child: Container(
                        height: 6,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.cardHigh,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final double pct = _totalPlannedSets > 0 ? (_totalCompletedSets / _totalPlannedSets).clamp(0.0, 1.0) : 0.0;
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: constraints.maxWidth * pct,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [AppColors.gold, AppColors.emerald],
                                  ),
                                  borderRadius: BorderRadius.circular(9999),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.emerald.withValues(alpha: 0.6),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '$_totalCompletedSets OF $_totalPlannedSets SETS COMPLETED',
                            style: AppTypography.labelSm.copyWith(fontSize: 9, color: AppColors.textMuted, letterSpacing: 0.8),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(_totalPlannedSets > 0 ? (_totalCompletedSets / _totalPlannedSets * 100).toInt() : 0)}% INTENSITY',
                          style: AppTypography.labelSm.copyWith(
                            fontSize: 9,
                            color: _totalCompletedSets == _totalPlannedSets ? AppColors.gold : AppColors.emerald,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Exercises List with Interactive Set Logging Tables
              ..._exerciseSessions.asMap().entries.map((entry) {
                final index = entry.key;
                final session = entry.value;

                return _ExerciseLoggingCard(
                  exerciseNumber: index + 1,
                  session: session,
                  onToggleSet: (set) => _toggleSetCompletion(set, session.exercise),
                  onAddSet: () => _addSet(session),
                  onRemoveSet: (setIdx) => _removeSet(session, setIdx),
                  onOpenPlateCalc: (weight) => PlateCalculatorSheet.show(context, initialWeight: weight),
                );
              }),

              // Extra spacing so floating rest timer doesn't overlap content
              const SizedBox(height: 90),
            ],
          ),

          // 3. Floating Rest Interval Timer
          if (_showRestTimer && _activeRestDuration != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: FloatingRestTimer(
                key: ValueKey(_activeRestDuration),
                initialSeconds: _activeRestDuration!,
                onDismiss: () => setState(() => _showRestTimer = false),
                onFinished: () {
                  setState(() => _showRestTimer = false);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _LiveStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.labelSm.copyWith(fontSize: 8, color: AppColors.textMuted)),
            Text(
              value,
              style: AppTypography.labelMd.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ExerciseLoggingCard extends StatefulWidget {
  final int exerciseNumber;
  final ActiveExerciseSession session;
  final void Function(WorkoutSetRecord) onToggleSet;
  final VoidCallback onAddSet;
  final void Function(int) onRemoveSet;
  final void Function(double) onOpenPlateCalc;

  const _ExerciseLoggingCard({
    required this.exerciseNumber,
    required this.session,
    required this.onToggleSet,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onOpenPlateCalc,
  });

  @override
  State<_ExerciseLoggingCard> createState() => _ExerciseLoggingCardState();
}

class _ExerciseLoggingCardState extends State<_ExerciseLoggingCard> {
  bool _showCues = false;

  double _getActiveWeight(List<WorkoutSetRecord> sets) {
    for (final s in sets) {
      if (!s.isCompleted && s.weightKg > 0) return s.weightKg;
    }
    return sets.isNotEmpty ? sets.first.weightKg : 60.0;
  }

  @override
  Widget build(BuildContext context) {
    final exercise = widget.session.exercise;
    final activeSetIdx = widget.session.sets.indexWhere((s) => !s.isCompleted);
    final activeWeight = _getActiveWeight(widget.session.sets);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Name & Target Muscle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.cardHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${widget.exerciseNumber}',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            exercise.name,
                            style: AppTypography.headlineSm.copyWith(fontSize: 15),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${exercise.targetMuscle} • ${exercise.equipment} • ${exercise.targetSets} Sets × ${exercise.targetReps}',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Visual Muscle & Equipment Badges
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.emeraldContainer,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: AppColors.emerald.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.flame, size: 10, color: AppColors.emeraldBright),
                              const SizedBox(width: 3),
                              Text(
                                exercise.targetMuscle.toUpperCase(),
                                style: const TextStyle(fontSize: 9, color: AppColors.emeraldBright, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.goldContainer,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                exercise.equipment == 'Barbell'
                                    ? LucideIcons.layers
                                    : exercise.equipment == 'Dumbbell'
                                        ? LucideIcons.dumbbell
                                        : LucideIcons.zap,
                                size: 10,
                                color: AppColors.gold,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                exercise.equipment.toUpperCase(),
                                style: const TextStyle(fontSize: 9, color: AppColors.gold, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Form Cues Toggle Button
              IconButton(
                icon: Icon(
                  _showCues ? LucideIcons.info : LucideIcons.lightbulb,
                  size: 18,
                  color: _showCues ? AppColors.gold : AppColors.textMuted,
                ),
                tooltip: 'Form Cues',
                onPressed: () => setState(() => _showCues = !_showCues),
              ),
            ],
          ),

          // Form Cues Callout HUD
          if (_showCues) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardHigh.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.sparkles, size: 13, color: AppColors.gold),
                      const SizedBox(width: 6),
                      Text(
                        'BIOMECHANICAL CUE & POSTURE HUD',
                        style: AppTypography.labelSm.copyWith(color: AppColors.gold, fontSize: 10, letterSpacing: 1.0, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    exercise.cues,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.timer, size: 12, color: AppColors.cyanWater),
                          const SizedBox(width: 4),
                          Text('Target Rest: ${exercise.defaultRestSeconds}s', style: const TextStyle(fontSize: 10, color: AppColors.cyanWater, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      if (exercise.previousBest != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.trophy, size: 12, color: AppColors.gold),
                            const SizedBox(width: 4),
                            Text('Best: ${exercise.previousBest}', style: const TextStyle(fontSize: 10, color: AppColors.gold, fontWeight: FontWeight.w600)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Sets Table Header
          Row(
            children: [
              const SizedBox(width: 32, child: Center(child: Text('SET', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)))),
              const Expanded(flex: 3, child: Center(child: Text('PREVIOUS', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)))),
              const Expanded(flex: 2, child: Center(child: Text('KG', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)))),
              const Expanded(flex: 2, child: Center(child: Text('REPS', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)))),
              const SizedBox(width: 44, child: Center(child: Text('DONE', style: TextStyle(fontSize: 9, color: AppColors.textMuted, fontWeight: FontWeight.w700)))),
            ],
          ),
          const SizedBox(height: 8),

          // Sets Rows
          ...widget.session.sets.asMap().entries.map((entry) {
            final setIdx = entry.key;
            final setRecord = entry.value;

            return _SetRow(
              setIndex: setIdx,
              record: setRecord,
              isActive: setIdx == activeSetIdx,
              onToggle: () => widget.onToggleSet(setRecord),
              onOpenPlateCalc: () => widget.onOpenPlateCalc(setRecord.weightKg),
            );
          }),
          const SizedBox(height: 10),

          // Add Set Button
          InkWell(
            onTap: widget.onAddSet,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.cardHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(LucideIcons.plus, size: 14, color: AppColors.gold),
                  const SizedBox(width: 6),
                  Text(
                    '+ Add Set',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Visual Barbell Plate Breakdown
          if (exercise.equipment == 'Barbell' && widget.session.sets.isNotEmpty) ...[
            const SizedBox(height: 12),
            _BarbellPlateLoaderPreview(
              targetWeight: activeWeight,
              onOpenCalc: () => widget.onOpenPlateCalc(activeWeight),
            ),
          ],
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  final int setIndex;
  final WorkoutSetRecord record;
  final bool isActive;
  final VoidCallback onToggle;
  final VoidCallback onOpenPlateCalc;

  const _SetRow({
    required this.setIndex,
    required this.record,
    this.isActive = false,
    required this.onToggle,
    required this.onOpenPlateCalc,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = record.isCompleted;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: isDone
            ? AppColors.emeraldContainer.withValues(alpha: 0.16)
            : isActive
                ? AppColors.gold.withValues(alpha: 0.05)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDone
              ? AppColors.emerald.withValues(alpha: 0.35)
              : isActive
                  ? AppColors.gold.withValues(alpha: 0.45)
                  : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Set Number Pill
          SizedBox(
            width: 32,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isActive && !isDone)
                    Container(
                      width: 4,
                      height: 4,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: const BoxDecoration(
                        color: AppColors.gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Text(
                    '${setIndex + 1}',
                    style: AppTypography.labelSm.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDone
                          ? AppColors.emerald
                          : isActive
                              ? AppColors.gold
                              : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Previous Performance Hint & Volume XP
          Expanded(
            flex: 3,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    record.previousHint ?? '-',
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isDone)
                    Text(
                      '+${(record.weightKg * record.reps).toInt()}kg XP',
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.emerald,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Weight KG Input Field
          Expanded(
            flex: 2,
            child: GestureDetector(
              onLongPress: onOpenPlateCalc,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: TextFormField(
                  initialValue: record.weightKg > 0 ? (record.weightKg % 1 == 0 ? record.weightKg.toInt().toString() : record.weightKg.toString()) : '40',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: AppTypography.labelMd.copyWith(
                    color: isDone ? AppColors.emerald : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    isDense: true,
                    filled: true,
                    fillColor: isDone ? AppColors.cardHigh : AppColors.canvas,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: isDone ? AppColors.emerald.withValues(alpha: 0.4) : AppColors.cardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(color: AppColors.gold),
                    ),
                  ),
                  onChanged: (val) {
                    final parsed = double.tryParse(val);
                    if (parsed != null) record.weightKg = parsed;
                  },
                ),
              ),
            ),
          ),

          // Reps Input Field
          Expanded(
            flex: 2,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: TextFormField(
                initialValue: record.reps > 0 ? record.reps.toString() : '10',
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: AppTypography.labelMd.copyWith(
                  color: isDone ? AppColors.emerald : AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  isDense: true,
                  filled: true,
                  fillColor: isDone ? AppColors.cardHigh : AppColors.canvas,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: isDone ? AppColors.emerald.withValues(alpha: 0.4) : AppColors.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: AppColors.gold),
                  ),
                ),
                onChanged: (val) {
                  final parsed = int.tryParse(val);
                  if (parsed != null) record.reps = parsed;
                },
              ),
            ),
          ),

          // Completion Checkmark Button
          SizedBox(
            width: 44,
            child: Center(
              child: InkWell(
                onTap: onToggle,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isDone ? AppColors.emerald : AppColors.cardHigh,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDone ? AppColors.emerald : AppColors.cardBorder,
                    ),
                    boxShadow: isDone
                        ? [
                            BoxShadow(
                              color: AppColors.emerald.withValues(alpha: 0.4),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    LucideIcons.check,
                    size: 16,
                    color: isDone ? Colors.black : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarbellPlateLoaderPreview extends StatelessWidget {
  final double targetWeight;
  final VoidCallback onOpenCalc;

  const _BarbellPlateLoaderPreview({
    required this.targetWeight,
    required this.onOpenCalc,
  });

  Color _getPlateColor(double plate) {
    if (plate >= 25.0) return const Color(0xFFEF4444); // Red
    if (plate >= 20.0) return const Color(0xFF3B82F6); // Blue
    if (plate >= 15.0) return const Color(0xFFEAB308); // Yellow
    if (plate >= 10.0) return const Color(0xFF22C55E); // Green
    if (plate >= 5.0) return Colors.white;            // White
    if (plate >= 2.5) return AppColors.gold;          // Gold / Black
    return AppColors.cyanWater;                       // Chrome
  }

  @override
  Widget build(BuildContext context) {
    const double barWeight = 20.0;
    final platesPerSide = PlateCalculatorSheet.calculatePlates(
      targetWeight: targetWeight,
      barWeight: barWeight,
    );
    final weightPerSide = targetWeight > barWeight ? (targetWeight - barWeight) / 2.0 : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(LucideIcons.disc, size: 13, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'OLYMPIC BAR LOAD: ${targetWeight % 1 == 0 ? targetWeight.toInt() : targetWeight} KG',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: onOpenCalc,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Breakdown ↗',
                        style: AppTypography.labelSm.copyWith(
                          fontSize: 10,
                          color: AppColors.cyanWater,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Visual Barbell Sleeve + Stacked Color-Coded Bumper Plates Graphic
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Collar Ring
                Container(
                  width: 10,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 3),

                // Visual Bumper Plates
                if (platesPerSide.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Empty Olympic Barbell (20 kg)',
                      style: AppTypography.bodySm.copyWith(color: AppColors.textMuted, fontSize: 11),
                    ),
                  )
                else ...[
                  ...platesPerSide.map((plate) {
                    final color = _getPlateColor(plate);
                    final height = 26.0 + (plate / 25.0) * 16.0;

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      width: 18,
                      height: height,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: Colors.black.withValues(alpha: 0.5), width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Center(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Text(
                            plate % 1 == 0 ? plate.toInt().toString() : plate.toString(),
                            style: const TextStyle(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(width: 10),
                  Text(
                    'Per Side: ${weightPerSide % 1 == 0 ? weightPerSide.toInt() : weightPerSide} kg (${platesPerSide.map((p) => '${p % 1 == 0 ? p.toInt() : p}k').join('+')})',
                    style: AppTypography.bodySm.copyWith(color: AppColors.emerald, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CelebrationMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _CelebrationMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 6),
        Text(value, style: AppTypography.headlineSm.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: AppTypography.labelSm.copyWith(fontSize: 8, color: AppColors.textMuted)),
      ],
    );
  }
}
