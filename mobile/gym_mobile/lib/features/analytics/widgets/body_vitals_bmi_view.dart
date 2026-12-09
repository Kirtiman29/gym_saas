import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';

/// Luxury Obsidian Biometric Vault & Interactive Semi-Circle BMI / Metabolic Calculator
class BodyVitalsBmiView extends StatefulWidget {
  const BodyVitalsBmiView({super.key});

  @override
  State<BodyVitalsBmiView> createState() => _BodyVitalsBmiViewState();
}

class _BodyVitalsBmiViewState extends State<BodyVitalsBmiView>
    with SingleTickerProviderStateMixin {
  // Independent per-field unit flags (also synced by top Metric/Imperial toggle)
  bool _heightInCm = true;
  bool _weightInKg = true;

  // Stored values in Metric
  late double _heightCm;
  late double _weightKg;
  int _age = 26;
  bool _isMale = true;
  double _activityFactor = 1.55; // Moderate 3-5x/wk gym training
  bool _isSaved = false;

  late final TextEditingController _heightCmController;
  late final TextEditingController _heightFtController;
  late final TextEditingController _heightInController;
  late final TextEditingController _weightController;
  late final TextEditingController _ageController;

  // Semi-Circle Arrow Sweep Animation
  late AnimationController _arrowAnimController;
  late Animation<double> _arrowAnimation;
  double _startBmi = 15.0;
  double _targetBmi = 22.0;
  double _currentAnimatedBmi = 22.0;
  bool _hasCalculated = true; // Initially shows saved profile calculation

  @override
  void initState() {
    super.initState();
    final profile = HiveService.getUserProfile();
    _heightCm = ((profile['height_cm'] as num?)?.toDouble() ?? 178.0).clamp(100.0, 250.0);
    _weightKg = ((profile['weight_kg'] as num?)?.toDouble() ?? 72.0).clamp(25.0, 250.0);
    _age = ((profile['age'] as num?)?.toInt() ?? 26).clamp(12, 95);
    _isMale = (profile['gender'] as String? ?? 'male').toLowerCase() != 'female';

    _heightCmController = TextEditingController();
    _heightFtController = TextEditingController();
    _heightInController = TextEditingController();
    _weightController = TextEditingController();
    _ageController = TextEditingController(text: '$_age');
    _syncControllersFromMetric();

    final initialBmi = _computeRawBmi(_heightCm, _weightKg);
    _targetBmi = initialBmi;
    _currentAnimatedBmi = initialBmi;
    _startBmi = 15.0;

    _arrowAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _arrowAnimation = CurvedAnimation(
      parent: _arrowAnimController,
      curve: Curves.easeOutBack,
    )..addListener(() {
      setState(() {
        _currentAnimatedBmi = _startBmi + (_targetBmi - _startBmi) * _arrowAnimation.value;
      });
    });

    // Run initial sweep on load so arrow moves into place smoothly
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _arrowAnimController.forward();
      }
    });
  }

  void _syncControllersFromMetric() {
    _heightCmController.text = _heightCm.round().toString();
    final totalInches = (_heightCm / 2.54).round();
    final feet = totalInches ~/ 12;
    final inches = totalInches % 12;
    _heightFtController.text = '$feet';
    _heightInController.text = '$inches';
    _weightController.text = _weightInKg
        ? _weightKg.toStringAsFixed(1)
        : (_weightKg * 2.20462).toStringAsFixed(1);
    _ageController.text = '$_age';
  }

  void _onMetricHeightChanged(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) return;
    setState(() {
      _heightCm = parsed.clamp(100.0, 250.0);
      _isSaved = false;
    });
  }

  void _onImperialHeightChanged() {
    final ft = int.tryParse(_heightFtController.text.trim()) ?? 0;
    final inch = double.tryParse(_heightInController.text.trim()) ?? 0.0;
    final totalCm = ((ft * 12) + inch) * 2.54;
    if (totalCm <= 0) return;
    setState(() {
      _heightCm = totalCm.clamp(100.0, 250.0);
      _isSaved = false;
    });
  }

  void _onWeightChanged(String value) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) return;
    final kg = _weightInKg ? parsed : (parsed / 2.20462);
    setState(() {
      _weightKg = kg.clamp(25.0, 250.0);
      _isSaved = false;
    });
  }

  void _onAgeChanged(String value) {
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed <= 0) return;
    setState(() {
      _age = parsed.clamp(12, 95);
      _isSaved = false;
    });
  }

  void _switchUnitSystem(int system) {
    final wantMetric = system == 0;
    if (_heightInCm == wantMetric && _weightInKg == wantMetric) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _heightInCm = wantMetric;
      _weightInKg = wantMetric;
      _syncControllersFromMetric();
    });
  }

  void _setHeightUnit(bool inCm) {
    if (_heightInCm == inCm) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _heightInCm = inCm;
      _syncControllersFromMetric();
    });
  }

  void _setWeightUnit(bool inKg) {
    if (_weightInKg == inKg) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _weightInKg = inKg;
      _syncControllersFromMetric();
    });
  }

  @override
  void dispose() {
    _heightCmController.dispose();
    _heightFtController.dispose();
    _heightInController.dispose();
    _weightController.dispose();
    _ageController.dispose();
    _arrowAnimController.dispose();
    super.dispose();
  }

  static double _computeRawBmi(double heightCm, double weightKg) {
    final hM = heightCm / 100.0;
    if (hM <= 0) return 22.0;
    return weightKg / (hM * hM);
  }

  // Trigger Arrow sweep calculation on button click
  void _calculateBmiWithArrow() {
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    final newTarget = _computeRawBmi(_heightCm, _weightKg);

    setState(() {
      _startBmi = 15.0; // Reset arrow to gauge zero/start so it visually sweeps up
      _targetBmi = newTarget;
      _currentAnimatedBmi = 15.0;
      _hasCalculated = false;
      _isSaved = false;
    });

    _arrowAnimController.reset();
    _arrowAnimController.forward().then((_) {
      if (mounted) {
        setState(() {
          _hasCalculated = true;
        });
      }
    });
  }

  // Live raw BMI property
  double get _bmi => _computeRawBmi(_heightCm, _weightKg);

  // BMR via Mifflin-St Jeor formula
  double get _bmr {
    if (_isMale) {
      return (10 * _weightKg) + (6.25 * _heightCm) - (5 * _age) + 5;
    } else {
      return (10 * _weightKg) + (6.25 * _heightCm) - (5 * _age) - 161;
    }
  }

  // TDEE = BMR * Activity Multiplier
  double get _tdee => _bmr * _activityFactor;

  // Ideal weight range based on normal BMI (18.5 - 24.9)
  double get _idealWeightMin {
    final h = _heightCm / 100.0;
    return 18.5 * (h * h);
  }

  double get _idealWeightMax {
    final h = _heightCm / 100.0;
    return 24.9 * (h * h);
  }

  // Water requirement in liters = weight * 0.035
  double get _recommendedWaterLiters => _weightKg * 0.035;

  String _getBmiCategory(double val) {
    if (val < 18.5) return 'UNDERWEIGHT';
    if (val < 25.0) return 'OPTIMAL (NORMAL)';
    if (val < 30.0) return 'OVERWEIGHT';
    return 'OBESE RANGE';
  }

  Color _getBmiColor(double val) {
    if (val < 18.5) return AppColors.cyanWater;
    if (val < 25.0) return AppColors.emeraldBright;
    if (val < 30.0) return AppColors.gold;
    return AppColors.crimson;
  }

  PillStyle _getPillStyle(double val) {
    if (val < 18.5) return PillStyle.cyan;
    if (val < 25.0) return PillStyle.emerald;
    if (val < 30.0) return PillStyle.gold;
    return PillStyle.crimson;
  }

  String _buildConciseStatusText(double bmi) {
    final unit = _weightInKg ? 'kg' : 'lbs';
    final factor = _weightInKg ? 1.0 : 2.20462;
    if (bmi < 18.5) {
      final delta = ((_idealWeightMin - _weightKg) * factor).clamp(0.1, 200.0);
      return 'Underweight • ~${delta.toStringAsFixed(1)} $unit below healthy range';
    }
    if (bmi < 25.0) {
      return 'Normal • Right in your healthy weight range';
    }
    final delta = ((_weightKg - _idealWeightMax) * factor).clamp(0.1, 300.0);
    final label = bmi < 30.0 ? 'Overweight' : 'Obese';
    return '$label • ~${delta.toStringAsFixed(1)} $unit above healthy range';
  }

  Future<void> _saveToProfile() async {
    final profile = HiveService.getUserProfile();
    profile['height_cm'] = _heightCm.round();
    profile['weight_kg'] = double.parse(_weightKg.toStringAsFixed(1));
    profile['age'] = _age;
    profile['gender'] = _isMale ? 'male' : 'female';
    profile['tdee_kcal'] = _tdee.round();

    setState(() {
      _isSaved = true;
    });

    await HiveService.saveUserProfile(profile);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.cardHigh,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppColors.gold, width: 1),
          ),
          content: Row(
            children: [
              const Icon(LucideIcons.checkCheck, size: 18, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Vitals Saved: ${_weightKg.toStringAsFixed(1)} kg • BMI ${_bmi.toStringAsFixed(1)} • TDEE ${_tdee.round()} kcal',
                  style: AppTypography.bodySm.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final weeklyMetrics = HiveService.getLast7DaysMetrics();

    final activeColor = _getBmiColor(_currentAnimatedBmi);
    final activeCategory = _getBmiCategory(_currentAnimatedBmi);
    final activePillStyle = _getPillStyle(_currentAnimatedBmi);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // 1. Metric / Imperial Unit Toggle & Gender
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchUnitSystem(0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: (_heightInCm && _weightInKg) ? AppColors.gold : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'METRIC (KG/CM)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: (_heightInCm && _weightInKg) ? Colors.black : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchUnitSystem(1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: (!_heightInCm && !_weightInKg) ? AppColors.gold : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'IMPERIAL (LBS/FT)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: (!_heightInCm && !_weightInKg) ? Colors.black : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Gender Selector
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _isMale = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isMale ? AppColors.gold.withValues(alpha: 0.25) : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _isMale ? AppColors.gold : Colors.transparent),
                      ),
                      child: Text(
                        '♂ M',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: _isMale ? AppColors.gold : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _isMale = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: !_isMale ? AppColors.gold.withValues(alpha: 0.25) : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: !_isMale ? AppColors.gold : Colors.transparent),
                      ),
                      child: Text(
                        '♀ F',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: !_isMale ? AppColors.gold : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 2. Semi-Circle BMI Hero Gauge Card with Animated Arrow
        AurumCard(
          borderColor: activeColor.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(LucideIcons.gauge, size: 15, color: activeColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Body Mass Index (BMI)',
                              style: AppTypography.headlineSm.copyWith(fontSize: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: AnimatedOpacity(
                        opacity: _hasCalculated ? 1.0 : 0.4,
                        duration: const Duration(milliseconds: 300),
                        child: AurumPill(label: activeCategory, style: activePillStyle),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Custom Canvas Semi-Circle Gauge with Sweep Arrow
              SizedBox(
                height: 165,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BmiSemiCircleGaugePainter(
                    needleBmi: _currentAnimatedBmi,
                    activeColor: activeColor,
                  ),
                ),
              ),

              // Minimal 4-Color Zone Legend (matches gauge arcs)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _BmiZoneLegendChip(
                        color: AppColors.cyanWater,
                        label: 'Under',
                        isActive: _currentAnimatedBmi < 18.5,
                      ),
                      const SizedBox(width: 6),
                      _BmiZoneLegendChip(
                        color: AppColors.emeraldBright,
                        label: 'Normal',
                        isActive: _currentAnimatedBmi >= 18.5 && _currentAnimatedBmi < 25.0,
                      ),
                      const SizedBox(width: 6),
                      _BmiZoneLegendChip(
                        color: AppColors.gold,
                        label: 'Over',
                        isActive: _currentAnimatedBmi >= 25.0 && _currentAnimatedBmi < 30.0,
                      ),
                      const SizedBox(width: 6),
                      _BmiZoneLegendChip(
                        color: AppColors.crimson,
                        label: 'Obese',
                        isActive: _currentAnimatedBmi >= 30.0,
                      ),
                    ],
                  ),
                ),
              ),

              // Animated BMI Value Display
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _currentAnimatedBmi.toStringAsFixed(1),
                      style: AppTypography.metricHero.copyWith(
                        color: activeColor,
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'BMI',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: activeColor.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Concise, plain-language status message with weight delta
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  _buildConciseStatusText(_currentAnimatedBmi),
                  style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 14),

              // Healthy Weight Range Callout
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.cardHigh,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.info, size: 14, color: AppColors.gold),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _weightInKg
                            ? 'Healthy Weight: ${_idealWeightMin.toStringAsFixed(1)} – ${_idealWeightMax.toStringAsFixed(1)} kg'
                            : 'Healthy Weight: ${(_idealWeightMin * 2.20462).toStringAsFixed(0)} – ${(_idealWeightMax * 2.20462).toStringAsFixed(0)} lbs',
                        style: const TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Minimal Direct-Entry Body Vitals Card (No Sliders)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Body Vitals',
                      style: AppTypography.headlineSm,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'DIRECT ENTRY',
                    style: AppTypography.labelSm.copyWith(
                      fontSize: 9,
                      color: AppColors.gold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('Enter your height, body weight, and age.', style: AppTypography.bodySm),
              const SizedBox(height: 16),

              // Height & Body Weight Direct Inputs (with inline cm/ft & kg/lbs switches)
              Row(
                children: [
                  Expanded(
                    child: _heightInCm
                        ? _MinimalVitalInputField(
                            key: const Key('height_cm_input'),
                            label: 'HEIGHT',
                            unit: 'cm',
                            icon: LucideIcons.ruler,
                            accentColor: AppColors.gold,
                            controller: _heightCmController,
                            allowDecimal: false,
                            onChanged: _onMetricHeightChanged,
                            unitToggle: _InlineUnitToggle(
                              firstLabel: 'cm',
                              secondLabel: 'ft',
                              firstSelected: true,
                              accentColor: AppColors.gold,
                              onSelectFirst: () => _setHeightUnit(true),
                              onSelectSecond: () => _setHeightUnit(false),
                            ),
                          )
                        : _ImperialHeightInputField(
                            ftController: _heightFtController,
                            inController: _heightInController,
                            onChanged: _onImperialHeightChanged,
                            unitToggle: _InlineUnitToggle(
                              firstLabel: 'cm',
                              secondLabel: 'ft',
                              firstSelected: false,
                              accentColor: AppColors.gold,
                              onSelectFirst: () => _setHeightUnit(true),
                              onSelectSecond: () => _setHeightUnit(false),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MinimalVitalInputField(
                      key: const Key('weight_input'),
                      label: 'WEIGHT',
                      unit: _weightInKg ? 'kg' : 'lbs',
                      icon: LucideIcons.scale,
                      accentColor: AppColors.emeraldBright,
                      controller: _weightController,
                      allowDecimal: true,
                      onChanged: _onWeightChanged,
                      unitToggle: _InlineUnitToggle(
                        firstLabel: 'kg',
                        secondLabel: 'lbs',
                        firstSelected: _weightInKg,
                        accentColor: AppColors.emeraldBright,
                        onSelectFirst: () => _setWeightUnit(true),
                        onSelectSecond: () => _setWeightUnit(false),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Age Input & Training Intensity Selector
              Row(
                children: [
                  Expanded(
                    child: _MinimalVitalInputField(
                      key: const Key('age_input'),
                      label: 'AGE',
                      unit: 'yrs',
                      icon: LucideIcons.calendar,
                      accentColor: AppColors.textPrimary,
                      controller: _ageController,
                      allowDecimal: false,
                      onChanged: _onAgeChanged,
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Training Intensity Multiplier
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'INTENSITY',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 4),
                          DropdownButton<double>(
                            value: _activityFactor,
                            isDense: true,
                            isExpanded: true,
                            underline: const SizedBox(),
                            dropdownColor: AppColors.cardHigh,
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            items: const [
                              DropdownMenuItem(value: 1.2, child: Text('Light (1-2x/wk)')),
                              DropdownMenuItem(value: 1.55, child: Text('Moderate (3-5x)')),
                              DropdownMenuItem(value: 1.725, child: Text('Heavy (6-7x)')),
                              DropdownMenuItem(value: 1.9, child: Text('Athlete (2x/day)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _activityFactor = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Calculate BMI Action Button (Arrow sweeps smoothly on tap)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _calculateBmiWithArrow,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardHigh,
                    foregroundColor: AppColors.gold,
                    elevation: 0,
                    side: const BorderSide(color: AppColors.gold, width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(LucideIcons.gauge, size: 17, color: AppColors.gold),
                  label: const Text(
                    'Calculate BMI',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.gold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Save to Profile Button
              AurumGoldButton(
                label: 'Save Vitals to Athlete Profile',
                icon: LucideIcons.save,
                onPressed: _saveToProfile,
              ),
              if (_isSaved) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.emeraldBright),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.checkCheck, size: 16, color: AppColors.emeraldBright),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Vitals synchronized with Athlete Profile!',
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.emeraldBright,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Metabolic Engine Diagnostics (TDEE, BMR, Hydration)
        AurumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.flame, size: 16, color: AppColors.gold),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Metabolic Engine (TDEE & BMR)',
                      style: AppTypography.headlineSm,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Estimated daily energy burn and caloric equilibrium.', style: AppTypography.bodySm),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _MetabolicTile(
                      label: 'TDEE MAINTENANCE',
                      value: '${_tdee.round()}',
                      unit: 'kcal/day',
                      subtext: 'Daily expenditure',
                      accentColor: AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetabolicTile(
                      label: 'BMR (BASAL RATE)',
                      value: '${_bmr.round()}',
                      unit: 'kcal',
                      subtext: 'Resting energy cost',
                      accentColor: AppColors.cyanWater,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _MetabolicTile(
                      label: 'HYDRATION TARGET',
                      value: _recommendedWaterLiters.toStringAsFixed(1),
                      unit: 'L/day',
                      subtext: 'Biomechanics baseline',
                      accentColor: AppColors.emeraldBright,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetabolicTile(
                      label: 'CLEAN BULK TARGET',
                      value: '${(_tdee + 300).round()}',
                      unit: 'kcal/day',
                      subtext: '+300 kcal hypertrophy',
                      accentColor: AppColors.goldLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. 7-Day Step Cadence Integration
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
                        const Icon(LucideIcons.footprints, size: 16, color: AppColors.emeraldBright),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Weekly Step Cadence',
                            style: AppTypography.headlineSm,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(weeklyMetrics.fold<int>(0, (sum, m) => sum + ((m['steps'] as num?)?.toInt() ?? 0)) / (weeklyMetrics.isEmpty ? 1 : weeklyMetrics.length)).round()} avg/day',
                    style: const TextStyle(fontSize: 10, color: AppColors.emeraldBright, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Real-time step volume logged locally by your pedometer sensor.', style: AppTypography.bodySm),
              const SizedBox(height: 16),

              // 7 Bars for 7 days
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: weeklyMetrics.map((dayMap) {
                  final steps = (dayMap['steps'] as num?)?.toInt() ?? 0;
                  final dayDate = dayMap['date'] as String? ?? '';
                  final dayLabel = dayDate.length >= 10 ? dayDate.substring(8, 10) : '—';
                  const maxSteps = 12000.0;
                  final fraction = (steps / maxSteps).clamp(0.08, 1.0);

                  return Column(
                    children: [
                      Text(
                        steps > 0 ? '${(steps / 1000).toStringAsFixed(1)}k' : '0',
                        style: const TextStyle(fontSize: 8.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 28,
                        height: 70 * fraction,
                        decoration: BoxDecoration(
                          color: steps >= 10000 ? AppColors.gold : AppColors.emeraldBright,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dayLabel,
                        style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// Custom Canvas Painter for Semi-Circle Speedometer Arc Gauge with Animated Pointer Needle
class _BmiSemiCircleGaugePainter extends CustomPainter {
  final double needleBmi; // Current animated BMI (15.0 to 35.0)
  final Color activeColor;

  _BmiSemiCircleGaugePainter({
    required this.needleBmi,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height - 18;
    final center = Offset(cx, cy);
    final radius = math.min((size.width / 2) - 42, 108.0);
    const strokeWidth = 11.0;

    // 1. Dark background track arc
    final bgPaint = Paint()
      ..color = const Color(0xFF161D28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      bgPaint,
    );

    // 2. Colored Arc Segments:
    // 15.0 to 18.5 (Cyan - Underweight)
    // 18.5 to 24.9 (Emerald - Normal)
    // 24.9 to 29.9 (Gold - Overweight)
    // 29.9 to 35.0 (Crimson - Obese)
    final segments = [
      _GaugeSegment(color: AppColors.cyanWater, minBmi: 15.0, maxBmi: 18.5),
      _GaugeSegment(color: AppColors.emeraldBright, minBmi: 18.5, maxBmi: 24.9),
      _GaugeSegment(color: AppColors.gold, minBmi: 24.9, maxBmi: 29.9),
      _GaugeSegment(color: AppColors.crimson, minBmi: 29.9, maxBmi: 35.0),
    ];

    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final startFrac = (seg.minBmi - 15.0) / 20.0;
      final endFrac = (seg.maxBmi - 15.0) / 20.0;
      final startAngle = math.pi + (startFrac * math.pi);
      final sweepAngle = (endFrac - startFrac) * math.pi;

      final segPaint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = (i == 0 || i == segments.length - 1) ? StrokeCap.round : StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        segPaint,
      );
    }

    // 3. Tick Marks at Boundaries (18.5, 24.9, 29.9)
    final tickPaint = Paint()
      ..color = const Color(0xFF0C1017)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final boundaryBmis = [18.5, 24.9, 29.9];
    for (final tv in boundaryBmis) {
      final frac = (tv - 15.0) / 20.0;
      final angle = math.pi + (frac * math.pi);
      final p1 = center + Offset((radius - strokeWidth / 2 - 2) * math.cos(angle), (radius - strokeWidth / 2 - 2) * math.sin(angle));
      final p2 = center + Offset((radius + strokeWidth / 2 + 2) * math.cos(angle), (radius + strokeWidth / 2 + 2) * math.sin(angle));
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 4. Arc Boundary Numerical Text Labels (clamped within canvas width to avoid edge clipping)
    final labels = [
      _LabelData(text: '<18.5', angle: math.pi + 0.08, color: AppColors.cyanWater),
      _LabelData(text: '18.5–24.9', angle: math.pi + (0.33 * math.pi), color: AppColors.emeraldBright),
      _LabelData(text: '25–29.9', angle: math.pi + (0.65 * math.pi), color: AppColors.gold),
      _LabelData(text: '30+', angle: 2 * math.pi - 0.08, color: AppColors.crimson),
    ];

    for (final ld in labels) {
      final tp = TextPainter(
        text: TextSpan(
          text: ld.text,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: ld.color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final labelRadius = radius + 17;
      final rawX = center.dx + labelRadius * math.cos(ld.angle) - (tp.width / 2);
      final maxX = math.max(4.0, size.width - tp.width - 4.0);
      final lx = rawX.clamp(4.0, maxX).toDouble();
      final ly = center.dy + labelRadius * math.sin(ld.angle) - (tp.height / 2);
      tp.paint(canvas, Offset(lx, ly));
    }

    // 5. Arrow Pointer Needle
    final clampedBmi = needleBmi.clamp(15.0, 35.0);
    final needleFrac = (clampedBmi - 15.0) / 20.0;
    final needleAngle = math.pi + (needleFrac * math.pi);
    final needleLength = radius - 14;

    final tip = center + Offset(needleLength * math.cos(needleAngle), needleLength * math.sin(needleAngle));

    const baseWidth = 5.0;
    final perpAngle = needleAngle + (math.pi / 2);
    final base1 = center + Offset(baseWidth * math.cos(perpAngle), baseWidth * math.sin(perpAngle));
    final base2 = center - Offset(baseWidth * math.cos(perpAngle), baseWidth * math.sin(perpAngle));

    final needlePath = Path()
      ..moveTo(base1.dx, base1.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(base2.dx, base2.dy)
      ..close();

    // Subtle drop shadow for needle depth
    canvas.drawShadow(needlePath, Colors.black, 4.0, true);

    // Glowing Needle fill
    final needlePaint = Paint()
      ..shader = LinearGradient(
        colors: [Colors.white, activeColor],
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
      ).createShader(Rect.fromPoints(center, tip))
      ..style = PaintingStyle.fill;
    canvas.drawPath(needlePath, needlePaint);

    final needleBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(needlePath, needleBorder);

    // 6. Central Hub Pivot
    final hubOuter = Paint()
      ..color = const Color(0xFF0C1017)
      ..style = PaintingStyle.fill;
    final hubBorder = Paint()
      ..color = AppColors.gold
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final hubInner = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 13, hubOuter);
    canvas.drawCircle(center, 13, hubBorder);
    canvas.drawCircle(center, 5.0, hubInner);
  }

  @override
  bool shouldRepaint(covariant _BmiSemiCircleGaugePainter oldDelegate) {
    return oldDelegate.needleBmi != needleBmi || oldDelegate.activeColor != activeColor;
  }
}

class _GaugeSegment {
  final Color color;
  final double minBmi;
  final double maxBmi;

  _GaugeSegment({required this.color, required this.minBmi, required this.maxBmi});
}

class _LabelData {
  final String text;
  final double angle;
  final Color color;

  _LabelData({required this.text, required this.angle, required this.color});
}

class _MetabolicTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final String subtext;
  final Color accentColor;

  const _MetabolicTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.subtext,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 8.5, color: AppColors.textMuted, fontWeight: FontWeight.w800),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: AppTypography.headlineSm.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: const TextStyle(fontSize: 9, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 1),
          Text(
            subtext,
            style: const TextStyle(fontSize: 8.5, color: AppColors.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _MinimalVitalInputField extends StatelessWidget {
  final String label;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final TextEditingController controller;
  final bool allowDecimal;
  final ValueChanged<String> onChanged;
  final Widget? unitToggle;

  const _MinimalVitalInputField({
    super.key,
    required this.label,
    required this.unit,
    required this.icon,
    required this.accentColor,
    required this.controller,
    required this.allowDecimal,
    required this.onChanged,
    this.unitToggle,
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
            children: [
              Icon(icon, size: 12, color: accentColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unitToggle != null) ...[
                const SizedBox(width: 4),
                unitToggle!,
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      allowDecimal ? RegExp(r'^\d{0,3}(\.\d{0,1})?') : RegExp(r'^\d{0,3}'),
                    ),
                  ],
                  onChanged: onChanged,
                  style: AppTypography.metricMd.copyWith(
                    color: accentColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    enabledBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImperialHeightInputField extends StatelessWidget {
  final TextEditingController ftController;
  final TextEditingController inController;
  final VoidCallback onChanged;
  final Widget unitToggle;

  const _ImperialHeightInputField({
    required this.ftController,
    required this.inController,
    required this.onChanged,
    required this.unitToggle,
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
            children: [
              const Icon(LucideIcons.ruler, size: 12, color: AppColors.gold),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'HEIGHT',
                  style: TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              unitToggle,
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('height_ft_input'),
                  controller: ftController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,1}'))],
                  onChanged: (_) => onChanged(),
                  style: AppTypography.metricMd.copyWith(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                ),
              ),
              const Text(
                'ft',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('height_in_input'),
                  controller: inController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}'))],
                  onChanged: (_) => onChanged(),
                  style: AppTypography.metricMd.copyWith(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                ),
              ),
              const Text(
                'in',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineUnitToggle extends StatelessWidget {
  final String firstLabel;
  final String secondLabel;
  final bool firstSelected;
  final Color accentColor;
  final VoidCallback onSelectFirst;
  final VoidCallback onSelectSecond;

  const _InlineUnitToggle({
    required this.firstLabel,
    required this.secondLabel,
    required this.firstSelected,
    required this.accentColor,
    required this.onSelectFirst,
    required this.onSelectSecond,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onSelectFirst,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: firstSelected ? accentColor.withValues(alpha: 0.22) : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                firstLabel,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: firstSelected ? accentColor : AppColors.textMuted,
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: onSelectSecond,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: !firstSelected ? accentColor.withValues(alpha: 0.22) : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                secondLabel,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: !firstSelected ? accentColor : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BmiZoneLegendChip extends StatelessWidget {
  final Color color;
  final String label;
  final bool isActive;

  const _BmiZoneLegendChip({
    required this.color,
    required this.label,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: isActive ? color.withValues(alpha: 0.55) : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              color: isActive ? color : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
