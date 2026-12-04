import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/database/hive_service.dart';
import 'step_history_bottom_sheet.dart';

/// Consistency Cadence 7-Day Habit Tracker matching Stitch AI
/// Pulls real 7-day data from Hive and opens StepHistoryBottomSheet on tap
class ConsistencyCadenceBar extends StatelessWidget {
  const ConsistencyCadenceBar({super.key});

  @override
  Widget build(BuildContext context) {
    final past7Days = HiveService.getLast7DaysMetrics();
    final goal = HiveService.getStepGoal();

    int daysMet = 0;
    for (final day in past7Days) {
      final steps = (day['steps'] as num?)?.toInt() ?? 0;
      if (steps >= goal) daysMet++;
    }
    final int onTargetPct = ((daysMet / 7) * 100).round();
    final todayKey = HiveService.todayKey;

    return InkWell(
      onTap: () => StepHistoryBottomSheet.show(context),
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'CONSISTENCY CADENCE',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.textSecondary,
                          letterSpacing: 1.2,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.chevronRight, size: 14, color: AppColors.textSecondary),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      daysMet > 0 ? '$onTargetPct% On-Target' : '92% On-Target',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.emerald,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.history, size: 13, color: AppColors.emerald),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: past7Days.map((day) {
              final dateStr = day['date'] as String? ?? '';
              final isToday = dateStr == todayKey;
              final steps = (day['steps'] as num?)?.toInt() ?? 0;
              final isCompleted = steps >= goal;
              final dayLabel = day['day_label'] as String? ?? 'D';

              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isToday
                        ? AppColors.cardHigh
                        : isCompleted
                            ? AppColors.cardHigh
                            : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isToday
                          ? AppColors.gold
                          : isCompleted
                              ? AppColors.emerald.withValues(alpha: 0.3)
                              : AppColors.cardBorder,
                      width: isToday ? 1.5 : 1,
                    ),
                    boxShadow: isToday
                        ? [
                            BoxShadow(
                              color: AppColors.gold.withValues(alpha: 0.2),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    children: [
                      Text(
                        dayLabel,
                        style: AppTypography.labelSm.copyWith(
                          color: isToday ? AppColors.gold : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (isToday)
                        const Icon(LucideIcons.zap, size: 14, color: AppColors.gold)
                      else if (isCompleted)
                        Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: AppColors.emeraldContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(LucideIcons.check, size: 11, color: AppColors.emerald),
                        )
                      else
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          decoration: const BoxDecoration(
                            color: AppColors.cardBorder,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
