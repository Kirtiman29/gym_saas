/// Strongly typed data model for exercises in the master biomechanics catalog
/// 100% offline and standalone adhering to ARCHITECTURE_RULES_100K.md
library;

class ExerciseDetail {
  final String id;
  final String name;
  final String category; // 'Chest', 'Back', 'Shoulders', 'Arms', 'Legs', 'Core'
  final String primaryMuscle;
  final List<String> secondaryMuscles;
  final String equipment; // 'Barbell', 'Dumbbell', 'Cable', 'Machine', 'Bodyweight'
  final String difficulty; // 'Beginner', 'Intermediate', 'Advanced'
  final String mechanics; // 'Compound', 'Isolation', 'Static'
  final String activationCue;
  final List<String> setupSteps;
  final List<String> executionSteps;
  final List<String> commonMistakes;
  final String targetSetsRecommendation;
  final String? gifUrl;

  const ExerciseDetail({
    required this.id,
    required this.name,
    required this.category,
    required this.primaryMuscle,
    required this.secondaryMuscles,
    required this.equipment,
    required this.difficulty,
    required this.mechanics,
    required this.activationCue,
    required this.setupSteps,
    required this.executionSteps,
    required this.commonMistakes,
    this.targetSetsRecommendation = '3-4 Sets × 8-12 Reps',
    this.gifUrl,
  });
}
