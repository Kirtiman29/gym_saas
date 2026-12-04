import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/database/hive_service.dart';

/// Fully responsive Luxury Aurum Bottom Sheet allowing user to select preset or type custom daily step target
class StepGoalBottomSheet extends StatefulWidget {
  final int currentGoal;

  const StepGoalBottomSheet({super.key, required this.currentGoal});

  static Future<int?> show(BuildContext context, int currentGoal) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (context) => StepGoalBottomSheet(currentGoal: currentGoal),
    );
  }

  @override
  State<StepGoalBottomSheet> createState() => _StepGoalBottomSheetState();
}

class _StepGoalBottomSheetState extends State<StepGoalBottomSheet> {
  late int _selectedGoal;
  late TextEditingController _textController;
  static const List<int> _presets = [4000, 6000, 8000, 10000, 12000, 15000];

  @override
  void initState() {
    super.initState();
    _selectedGoal = widget.currentGoal;
    _textController = TextEditingController(text: _selectedGoal.toString());
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _updateGoal(int goal) {
    final clamped = goal.clamp(1000, 50000);
    setState(() {
      _selectedGoal = clamped;
      _textController.text = clamped.toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 18),

              // Header
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                    ),
                    child: const Icon(LucideIcons.target, size: 20, color: AppColors.gold),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Daily Step Target', style: AppTypography.headlineSm),
                        Text(
                          'Milestone notifications will align to this goal',
                          style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Large Target Readout
              Center(
                child: Column(
                  children: [
                    Text(
                      '${(_selectedGoal / 1000).toStringAsFixed(_selectedGoal % 1000 == 0 ? 0 : 1)}k',
                      style: AppTypography.headlineXl.copyWith(
                        color: AppColors.gold,
                        fontSize: 44,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${NumberFormat('#,###').format(_selectedGoal)} STEPS PER DAY',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Custom Step Input Stepper + Field
              Text('CUSTOM STEP TARGET', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(LucideIcons.minus, size: 18, color: AppColors.gold),
                      onPressed: () => _updateGoal(_selectedGoal - 500),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: AppTypography.headlineSm.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Enter steps',
                          hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                          border: InputBorder.none,
                          suffixText: 'steps',
                          suffixStyle: AppTypography.bodySm.copyWith(color: AppColors.textSecondary, fontSize: 11),
                        ),
                        onChanged: (val) {
                          final parsed = int.tryParse(val.replaceAll(',', '').trim());
                          if (parsed != null && parsed >= 500) {
                            setState(() => _selectedGoal = parsed.clamp(1000, 50000));
                          }
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.plus, size: 18, color: AppColors.gold),
                      onPressed: () => _updateGoal(_selectedGoal + 500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Quick Preset Chips
              Text('QUICK PRESETS', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _presets.map((preset) {
                  final isSelected = _selectedGoal == preset;
                  final label = '${(preset / 1000).toStringAsFixed(0)}k steps';
                  return ChoiceChip(
                    label: Text(label),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) _updateGoal(preset);
                    },
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.gold,
                    labelStyle: AppTypography.bodySm.copyWith(
                      color: isSelected ? Colors.black : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9999),
                      side: BorderSide(
                        color: isSelected ? AppColors.gold : AppColors.cardBorder,
                      ),
                    ),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // Save Action Button (Generous bottom spacing for all navigation bars)
              AurumGoldButton(
                label: 'Save Target (${NumberFormat('#,###').format(_selectedGoal)} Steps)',
                icon: LucideIcons.check,
                onPressed: () async {
                  await HiveService.setStepGoal(_selectedGoal);
                  if (context.mounted) {
                    Navigator.of(context).pop(_selectedGoal);
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
