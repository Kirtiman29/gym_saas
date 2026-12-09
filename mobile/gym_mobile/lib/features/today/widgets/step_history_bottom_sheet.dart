import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';

enum HistoryFilter { week, month, customDate }

/// Luxury Aurum Step History Modal featuring:
/// - Interactive Vertical Bar Chart with Target Threshold
/// - Time Range Switching: Last 7 Days (Week), Last 30 Days (Month), Custom Date Picker
/// - Deep day-by-day and custom date telemetry
class StepHistoryBottomSheet extends StatefulWidget {
  const StepHistoryBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (context) => const StepHistoryBottomSheet(),
    );
  }

  @override
  State<StepHistoryBottomSheet> createState() => _StepHistoryBottomSheetState();
}

class _StepHistoryBottomSheetState extends State<StepHistoryBottomSheet> {
  HistoryFilter _filter = HistoryFilter.week;
  DateTime _selectedCustomDate = DateTime.now().subtract(const Duration(days: 1));
  int? _tappedDayIndex = 6;

  @override
  void initState() {
    super.initState();
    _tappedDayIndex = 6;
  }

  @override
  Widget build(BuildContext context) {
    final goal = HiveService.getStepGoal();

    return DraggableScrollableSheet(
      initialChildSize: 0.90,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          child: ListView(
            controller: scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              // Drag handle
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
              const SizedBox(height: 16),

              // Header Row (Responsive)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.emerald.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.emerald.withValues(alpha: 0.3)),
                          ),
                          child: const Icon(LucideIcons.barChart3, size: 20, color: AppColors.emerald),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Step Analytics & History',
                                style: AppTypography.headlineSm,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Target: ${NumberFormat('#,###').format(goal)} steps/day',
                                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Filter Navigation Chips (Last Week, Last Month, Custom Date)
              Row(
                children: [
                  _FilterTab(
                    label: 'Last 7 Days',
                    isSelected: _filter == HistoryFilter.week,
                    onTap: () => setState(() {
                      _filter = HistoryFilter.week;
                      _tappedDayIndex = null;
                    }),
                  ),
                  const SizedBox(width: 8),
                  _FilterTab(
                    label: 'Last Month',
                    isSelected: _filter == HistoryFilter.month,
                    onTap: () => setState(() {
                      _filter = HistoryFilter.month;
                      _tappedDayIndex = null;
                    }),
                  ),
                  const SizedBox(width: 8),
                  _FilterTab(
                    label: 'Pick Date 📅',
                    isSelected: _filter == HistoryFilter.customDate,
                    onTap: () => _pickCustomDate(context),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // VIEW 1: LAST 7 DAYS WITH INTERACTIVE BAR CHART
              if (_filter == HistoryFilter.week) ...[
                _buildWeekView(goal),
              ]

              // VIEW 2: LAST MONTH (30 DAYS) AGGREGATED CADENCE
              else if (_filter == HistoryFilter.month) ...[
                _buildMonthView(goal),
              ]

              // VIEW 3: CUSTOM DATE INSPECTOR
              else if (_filter == HistoryFilter.customDate) ...[
                _buildCustomDateView(goal),
              ],

              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  // --- WEEK VIEW (7 DAYS) ---
  Widget _buildWeekView(int goal) {
    final past7Days = HiveService.getLast7DaysMetrics();
    final summary = HiveService.getWeeklyStepSummary();
    final totalSteps = summary['total_steps'] as int? ?? 0;
    final dailyAvg = summary['daily_average'] as int? ?? 0;
    final totalKm = summary['total_distance_km'] as double? ?? 0.0;
    final totalKcal = summary['total_calories_kcal'] as int? ?? 0;
    final bestSteps = summary['best_steps'] as int? ?? 0;
    final daysMet = summary['days_met_goal'] as int? ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Interactive Bar Chart Card
        AurumCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          borderColor: AppColors.borderGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'WEEKLY MOVEMENT BARS',
                      style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.2),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.emerald, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text('Goal Met', style: AppTypography.labelSm.copyWith(fontSize: 10, color: AppColors.textSecondary)),
                          const SizedBox(width: 8),
                          Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text('Today', style: AppTypography.labelSm.copyWith(fontSize: 10, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Visual Step Bar Chart
              SizedBox(
                height: 180,
                child: _StepBarChart(
                  days: past7Days,
                  goal: goal,
                  selectedIndex: _tappedDayIndex,
                  onSelectDay: (idx) => setState(() => _tappedDayIndex = idx),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Selected Day Callout Card (Defaults to Today's Telemetry)
        _buildHighlightCard(past7Days, goal),
        const SizedBox(height: 16),

        // Weekly Summary Rollup Card (4-Tile Biometrics Grid: Steps, Distance, Burn, Avg)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'WEEKLY BIOMETRIC TOTALS',
                      style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: AurumPill(
                        label: '$daysMet/7 DAYS ON-TARGET',
                        icon: LucideIcons.flame,
                        style: PillStyle.emerald,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'WEEK TOTAL',
                      value: NumberFormat('#,###').format(totalSteps),
                      unit: 'steps',
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      label: 'TOTAL DISTANCE',
                      value: totalKm.toStringAsFixed(1),
                      unit: 'km',
                      color: AppColors.emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'TOTAL BURN',
                      value: NumberFormat('#,###').format(totalKcal),
                      unit: 'kcal',
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      label: 'DAILY AVERAGE',
                      value: NumberFormat('#,###').format(dailyAvg),
                      unit: 'steps/day',
                      color: AppColors.cyanWater,
                    ),
                  ),
                ],
              ),
              if (bestSteps > 0) ...[
                const SizedBox(height: 12),
                _PeakRecordBanner(label: 'Best Record: ', bestSteps: bestSteps),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Detailed List
        Text('DAY-BY-DAY AUDIT', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        ...past7Days.map((d) => _buildDayRow(d, goal)),
      ],
    );
  }

  // --- MONTH VIEW (30 DAYS) ---
  Widget _buildMonthView(int goal) {
    final past30Days = HiveService.getLast30DaysMetrics();
    final summary = HiveService.getMonthlyStepSummary();
    final totalSteps = summary['total_steps'] as int? ?? 0;
    final dailyAvg = summary['daily_average'] as int? ?? 0;
    final totalKm = summary['total_distance_km'] as double? ?? 0.0;
    final totalKcal = summary['total_calories_kcal'] as int? ?? 0;
    final bestSteps = summary['best_steps'] as int? ?? 0;
    final daysMet = summary['days_met_goal'] as int? ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 30-Day Monthly Rollup Card
        AurumCard(
          borderColor: AppColors.borderGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AurumPill(label: 'LAST 30 DAYS', icon: LucideIcons.calendar, style: PillStyle.gold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '$daysMet / 30 Target Days',
                      style: AppTypography.labelSm.copyWith(color: AppColors.emerald, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'MONTHLY STEPS',
                      value: NumberFormat('#,###').format(totalSteps),
                      unit: 'steps',
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      label: 'DAILY AVERAGE',
                      value: NumberFormat('#,###').format(dailyAvg),
                      unit: 'steps/day',
                      color: AppColors.emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'TOTAL DISTANCE',
                      value: totalKm.toStringAsFixed(1),
                      unit: 'km',
                      color: AppColors.cyanWater,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      label: 'TOTAL BURN',
                      value: NumberFormat('#,###').format(totalKcal),
                      unit: 'kcal',
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (bestSteps > 0) ...[
                const SizedBox(height: 12),
                _PeakRecordBanner(label: 'Monthly Peak Day: ', bestSteps: bestSteps),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 30-Day Sparkline Cadence Bar
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('30-DAY MOVEMENT DENSITY', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              SizedBox(
                height: 100,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: past30Days.map((d) {
                    final steps = (d['steps'] as num?)?.toInt() ?? 0;
                    final maxSteps = math.max(goal, 12000);
                    final pct = (steps / maxSteps).clamp(0.05, 1.0);
                    final isMet = steps >= goal;
                    final isToday = d['date'] == HiveService.todayKey;

                    return Expanded(
                      child: Container(
                        height: 90 * pct,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: isToday
                              ? AppColors.gold
                              : isMet
                                  ? AppColors.emerald
                                  : AppColors.cardBorder,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Text('PAST 30 DAYS LOG', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.2)),
        const SizedBox(height: 8),
        ...past30Days.map((d) => _buildDayRow(d, goal)),
      ],
    );
  }

  // --- CUSTOM DATE VIEW ---
  Widget _buildCustomDateView(int goal) {
    final metrics = HiveService.getMetricsForDate(_selectedCustomDate);
    final steps = (metrics['steps'] as num?)?.toInt() ?? 0;
    final km = (metrics['distance_km'] as num?)?.toDouble() ?? 0.0;
    final kcal = (metrics['calories_kcal'] as num?)?.toInt() ?? 0;
    final dateStr = DateFormat('EEEE, MMM dd, yyyy').format(_selectedCustomDate);
    final pct = ((steps / (goal > 0 ? goal : 10000)) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Date Selector Bar
        InkWell(
          onTap: () => _pickCustomDate(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gold, width: 1.2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(LucideIcons.calendarDays, size: 20, color: AppColors.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          dateStr,
                          style: AppTypography.bodyMd.copyWith(color: AppColors.gold, fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('Change ✎', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Custom Date Telemetry Card
        AurumCard(
          borderColor: AppColors.borderGold,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AurumPill(label: 'DATE RECORD', style: PillStyle.gold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: AurumPill(
                        label: steps >= goal ? '✓ GOAL MET' : '$pct% OF GOAL',
                        style: steps >= goal ? PillStyle.emerald : PillStyle.neutral,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    Text(
                      NumberFormat('#,###').format(steps),
                      style: AppTypography.headlineXl.copyWith(
                        color: steps >= goal ? AppColors.emerald : AppColors.gold,
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'TOTAL STEPS WALKED',
                      style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.cardHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder, width: 0.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.ruler, size: 16, color: AppColors.emerald),
                        const SizedBox(width: 6),
                        Text('${km.toStringAsFixed(2)} km', style: AppTypography.headlineSm.copyWith(fontSize: 14)),
                      ],
                    ),
                    Container(width: 1, height: 16, color: AppColors.cardBorder),
                    Row(
                      children: [
                        const Icon(LucideIcons.flame, size: 16, color: AppColors.gold),
                        const SizedBox(width: 6),
                        Text('$kcal kcal', style: AppTypography.headlineSm.copyWith(fontSize: 14)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHighlightCard(List<Map<String, dynamic>> past7Days, int goal) {
    final Map<String, dynamic> targetDay;
    final String label;

    if (_tappedDayIndex != null && _tappedDayIndex! >= 0 && _tappedDayIndex! < past7Days.length) {
      targetDay = past7Days[_tappedDayIndex!];
      final dateKey = targetDay['date'] as String? ?? '';
      label = dateKey == HiveService.todayKey ? 'TODAY (LIVE)' : dateKey;
    } else {
      targetDay = past7Days.isNotEmpty ? past7Days.last : HiveService.getTodayMetrics();
      label = 'TODAY (LIVE)';
    }

    final steps = (targetDay['steps'] as num?)?.toInt() ?? 0;
    final km = (targetDay['distance_km'] as num?)?.toDouble() ?? 0.0;
    final kcal = (targetDay['calories_kcal'] as num?)?.toInt() ?? 0;
    final pct = ((steps / (goal > 0 ? goal : 10000)) * 100).round();

    return AurumCard(
      borderColor: AppColors.borderGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AurumPill(label: label, icon: LucideIcons.calendar, style: PillStyle.gold),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: AurumPill(
                    label: steps >= goal ? '✓ GOAL MET' : '$pct% OF GOAL',
                    style: steps >= goal ? PillStyle.emerald : PillStyle.neutral,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  NumberFormat('#,###').format(steps),
                  style: AppTypography.headlineXl.copyWith(
                    color: steps >= goal ? AppColors.emerald : AppColors.gold,
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'STEPS',
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, letterSpacing: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Two Prominent Metric Badges for Distance and Calories Burned
          Row(
            children: [
              Expanded(
                child: _HighlightMetricBadge(
                  icon: LucideIcons.ruler,
                  label: 'DISTANCE',
                  value: '${km.toStringAsFixed(2)} km',
                  color: AppColors.emerald,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HighlightMetricBadge(
                  icon: LucideIcons.flame,
                  label: 'ENERGY BURN',
                  value: '$kcal kcal',
                  color: AppColors.gold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayRow(Map<String, dynamic> day, int goal) {
    final steps = (day['steps'] as num?)?.toInt() ?? 0;
    final dateStr = day['date'] as String? ?? '';
    final km = (day['distance_km'] as num?)?.toDouble() ?? 0.0;
    final kcal = (day['calories_kcal'] as num?)?.toInt() ?? 0;
    final pct = (steps / (goal > 0 ? goal : 10000)).clamp(0.0, 1.0);
    final isToday = dateStr == HiveService.todayKey;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isToday ? AppColors.cardHigh : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday ? AppColors.gold : AppColors.cardBorder,
          width: isToday ? 1.5 : 0.8,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isToday ? 'Today' : dateStr,
                        style: AppTypography.bodyMd.copyWith(
                          color: isToday ? AppColors.gold : AppColors.textPrimary,
                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: 6),
                        const AurumPill(label: 'LIVE', style: PillStyle.gold),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        NumberFormat('#,###').format(steps),
                        style: AppTypography.bodyMd.copyWith(
                          color: steps >= goal ? AppColors.emerald : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(' / ${(goal / 1000).toStringAsFixed(0)}k', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: AppColors.cardBorder,
              valueColor: AlwaysStoppedAnimation<Color>(
                steps >= goal ? AppColors.emerald : (isToday ? AppColors.gold : AppColors.cyanWater),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.ruler, size: 12, color: AppColors.emerald),
                      const SizedBox(width: 4),
                      Text(
                        '${km.toStringAsFixed(2)} km',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                      ),
                      const SizedBox(width: 10),
                      const Icon(LucideIcons.flame, size: 12, color: AppColors.gold),
                      const SizedBox(width: 4),
                      Text(
                        '$kcal kcal',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                steps >= goal ? '✓ Goal Met' : '${(pct * 100).round()}%',
                style: AppTypography.bodySm.copyWith(
                  color: steps >= goal ? AppColors.emerald : AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickCustomDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedCustomDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.gold,
              onPrimary: Colors.black,
              surface: AppColors.card,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedCustomDate = picked;
        _filter = HistoryFilter.customDate;
      });
    }
  }
}

/// Custom Interactive Visual Step Bar Chart
class _StepBarChart extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  final int goal;
  final int? selectedIndex;
  final ValueChanged<int> onSelectDay;

  const _StepBarChart({
    required this.days,
    required this.goal,
    required this.selectedIndex,
    required this.onSelectDay,
  });

  @override
  Widget build(BuildContext context) {
    int maxInDays = goal;
    for (final d in days) {
      final s = (d['steps'] as num?)?.toInt() ?? 0;
      if (s > maxInDays) maxInDays = s;
    }
    final double ceiling = (maxInDays * 1.15).toDouble();

    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: days.asMap().entries.map((entry) {
            final idx = entry.key;
            final day = entry.value;
            final steps = (day['steps'] as num?)?.toInt() ?? 0;
            final isToday = day['date'] == HiveService.todayKey;
            final isMet = steps >= goal;
            final isSelected = selectedIndex == idx || (selectedIndex == null && isToday);

            final barFraction = (steps / ceiling).clamp(0.04, 1.0);
            final maxBarHeight = math.max(20.0, height - 48);
            final barHeight = maxBarHeight * barFraction;

            final dayLabel = day['day_label'] as String? ?? 'D';

            Color barColor;
            if (isToday) {
              barColor = AppColors.gold;
            } else if (isSelected) {
              barColor = Colors.white;
            } else if (isMet) {
              barColor = AppColors.emerald;
            } else {
              barColor = AppColors.cyanWater.withValues(alpha: 0.6);
            }

            return GestureDetector(
              onTap: () => onSelectDay(idx),
              child: SizedBox(
                width: (constraints.maxWidth / 7) - 6,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // Step count above bar
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        steps >= 1000 ? '${(steps / 1000).toStringAsFixed(1)}k' : '$steps',
                        style: AppTypography.labelSm.copyWith(
                          fontSize: 9,
                          color: isSelected ? Colors.white : (isMet ? AppColors.emerald : AppColors.textSecondary),
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Bar Column
                    Container(
                      height: barHeight,
                      width: 18,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        border: isSelected ? Border.all(color: Colors.white, width: 1.5) : null,
                        boxShadow: (isToday || isSelected)
                            ? [
                                BoxShadow(
                                  color: (isToday ? AppColors.gold : Colors.white).withValues(alpha: 0.4),
                                  blurRadius: 10,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Day of week label
                    Text(
                      dayLabel,
                      style: AppTypography.labelSm.copyWith(
                        color: isToday ? AppColors.gold : AppColors.textSecondary,
                        fontWeight: (isToday || isSelected) ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _FilterTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.gold : AppColors.cardHigh,
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: isSelected ? AppColors.gold : AppColors.cardBorder,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppTypography.labelSm.copyWith(
                color: isSelected ? Colors.black : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 11,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightMetricBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _HighlightMetricBadge({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder, width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.headlineSm.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PeakRecordBanner extends StatelessWidget {
  final String label;
  final int bestSteps;

  const _PeakRecordBanner({required this.label, required this.bestSteps});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.trophy, size: 16, color: AppColors.gold),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                  Text(
                    '${NumberFormat('#,###').format(bestSteps)} steps',
                    style: AppTypography.bodySm.copyWith(color: AppColors.gold, fontWeight: FontWeight.w700),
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

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary, fontSize: 10),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: AppTypography.headlineMd.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 18),
                ),
                const SizedBox(width: 4),
                Text(unit, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
