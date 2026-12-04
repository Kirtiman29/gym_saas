import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/database/hive_service.dart';
import 'luxury_water_bottle.dart';
import 'water_reminder_bottom_sheet.dart';

/// Luxury Obsidian Daily Hydration Card featuring:
/// - Real-time fluid bottle physics with animated sine wave
/// - Pouring water droplet & floating +ml XP animation on tap
/// - 3 Real-world container presets: Glass (250ml), Bottle (500ml), Gym Sipper (750ml)
/// - One-tap Undo capability to easily correct accidental taps
/// - Interactive 6-milestone droplet indicators (tap any droplet to jump to that amount)
class HydrationCard extends StatefulWidget {
  final int currentMl;
  final int goalMl;

  const HydrationCard({
    super.key,
    required this.currentMl,
    this.goalMl = 3000,
  });

  @override
  State<HydrationCard> createState() => _HydrationCardState();
}

class _HydrationCardState extends State<HydrationCard> {
  final GlobalKey<LuxuryWaterBottleState> _bottleKey = GlobalKey<LuxuryWaterBottleState>();
  int _lastAddedMl = 250;

  Future<void> _handleDrink(int ml) async {
    HapticFeedback.lightImpact();
    _lastAddedMl = ml;
    _bottleKey.currentState?.triggerPourAnimation(ml);
    await HiveService.addTodayWater(ml);
  }

  Future<void> _handleUndo() async {
    HapticFeedback.selectionClick();
    await HiveService.removeTodayWater(_lastAddedMl > 0 ? _lastAddedMl : 250);
  }

  Future<void> _handleSetMilestone(int milestoneMl) async {
    HapticFeedback.lightImpact();
    final difference = milestoneMl - widget.currentMl;
    if (difference > 0) {
      _bottleKey.currentState?.triggerPourAnimation(difference);
    }
    await HiveService.setTodayWater(milestoneMl);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveGoal = widget.goalMl > 0 ? widget.goalMl : 3000;
    final double percentage = (widget.currentMl / effectiveGoal).clamp(0.0, 1.0);
    final int percentInt = (percentage * 100).toInt();
    final bool isGoalMet = widget.currentMl >= effectiveGoal;

    const int totalDroplets = 6;
    final int filledDroplets = (percentage * totalDroplets).floor();

    final isReminderEnabled = HiveService.isWaterReminderEnabled();
    final intervalHours = HiveService.getWaterReminderIntervalHours();

    return AurumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header with Reminder Settings Pill & Undo Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.cyanContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.droplets,
                        size: 16,
                        color: AppColors.cyanWater,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Daily Hydration',
                        style: AppTypography.headlineSm,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Reminder Frequency Pill
                  InkWell(
                    onTap: () async {
                      final updated = await WaterReminderBottomSheet.show(context);
                      if (updated == true && mounted) {
                        setState(() {});
                      }
                    },
                    borderRadius: BorderRadius.circular(9999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: isReminderEnabled
                              ? AppColors.cyanWater.withValues(alpha: 0.4)
                              : AppColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isReminderEnabled ? LucideIcons.bell : LucideIcons.bellOff,
                            size: 11,
                            color: isReminderEnabled ? AppColors.cyanWater : AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isReminderEnabled ? '${intervalHours}h' : 'Off',
                            style: AppTypography.labelSm.copyWith(
                              color: isReminderEnabled ? AppColors.cyanWater : AppColors.textMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.currentMl > 0) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: _handleUndo,
                      borderRadius: BorderRadius.circular(9999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.undo2, size: 12, color: AppColors.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              'Undo',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 2. Middle Hero: Metrics + Container Chips (Left) & Animated Water Bottle (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Section: Detailed Readout & Quick Drink Buttons
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Exact text expected by tests & user: '2.25L / 3.0L (75%)'
                    Text(
                      '${(widget.currentMl / 1000).toStringAsFixed(2)}L / ${(effectiveGoal / 1000).toStringAsFixed(1)}L ($percentInt%)',
                      style: AppTypography.labelMd.copyWith(
                        color: isGoalMet ? AppColors.gold : AppColors.cyanWater,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isGoalMet
                          ? '🎉 Target reached! Muscle hydration peak.'
                          : '${((effectiveGoal - widget.currentMl) / 1000).clamp(0.0, 10.0).toStringAsFixed(2)}L left for peak recovery',
                      style: AppTypography.bodySm.copyWith(
                        color: isGoalMet ? AppColors.emerald : AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 3 Real-Life Container Chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        // Glass: +250ml
                        _QuickDrinkChip(
                          icon: LucideIcons.glassWater,
                          label: '+250ML',
                          onTap: () => _handleDrink(250),
                          isPrimary: true,
                        ),
                        // Bottle: +500ml
                        _QuickDrinkChip(
                          icon: LucideIcons.milk,
                          label: '+500ml',
                          onTap: () => _handleDrink(500),
                        ),
                        // Gym Sipper: +750ml
                        _QuickDrinkChip(
                          icon: LucideIcons.cupSoda,
                          label: '+750ml',
                          onTap: () => _handleDrink(750),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // Right Section: The Animated Luxury Water Bottle / Shaker
              LuxuryWaterBottle(
                key: _bottleKey,
                fillPercentage: percentage,
                currentMl: widget.currentMl,
                goalMl: effectiveGoal,
                onTap: () => _handleDrink(250),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 3. Interactive 6-Milestone Droplets Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: List.generate(totalDroplets, (index) {
                final isFilled = index < filledDroplets;
                final milestoneMl = ((index + 1) * (effectiveGoal / totalDroplets)).round();
                final milestoneLiters = (milestoneMl / 1000).toStringAsFixed(1);

                return Expanded(
                  child: InkWell(
                    onTap: () => _handleSetMilestone(milestoneMl),
                    borderRadius: BorderRadius.circular(8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: isFilled ? AppColors.cyanContainer : AppColors.cardHigh,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isFilled ? AppColors.cyanWater : AppColors.cardBorder,
                                  width: 1,
                                ),
                                boxShadow: isFilled
                                    ? [
                                        BoxShadow(
                                          color: AppColors.cyanWater.withValues(alpha: 0.3),
                                          blurRadius: 6,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                LucideIcons.droplet,
                                size: 14,
                                color: isFilled ? AppColors.cyanWater : AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${milestoneLiters}L',
                              style: AppTypography.labelSm.copyWith(
                                color: isFilled ? AppColors.cyanWater : AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: isFilled ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick action chip for logging water containers
class _QuickDrinkChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  const _QuickDrinkChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.cardHigh : AppColors.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: isPrimary
                ? AppColors.gold.withValues(alpha: 0.5)
                : AppColors.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: isPrimary ? AppColors.gold : AppColors.cyanWater,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.labelSm.copyWith(
                color: isPrimary ? AppColors.gold : AppColors.textPrimary,
                fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w500,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
