import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_gold_button.dart';

/// Luxury Obsidian Aurum Barbell Plate Calculator
/// Solves gym lifter math instantly: calculates exact plate stack per side of barbell
class PlateCalculatorSheet extends StatefulWidget {
  final double initialTargetWeight;

  static const List<double> standardPlates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

  const PlateCalculatorSheet({
    super.key,
    this.initialTargetWeight = 60.0,
  });

  /// Pure mathematical plate calculator per side of barbell
  static List<double> calculatePlates({
    required double targetWeight,
    double barWeight = 20.0,
    List<double> availablePlates = standardPlates,
  }) {
    if (targetWeight <= barWeight) return [];
    double remaining = (targetWeight - barWeight) / 2.0;
    final plates = <double>[];

    for (final plate in availablePlates) {
      while (remaining >= plate) {
        plates.add(plate);
        remaining -= plate;
        remaining = double.parse(remaining.toStringAsFixed(2));
      }
    }
    return plates;
  }

  static Future<void> show(BuildContext context, {double initialWeight = 60.0}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (context) => PlateCalculatorSheet(initialTargetWeight: initialWeight),
    );
  }

  @override
  State<PlateCalculatorSheet> createState() => _PlateCalculatorSheetState();
}

class _PlateCalculatorSheetState extends State<PlateCalculatorSheet> {
  late double _targetWeight;
  double _barWeight = 20.0; // Standard Olympic Bar
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _targetWeight = widget.initialTargetWeight > 20.0 ? widget.initialTargetWeight : 60.0;
    _controller = TextEditingController(text: _formatWeight(_targetWeight));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatWeight(double val) {
    return val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);
  }

  void _updateWeight(double newWeight) {
    final clamped = newWeight.clamp(20.0, 400.0);
    setState(() {
      _targetWeight = clamped;
      _controller.text = _formatWeight(_targetWeight);
    });
  }

  List<double> _calculatePlatesPerSide() {
    return PlateCalculatorSheet.calculatePlates(
      targetWeight: _targetWeight,
      barWeight: _barWeight,
    );
  }

  Color _getPlateColor(double plate) {
    if (plate >= 25.0) return const Color(0xFFEF4444); // Red
    if (plate >= 20.0) return const Color(0xFF3B82F6); // Blue
    if (plate >= 15.0) return const Color(0xFFEAB308); // Yellow
    if (plate >= 10.0) return const Color(0xFF22C55E); // Green
    if (plate >= 5.0) return Colors.white;            // White
    if (plate >= 2.5) return AppColors.gold;          // Gold / Black
    return AppColors.cyanWater;                       // Chrome / Micro plate
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final platesPerSide = _calculatePlatesPerSide();
    final weightPerSide = _targetWeight > _barWeight ? (_targetWeight - _barWeight) / 2.0 : 0.0;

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
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.goldContainer,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(LucideIcons.weight, size: 18, color: AppColors.gold),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Barbell Plate Calculator', style: AppTypography.headlineSm),
                        Text('Instant Olympic plate breakdown per side',
                            style: AppTypography.bodySm.copyWith(color: AppColors.textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 3. Target Weight Stepper Input
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  children: [
                    Text('TARGET TOTAL WEIGHT', style: AppTypography.labelSm.copyWith(color: AppColors.textMuted)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _formatWeight(_targetWeight),
                          style: AppTypography.metricHero.copyWith(
                            color: AppColors.gold,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('kg', style: AppTypography.headlineMd.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _StepperBtn(label: '-5kg', onTap: () => _updateWeight(_targetWeight - 5)),
                            const SizedBox(width: 6),
                            _StepperBtn(label: '-2.5kg', onTap: () => _updateWeight(_targetWeight - 2.5)),
                            const SizedBox(width: 6),
                            _StepperBtn(label: '+2.5kg', onTap: () => _updateWeight(_targetWeight + 2.5)),
                            const SizedBox(width: 6),
                            _StepperBtn(label: '+5kg', onTap: () => _updateWeight(_targetWeight + 5)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Bar Type Selector
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    Text('BAR WEIGHT:', style: AppTypography.labelSm.copyWith(color: AppColors.textMuted)),
                    const SizedBox(width: 8),
                    _BarChip(
                      label: '20kg Olympic',
                      isSelected: _barWeight == 20.0,
                      onTap: () => setState(() => _barWeight = 20.0),
                    ),
                    const SizedBox(width: 6),
                    _BarChip(
                      label: '15kg Women',
                      isSelected: _barWeight == 15.0,
                      onTap: () => setState(() => _barWeight = 15.0),
                    ),
                    const SizedBox(width: 6),
                    _BarChip(
                      label: '10kg EZ',
                      isSelected: _barWeight == 10.0,
                      onTap: () => setState(() => _barWeight = 10.0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. Visual Barbell Graphic (Per Side)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.cardHigh.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      'EACH SIDE LOAD: ${_formatWeight(weightPerSide)} kg',
                      style: AppTypography.labelMd.copyWith(color: AppColors.emerald, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 16),

                    // Visual Sleeve + Plates
                    if (platesPerSide.isEmpty)
                      Text(
                        'Empty Barbell Only (${_formatWeight(_barWeight)} kg)',
                        style: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                      )
                    else
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Collar
                            Container(
                              width: 14,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFF64748B),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 4),

                            // Stacked Plates
                            ...platesPerSide.map((plate) {
                              final color = _getPlateColor(plate);
                              final height = 50.0 + (plate / 25.0) * 40.0; // Taller for heavier plates

                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                width: 22,
                                height: height,
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.black.withValues(alpha: 0.4), width: 1.5),
                                  boxShadow: [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.3),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Text(
                                      _formatWeight(plate),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: color == Colors.white ? Colors.black : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),

                            // Barbell Sleeve tip
                            Container(
                              width: 32,
                              height: 14,
                              decoration: const BoxDecoration(
                                color: Color(0xFF94A3B8),
                                borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 6. Plate Checklist breakdown
              if (platesPerSide.isNotEmpty) ...[
                Text('PLATE CHECKLIST (PER SIDE):',
                    style: AppTypography.labelSm.copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _groupPlates(platesPerSide).entries.map((entry) {
                    final plate = entry.key;
                    final count = entry.value;
                    final color = _getPlateColor(plate);

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(color: color.withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$count × ${_formatWeight(plate)} kg',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
              ],

              AurumGoldButton(
                label: 'Done',
                icon: LucideIcons.check,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Map<double, int> _groupPlates(List<double> plates) {
    final map = <double, int>{};
    for (final p in plates) {
      map[p] = (map[p] ?? 0) + 1;
    }
    return map;
  }
}

class _StepperBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StepperBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cardHigh,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _BarChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _BarChip({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.goldContainer : AppColors.surface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: isSelected ? AppColors.gold : AppColors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.labelSm.copyWith(
            color: isSelected ? AppColors.gold : AppColors.textMuted,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 10,
          ),
        ),
      ),
    );
  }
}
