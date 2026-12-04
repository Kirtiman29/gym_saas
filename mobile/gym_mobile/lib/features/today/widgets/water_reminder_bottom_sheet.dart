import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/database/hive_service.dart';

/// Luxury Obsidian Aurum Bottom Sheet to configure Smart Hydration Reminders
class WaterReminderBottomSheet extends StatefulWidget {
  final bool initialEnabled;
  final int initialIntervalHours;

  const WaterReminderBottomSheet({
    super.key,
    required this.initialEnabled,
    required this.initialIntervalHours,
  });

  static Future<bool?> show(BuildContext context) {
    final enabled = HiveService.isWaterReminderEnabled();
    final interval = HiveService.getWaterReminderIntervalHours();

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (context) => WaterReminderBottomSheet(
        initialEnabled: enabled,
        initialIntervalHours: interval,
      ),
    );
  }

  @override
  State<WaterReminderBottomSheet> createState() => _WaterReminderBottomSheetState();
}

class _WaterReminderBottomSheetState extends State<WaterReminderBottomSheet> {
  late bool _isEnabled;
  late int _selectedInterval;

  static const List<int> _intervals = [1, 2, 3, 4];

  @override
  void initState() {
    super.initState();
    _isEnabled = widget.initialEnabled;
    _selectedInterval = widget.initialIntervalHours;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Drag Handle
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

            // 2. Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.cyanContainer,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.cyanWater.withValues(alpha: 0.4)),
                  ),
                  child: const Icon(LucideIcons.bellRing, size: 20, color: AppColors.cyanWater),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hydration Reminders', style: AppTypography.headlineSm),
                      const SizedBox(height: 2),
                      Text(
                        'Gentle alerts to maintain muscle hydration & energy',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // 3. Toggle Switch Tile
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          _isEnabled ? LucideIcons.bell : LucideIcons.bellOff,
                          size: 18,
                          color: _isEnabled ? AppColors.gold : AppColors.textMuted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Drinking Alerts', style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary)),
                              Text(
                                _isEnabled ? 'Active • Periodic reminders enabled' : 'Muted • No notifications',
                                style: AppTypography.labelSm.copyWith(
                                  color: _isEnabled ? AppColors.emerald : AppColors.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: _isEnabled,
                    activeTrackColor: AppColors.gold,
                    activeThumbColor: Colors.black,
                    inactiveThumbColor: AppColors.textMuted,
                    inactiveTrackColor: AppColors.cardHigh,
                    onChanged: (val) {
                      setState(() {
                        _isEnabled = val;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. Interval Frequency Picker
            if (_isEnabled) ...[
              Text(
                'REMINDER FREQUENCY',
                style: AppTypography.labelSm.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _intervals.map((hours) {
                  final isSelected = _selectedInterval == hours;
                  final label = hours == 1
                      ? 'Every 1 Hour'
                      : hours == 2
                          ? 'Every 2 Hours (Standard)'
                          : 'Every $hours Hours';

                  return ChoiceChip(
                    label: Text(label),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          _selectedInterval = hours;
                        });
                      }
                    },
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.cyanContainer,
                    labelStyle: AppTypography.bodySm.copyWith(
                      color: isSelected ? AppColors.cyanWater : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9999),
                      side: BorderSide(
                        color: isSelected ? AppColors.cyanWater : AppColors.cardBorder,
                      ),
                    ),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
            ],

            // 5. Night Protection Callout
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.cardHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(LucideIcons.moon, size: 16, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '🌙 Night Sleep Protection Active: Reminders automatically pause between 10:00 PM and 8:00 AM so your rest is never disturbed.',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 6. Save Button
            AurumGoldButton(
              label: 'Save Reminder Settings',
              icon: LucideIcons.check,
              onPressed: () async {
                await HiveService.setWaterReminderEnabled(_isEnabled);
                await HiveService.setWaterReminderIntervalHours(_selectedInterval);
                if (context.mounted) {
                  Navigator.of(context).pop(true);
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
