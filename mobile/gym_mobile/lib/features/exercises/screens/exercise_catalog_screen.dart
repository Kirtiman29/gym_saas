import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../data/master_exercise_catalog.dart';
import '../models/exercise_detail.dart';
import '../widgets/exercise_detail_sheet.dart';

class ExerciseCatalogScreen extends StatefulWidget {
  const ExerciseCatalogScreen({super.key});

  @override
  State<ExerciseCatalogScreen> createState() => _ExerciseCatalogScreenState();
}

class _ExerciseCatalogScreenState extends State<ExerciseCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _selectedEquipment = 'All Equipment';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ExerciseDetail> get _filteredExercises {
    return MasterExerciseCatalog.search(
      query: _searchController.text,
      category: _selectedCategory,
      equipment: _selectedEquipment,
    );
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedCategory = 'All';
      _selectedEquipment = 'All Equipment';
    });
  }

  @override
  Widget build(BuildContext context) {
    final exercises = _filteredExercises;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        title: Text('Exercise Library', style: AppTypography.headlineMd),
        actions: [
          if (_searchController.text.isNotEmpty ||
              _selectedCategory != 'All' ||
              _selectedEquipment != 'All Equipment')
            IconButton(
              icon: const Icon(LucideIcons.filterX, size: 20, color: AppColors.gold),
              tooltip: 'Reset Filters',
              onPressed: _clearFilters,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // Subtitle / Manifesto
          Text(
            'Master catalog with 3D biomechanics & activation cues.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: 16),

          // 1. Search Bar
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              style: AppTypography.bodySm.copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search 28+ exercises, muscles, cues...',
                hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                prefixIcon: const Icon(LucideIcons.search, size: 18, color: AppColors.textMuted),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16, color: AppColors.textMuted),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Primary Muscle Group Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: MasterExerciseCatalog.categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: AurumPill(
                    label: cat == 'All' ? 'All Muscles' : cat,
                    isSelected: isSelected,
                    onTap: () => setState(() => _selectedCategory = cat),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // 3. Equipment Filter Chips (Secondary)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: MasterExerciseCatalog.equipmentTypes.map((eq) {
                final isSelected = _selectedEquipment == eq;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => setState(() => _selectedEquipment = eq),
                    borderRadius: BorderRadius.circular(9999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.goldContainer : AppColors.surface,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: isSelected ? AppColors.gold : AppColors.cardBorder,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        eq,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? AppColors.gold : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Results Header & Count
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${exercises.length} EXERCISES FOUND',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textMuted,
                    letterSpacing: 1.0,
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_selectedCategory != 'All' || _selectedEquipment != 'All Equipment')
                Text(
                  'Filtered by: $_selectedCategory • $_selectedEquipment',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.gold,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // 5. Exercise Cards List or Empty State
          if (exercises.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  const Icon(LucideIcons.searchX, size: 40, color: AppColors.textMuted),
                  const SizedBox(height: 12),
                  Text(
                    'No exercises match your search',
                    style: AppTypography.headlineSm,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try adjusting keywords or clearing category/equipment filters.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _clearFilters,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.cardHigh,
                      foregroundColor: AppColors.gold,
                      side: const BorderSide(color: AppColors.gold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Reset All Filters'),
                  ),
                ],
              ),
            )
          else
            ...exercises.map((exercise) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => ExerciseDetailSheet.show(context, exercise),
                  borderRadius: BorderRadius.circular(16),
                  child: AurumCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tags Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  AurumPill(
                                    label: exercise.category.toUpperCase(),
                                    style: PillStyle.emerald,
                                  ),
                                  AurumPill(
                                    label: exercise.equipment.toUpperCase(),
                                    style: PillStyle.gold,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Exercise Title
                        Text(exercise.name, style: AppTypography.headlineSm),
                        const SizedBox(height: 4),

                        // Primary Muscle
                        Text(
                          'Primary: ${exercise.primaryMuscle}',
                          style: AppTypography.bodySm.copyWith(color: AppColors.emerald),
                        ),
                        const SizedBox(height: 10),

                        // Biomechanical Cue Callout Preview
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.sparkles, size: 13, color: AppColors.gold),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '"${exercise.activationCue}"',
                                  style: AppTypography.bodySm.copyWith(
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
