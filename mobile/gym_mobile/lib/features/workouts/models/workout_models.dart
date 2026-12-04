/// Strongly typed data models for Workout Programs, Days, Exercises, Sets, and Live Sessions
/// Conforms to ARCHITECTURE_RULES_100K.md: 100% on-device Hive serializable
library;

class WorkoutProgram {
  final String id;
  final String title;
  final String subtitle;
  final String description;
  final String category; // 'Gym Split', 'Home', 'Dumbbells', 'Bodyweight'
  final int daysPerWeek;
  final int totalWeeks;
  final String difficulty; // 'Beginner', 'Intermediate', 'Advanced'
  final List<WorkoutDay> days;

  const WorkoutProgram({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.category,
    required this.daysPerWeek,
    required this.totalWeeks,
    required this.difficulty,
    required this.days,
  });
}

class WorkoutDay {
  final String id;
  final String programId;
  final String dayTitle;
  final String focusDescription;
  final List<String> targetMuscles;
  final int estimatedMinutes;
  final List<WorkoutExercise> exercises;

  const WorkoutDay({
    required this.id,
    required this.programId,
    required this.dayTitle,
    required this.focusDescription,
    required this.targetMuscles,
    required this.estimatedMinutes,
    required this.exercises,
  });
}

class WorkoutExercise {
  final String id;
  final String name;
  final String targetMuscle;
  final String equipment; // 'Barbell', 'Dumbbell', 'Cable', 'Bodyweight', 'Machine'
  final int targetSets;
  final String targetReps; // e.g. '8-10', '10-12', 'AMRAP'
  final int defaultRestSeconds;
  final String? previousBest; // e.g. '60kg x 10'
  final String cues; // Key biomechanical form cue

  const WorkoutExercise({
    required this.id,
    required this.name,
    required this.targetMuscle,
    required this.equipment,
    required this.targetSets,
    required this.targetReps,
    this.defaultRestSeconds = 90,
    this.previousBest,
    this.cues = 'Control the eccentric phase and squeeze at peak contraction.',
  });
}

class WorkoutSetRecord {
  final int setNumber;
  double weightKg;
  int reps;
  bool isCompleted;
  final String? previousHint;

  WorkoutSetRecord({
    required this.setNumber,
    this.weightKg = 0.0,
    this.reps = 0,
    this.isCompleted = false,
    this.previousHint,
  });

  Map<String, dynamic> toJson() => {
    'set_number': setNumber,
    'weight_kg': weightKg,
    'reps': reps,
    'is_completed': isCompleted,
    'previous_hint': previousHint,
  };

  factory WorkoutSetRecord.fromJson(Map<String, dynamic> json) => WorkoutSetRecord(
    setNumber: (json['set_number'] as num?)?.toInt() ?? 1,
    weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0.0,
    reps: (json['reps'] as num?)?.toInt() ?? 0,
    isCompleted: (json['is_completed'] as bool?) ?? false,
    previousHint: json['previous_hint'] as String?,
  );
}

class ActiveExerciseSession {
  final WorkoutExercise exercise;
  final List<WorkoutSetRecord> sets;

  ActiveExerciseSession({
    required this.exercise,
    required this.sets,
  });
}

class CompletedWorkoutSession {
  final String id;
  final String programId;
  final String dayTitle;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;
  final double totalVolumeKg;
  final int totalSets;
  final int totalReps;
  final List<Map<String, dynamic>> exerciseSummaries;

  const CompletedWorkoutSession({
    required this.id,
    required this.programId,
    required this.dayTitle,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
    required this.totalVolumeKg,
    required this.totalSets,
    required this.totalReps,
    required this.exerciseSummaries,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'program_id': programId,
    'day_title': dayTitle,
    'start_time': startTime.toIso8601String(),
    'end_time': endTime.toIso8601String(),
    'duration_seconds': durationSeconds,
    'total_volume_kg': totalVolumeKg,
    'total_sets': totalSets,
    'total_reps': totalReps,
    'exercise_summaries': exerciseSummaries,
  };

  factory CompletedWorkoutSession.fromJson(Map<String, dynamic> json) => CompletedWorkoutSession(
    id: json['id'] as String? ?? '',
    programId: json['program_id'] as String? ?? '',
    dayTitle: json['day_title'] as String? ?? 'Workout Session',
    startTime: DateTime.tryParse(json['start_time'] as String? ?? '') ?? DateTime.now(),
    endTime: DateTime.tryParse(json['end_time'] as String? ?? '') ?? DateTime.now(),
    durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
    totalVolumeKg: (json['total_volume_kg'] as num?)?.toDouble() ?? 0.0,
    totalSets: (json['total_sets'] as num?)?.toInt() ?? 0,
    totalReps: (json['total_reps'] as num?)?.toInt() ?? 0,
    exerciseSummaries: (json['exercise_summaries'] as List<dynamic>?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [],
  );
}
