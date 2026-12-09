import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../exercises/data/master_exercise_catalog.dart';
import '../../exercises/models/exercise_detail.dart';
import '../models/workout_models.dart';

/// Bottom sheet builder for creating a Custom Workout template offline in Hive.
/// Returns the created [WorkoutDay] if the user chooses to save & start immediately.
class CustomWorkoutBuilderSheet extends StatefulWidget {
  const CustomWorkoutBuilderSheet({super.key});

  @override
  State<CustomWorkoutBuilderSheet> createState() => _CustomWorkoutBuilderSheetState();
}

class _CustomWorkoutBuilderSheetState extends State<CustomWorkoutBuilderSheet> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customExerciseController = TextEditingController();

  final List<_DraftExercise> _selectedExercises = [];
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _titleController.dispose();
    _searchController.dispose();
    _customExerciseController.dispose();
    super.dispose();
  }

  List<ExerciseDetail> get _catalogExercises {
    return MasterExerciseCatalog.search(
      query: _searchController.text,
      category: _selectedCategory,
    );
  }

  void _toggleCatalogExercise(ExerciseDetail detail) {
    final existingIdx = _selectedExercises.indexWhere((e) => e.name == detail.name);
    setState(() {
      if (existingIdx >= 0) {
        _selectedExercises.removeAt(existingIdx);
      } else {
        _selectedExercises.add(
          _DraftExercise(
            id: detail.id,
            name: detail.name,
            targetMuscle: detail.category,
            equipment: detail.equipment,
            targetSets: 3,
            targetReps: '8-12',
          ),
        );
      }
    });
  }

  void _addCustomExerciseName() {
    final name = _customExerciseController.text.trim();
    if (name.isEmpty) return;
    if (_selectedExercises.any((e) => e.name.toLowerCase() == name.toLowerCase())) {
      _customExerciseController.clear();
      return;
    }
    setState(() {
      _selectedExercises.add(
        _DraftExercise(
          id: 'custom_ex_${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          targetMuscle: 'Custom',
          equipment: 'Custom',
          targetSets: 3,
          targetReps: '8-12',
        ),
      );
      _customExerciseController.clear();
    });
  }

  Future<void> _saveWorkout({required bool startNow}) async {
    if (_selectedExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least 1 exercise to save your workout.')),
      );
      return;
    }

    final title = _titleController.text.trim().isEmpty
        ? 'Custom Gym Session'
        : _titleController.text.trim();
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final muscles = _selectedExercises.map((e) => e.targetMuscle).toSet().toList();

    final workoutMap = <String, dynamic>{
      'id': id,
      'title': title,
      'target_muscles': muscles,
      'estimated_minutes': _selectedExercises.length * 10,
      'created_at': DateTime.now().toIso8601String(),
      'exercises': _selectedExercises.map((e) => e.toJson()).toList(),
    };

    await HiveService.saveCustomWorkout(workoutMap);
    if (!mounted) return;

    if (startNow) {
      final workoutDay = WorkoutDay(
        id: id,
        programId: 'custom_workout',
        dayTitle: title,
        focusDescription: muscles.join(' • '),
        targetMuscles: muscles,
        estimatedMinutes: _selectedExercises.length * 10,
        exercises: _selectedExercises.map((e) => e.toWorkoutExercise()).toList(),
      );
      Navigator.of(context).pop(workoutDay);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final catalog = _catalogExercises;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.84,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Build Custom Workout',
                      style: AppTypography.headlineMd,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_selectedExercises.length} selected',
                    style: AppTypography.labelSm.copyWith(color: AppColors.gold),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Workout Title Input
              TextField(
                controller: _titleController,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Workout Name (e.g. Push Day, Arms & Core)',
                  hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.gold),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Quick add custom exercise name
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customExerciseController,
                      style: AppTypography.bodySm.copyWith(color: AppColors.textPrimary),
                      onSubmitted: (_) => _addCustomExerciseName(),
                      decoration: InputDecoration(
                        hintText: 'Or type custom exercise name...',
                        hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.cardBorder),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _addCustomExerciseName,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Add'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Selected Exercises Chips with Sets Control
              if (_selectedExercises.isNotEmpty) ...[
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedExercises.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final ex = _selectedExercises[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.cardHigh,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderGold),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  ex.name,
                                  style: AppTypography.labelSm.copyWith(color: AppColors.textPrimary),
                                ),
                                Text(
                                  '${ex.targetSets} sets × ${ex.targetReps}',
                                  style: AppTypography.bodySm.copyWith(fontSize: 10, color: AppColors.gold),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => setState(() {
                                ex.targetSets = (ex.targetSets % 6) + 1;
                              }),
                              child: const Icon(LucideIcons.repeat, size: 14, color: AppColors.gold),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => setState(() => _selectedExercises.removeAt(index)),
                              child: const Icon(LucideIcons.x, size: 14, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Search & Filter Catalog
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: AppTypography.bodySm.copyWith(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search exercise library...',
                  hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                  prefixIcon: const Icon(LucideIcons.search, size: 16, color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.cardBorder),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Category Chips
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: MasterExerciseCatalog.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, i) {
                    final cat = MasterExerciseCatalog.categories[i];
                    final selected = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                      labelStyle: AppTypography.labelSm.copyWith(
                        fontSize: 10,
                        color: selected ? AppColors.canvas : AppColors.textSecondary,
                      ),
                      selectedColor: AppColors.gold,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: selected ? AppColors.gold : AppColors.cardBorder),
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),

              // Catalog Exercise Picker
              Expanded(
                child: ListView.builder(
                  itemCount: catalog.length,
                  itemBuilder: (context, index) {
                    final item = catalog[index];
                    final isSelected = _selectedExercises.any((e) => e.name == item.name);
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      onTap: () => _toggleCatalogExercise(item),
                      leading: Icon(
                        isSelected ? LucideIcons.checkCircle2 : LucideIcons.circle,
                        size: 18,
                        color: isSelected ? AppColors.gold : AppColors.textMuted,
                      ),
                      title: Text(
                        item.name,
                        style: AppTypography.bodyMd.copyWith(
                          color: isSelected ? AppColors.gold : AppColors.textPrimary,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                      subtitle: Text(
                        '${item.category} • ${item.equipment}',
                        style: AppTypography.bodySm.copyWith(fontSize: 11),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => _saveWorkout(startNow: false),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Save Template'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AurumGoldButton(
                      label: 'Save & Start',
                      icon: LucideIcons.play,
                      onPressed: () => _saveWorkout(startNow: true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftExercise {
  final String id;
  final String name;
  final String targetMuscle;
  final String equipment;
  int targetSets;
  String targetReps;

  _DraftExercise({
    required this.id,
    required this.name,
    required this.targetMuscle,
    required this.equipment,
    required this.targetSets,
    required this.targetReps,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'target_muscle': targetMuscle,
    'equipment': equipment,
    'target_sets': targetSets,
    'target_reps': targetReps,
  };

  WorkoutExercise toWorkoutExercise() => WorkoutExercise(
    id: id,
    name: name,
    targetMuscle: targetMuscle,
    equipment: equipment,
    targetSets: targetSets,
    targetReps: targetReps,
  );
}
