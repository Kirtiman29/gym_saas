import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';
import '../data/bundled_programs.dart';
import '../models/workout_models.dart';
import '../widgets/plate_calculator_sheet.dart';
import 'active_workout_session_screen.dart';

class WorkoutProgramsScreen extends StatefulWidget {
  const WorkoutProgramsScreen({super.key});

  @override
  State<WorkoutProgramsScreen> createState() => _WorkoutProgramsScreenState();
}

class _WorkoutProgramsScreenState extends State<WorkoutProgramsScreen> {
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Gym Split',
    'Home (No Equipment)',
    'Dumbbells Only',
  ];

  List<WorkoutProgram> get _filteredPrograms {
    if (_selectedCategory == 'All') return BundledPrograms.allPrograms;
    return BundledPrograms.allPrograms
        .where((p) => p.category == _selectedCategory)
        .toList();
  }

  List<String> _getProgramCadence(String programId) {
    switch (programId) {
      case 'ppl_hypertrophy':
        return ['PUSH', 'PULL', 'LEGS', 'REST', 'PUSH', 'PULL', 'REST'];
      case 'upper_lower_power':
        return ['UPPER', 'LOWER', 'REST', 'UPPER', 'LOWER', 'REST', 'REST'];
      case 'dumbbell_hypertrophy':
        return ['FULL', 'REST', 'FULL', 'REST', 'FULL', 'REST', 'REST'];
      case 'bodyweight_calisthenics':
        return ['UPPER', 'REST', 'LOWER', 'REST', 'CORE', 'REST', 'REST'];
      default:
        return ['TRAIN', 'REST', 'TRAIN', 'REST', 'TRAIN', 'REST', 'REST'];
    }
  }

  void _showProgramScheduleSheet(BuildContext context, WorkoutProgram program) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textMuted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(program.title, style: AppTypography.headlineSm),
                        Text(
                          '${program.daysPerWeek} Days/Week • ${program.totalWeeks} Weeks Protocol',
                          style: AppTypography.bodySm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text(
                'SELECT WORKOUT DAY TO START:',
                style: AppTypography.labelSm.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),

              // Days List
              ...program.days.asMap().entries.map((entry) {
                final dayIdx = entry.key;
                final day = entry.value;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.cardHigh,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                            ),
                            child: Center(
                              child: Text(
                                'D${dayIdx + 1}',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  day.dayTitle,
                                  style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${day.exercises.length} Exercises • ⏱️ ${day.estimatedMinutes} mins',
                                  style: AppTypography.bodySm.copyWith(color: AppColors.textMuted, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ActiveWorkoutSessionScreen(workoutDay: day),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.gold,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Start', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                SizedBox(width: 4),
                                Icon(LucideIcons.play, size: 12),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (day.targetMuscles.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: day.targetMuscles.map((muscle) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.cardHigh,
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                muscle,
                                style: const TextStyle(fontSize: 10, color: AppColors.emerald, fontWeight: FontWeight.w600),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final programs = _filteredPrograms;
    final completedWorkouts = HiveService.getCompletedWorkouts();
    final weeklyWorkoutsCount = HiveService.getWeeklyWorkoutCount();

    double weeklyVolumeKg = 0;
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    for (final w in completedWorkouts) {
      final startTimeStr = w['start_time'] as String? ?? '';
      final startTime = DateTime.tryParse(startTimeStr);
      if (startTime != null && startTime.isAfter(sevenDaysAgo)) {
        weeklyVolumeKg += (w['total_volume_kg'] as num?)?.toDouble() ?? 0.0;
      }
    }

    final volumeFormatted = weeklyVolumeKg > 0
        ? '${NumberFormat('#,###').format(weeklyVolumeKg.toInt())} kg'
        : '0 kg';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        title: Text(
          'Workout Programs',
          style: AppTypography.headlineMd,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.weight, color: AppColors.gold, size: 20),
            tooltip: 'Plate Calculator',
            onPressed: () => PlateCalculatorSheet.show(context, initialWeight: 60.0),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: AurumPill(
                  label: 'Offline Vault Active',
                  icon: LucideIcons.shieldCheck,
                  style: PillStyle.gold,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // 1. LIVE WEEKLY GYM TELEMETRY BANNER (Volume, Sessions, Plate Tool)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.flame, size: 12, color: AppColors.gold),
                            const SizedBox(width: 4),
                            Text('WEEKLY TONNAGE', style: AppTypography.labelSm.copyWith(fontSize: 9, color: AppColors.textMuted)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(volumeFormatted, style: AppTypography.metricMd.copyWith(color: AppColors.gold, fontSize: 15)),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 8), color: AppColors.cardBorder),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.dumbbell, size: 12, color: AppColors.emerald),
                            const SizedBox(width: 4),
                            Text('SESSIONS', style: AppTypography.labelSm.copyWith(fontSize: 9, color: AppColors.textMuted)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text('$weeklyWorkoutsCount Logged', style: AppTypography.metricMd.copyWith(color: AppColors.emerald, fontSize: 15)),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 8), color: AppColors.cardBorder),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      onTap: () => PlateCalculatorSheet.show(context, initialWeight: 60.0),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(LucideIcons.weight, size: 12, color: AppColors.cyanWater),
                              const SizedBox(width: 4),
                              Text('PLATE CALC', style: AppTypography.labelSm.copyWith(fontSize: 9, color: AppColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text('Open Tool ↗', style: AppTypography.metricMd.copyWith(color: AppColors.cyanWater, fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. CATEGORY FILTER CHIPS
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _categories.map((category) {
                final isSelected = _selectedCategory == category;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: AurumPill(
                    label: category,
                    isSelected: isSelected,
                    onTap: () {
                      setState(() {
                        _selectedCategory = category;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),

          // 3. TRAINING PROGRAMS CARDS WITH VISUAL CADENCE & EXERCISE CHIPS
          ...programs.asMap().entries.map((entry) {
            final index = entry.key;
            final program = entry.value;
            final isFeatured = index == 0; // First program is the flagship PPL
            final cadence = _getProgramCadence(program.id);
            final keyExercises = program.days.expand((d) => d.exercises).take(4).toList();

            return Container(
              margin: const EdgeInsets.only(bottom: 18),
              child: AurumCard(
                borderColor: isFeatured ? AppColors.borderGold : AppColors.cardBorder,
                backgroundColor: isFeatured ? AppColors.surface : AppColors.card,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badges row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (isFeatured)
                                const AurumPill(
                                  label: 'FEATURED PROTOCOL',
                                  icon: LucideIcons.zap,
                                  style: PillStyle.gold,
                                ),
                              AurumPill(
                                label: '${program.daysPerWeek} DAYS/WEEK',
                                style: PillStyle.emerald,
                              ),
                              AurumPill(
                                label: program.difficulty.toUpperCase(),
                                style: PillStyle.gold,
                              ),
                              AurumPill(
                                label: '${program.totalWeeks} WEEKS',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(program.title, style: AppTypography.headlineLg),
                    const SizedBox(height: 2),
                    Text(program.subtitle, style: AppTypography.labelSm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(
                      program.description,
                      style: AppTypography.bodySm,
                    ),
                    const SizedBox(height: 14),

                    // Visual Weekly Cadence Strip
                    Text('WEEKLY CADENCE STRUCTURE:', style: AppTypography.labelSm.copyWith(color: AppColors.textMuted, fontSize: 9, letterSpacing: 1.2)),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: cadence.asMap().entries.map((cEntry) {
                          const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                          final dayName = dayNames[cEntry.key % 7];
                          final type = cEntry.value;
                          final isRest = type == 'REST';
                          return Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: isRest ? AppColors.surface : AppColors.cardHigh,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isRest ? AppColors.cardBorder : AppColors.gold.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(dayName, style: const TextStyle(fontSize: 8, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(
                                  type,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: isRest ? AppColors.textMuted : AppColors.gold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Key Lift Preview Capsules
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: keyExercises.map((ex) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.cardHigh,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.dumbbell, size: 10, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  ex.name,
                                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Flagship Direct Start Session for Day 1
                    if (isFeatured && program.days.isNotEmpty) ...[
                      AurumGoldButton(
                        label: 'Start Today\'s Session (${program.days.first.dayTitle})',
                        icon: LucideIcons.play,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ActiveWorkoutSessionScreen(workoutDay: program.days.first),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Bottom info & View Schedule Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${program.totalWeeks} Weeks • ${program.days.length} Daily Sessions',
                            style: AppTypography.labelMd,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () => _showProgramScheduleSheet(context, program),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isFeatured ? AppColors.cardHigh : AppColors.gold,
                            foregroundColor: isFeatured ? AppColors.gold : AppColors.canvas,
                            side: isFeatured ? const BorderSide(color: AppColors.gold, width: 1) : null,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(LucideIcons.calendarDays, size: 14),
                          label: const Text('View Schedule', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          // 4. QUICK IN-GYM TOOL: BARBELL PLATE CALCULATOR
          InkWell(
            onTap: () => PlateCalculatorSheet.show(context, initialWeight: 60.0),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.goldContainer,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: const Icon(LucideIcons.weight, color: AppColors.gold, size: 18),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Olympic Barbell Plate Calculator', style: AppTypography.headlineSm.copyWith(fontSize: 14)),
                        const SizedBox(height: 2),
                        Text(
                          'Quick Olympic plate breakdown per side in the gym',
                          style: AppTypography.bodySm.copyWith(color: AppColors.textMuted, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const Icon(LucideIcons.arrowRight, color: AppColors.gold, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
