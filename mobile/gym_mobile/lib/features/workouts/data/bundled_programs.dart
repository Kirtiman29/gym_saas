import '../models/workout_models.dart';

/// Pre-bundled 100% offline elite training splits adhering to ARCHITECTURE_RULES_100K.md
/// Zero cloud API dependencies, zero network requests, instant offline access.
class BundledPrograms {
  BundledPrograms._();

  // ----------------------------------------------------
  // PROGRAM 1: PUSH • PULL • LEGS (PPL) - 6 DAYS/WEEK
  // ----------------------------------------------------
  static final WorkoutProgram pushPullLegs = WorkoutProgram(
    id: 'ppl_hypertrophy',
    title: 'Push • Pull • Legs',
    subtitle: 'Hypertrophy & Progressive Overload',
    description: 'The golden standard 6-day split designed to maximize hypertrophy and athletic power through balanced push, pull, and leg days.',
    category: 'Gym Split',
    daysPerWeek: 6,
    totalWeeks: 8,
    difficulty: 'Intermediate',
    days: [
      // Day 1: Push Power (Matches Today's Focus Card!)
      const WorkoutDay(
        id: 'ppl_day_1_push',
        programId: 'ppl_hypertrophy',
        dayTitle: 'Push Power & Core',
        focusDescription: 'Heavy horizontal pressing, shoulder overhead power, and triceps isolation.',
        targetMuscles: ['Chest', 'Front Delts', 'Triceps'],
        estimatedMinutes: 50,
        exercises: [
          WorkoutExercise(
            id: 'ex_barbell_bench',
            name: 'Barbell Flat Bench Press',
            targetMuscle: 'Mid Chest',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '8-10',
            defaultRestSeconds: 90,
            previousBest: '65kg x 8',
            cues: 'Retract shoulder blades, arch upper back, touch lower chest.',
          ),
          WorkoutExercise(
            id: 'ex_incline_db_press',
            name: 'Incline Dumbbell Press',
            targetMuscle: 'Upper Chest',
            equipment: 'Dumbbell',
            targetSets: 3,
            targetReps: '10-12',
            defaultRestSeconds: 75,
            previousBest: '22kg x 10',
            cues: 'Set bench to 30 degrees, drive through elbows, full chest stretch.',
          ),
          WorkoutExercise(
            id: 'ex_db_lateral_raise',
            name: 'Dumbbell Lateral Raise',
            targetMuscle: 'Side Delts',
            equipment: 'Dumbbell',
            targetSets: 4,
            targetReps: '12-15',
            defaultRestSeconds: 60,
            previousBest: '10kg x 14',
            cues: 'Slight forward lean, lead with elbows, pause 0.5s at shoulder height.',
          ),
          WorkoutExercise(
            id: 'ex_cable_flyes',
            name: 'High-to-Low Cable Flyes',
            targetMuscle: 'Lower & Inner Chest',
            equipment: 'Cable',
            targetSets: 3,
            targetReps: '12-15',
            defaultRestSeconds: 60,
            previousBest: '15kg x 12',
            cues: 'Hug a tree motion, squeeze pecs tightly at bottom.',
          ),
          WorkoutExercise(
            id: 'ex_rope_pushdown',
            name: 'Triceps Rope Pushdown',
            targetMuscle: 'Lateral Triceps',
            equipment: 'Cable',
            targetSets: 3,
            targetReps: '10-12',
            defaultRestSeconds: 60,
            previousBest: '25kg x 11',
            cues: 'Keep elbows pinned to ribs, flare rope ends apart at lockout.',
          ),
        ],
      ),

      // Day 2: Pull Hypertrophy
      const WorkoutDay(
        id: 'ppl_day_2_pull',
        programId: 'ppl_hypertrophy',
        dayTitle: 'Pull Hypertrophy & Lats',
        focusDescription: 'Vertical and horizontal pulling targeting back width, rhomboids, and biceps.',
        targetMuscles: ['Lats', 'Upper Back', 'Biceps', 'Rear Delts'],
        estimatedMinutes: 52,
        exercises: [
          WorkoutExercise(
            id: 'ex_lat_pulldown',
            name: 'Wide-Grip Lat Pulldown',
            targetMuscle: 'Lats (Width)',
            equipment: 'Cable',
            targetSets: 4,
            targetReps: '8-10',
            defaultRestSeconds: 90,
            previousBest: '55kg x 9',
            cues: 'Depress scaps first, pull bar to collarbone, drive elbows down.',
          ),
          WorkoutExercise(
            id: 'ex_seated_cable_row',
            name: 'Seated Cable Row (Close-Grip)',
            targetMuscle: 'Mid-Back & Rhomboids',
            equipment: 'Cable',
            targetSets: 4,
            targetReps: '10-12',
            defaultRestSeconds: 75,
            previousBest: '50kg x 10',
            cues: 'Chest tall, pull to navel, 1s isometric contraction.',
          ),
          WorkoutExercise(
            id: 'ex_face_pull',
            name: 'Cable Face Pulls',
            targetMuscle: 'Rear Delts & Rotator Cuff',
            equipment: 'Cable',
            targetSets: 3,
            targetReps: '15',
            defaultRestSeconds: 60,
            previousBest: '20kg x 15',
            cues: 'Pull rope toward forehead while externally rotating wrists outward.',
          ),
          WorkoutExercise(
            id: 'ex_barbell_curl',
            name: 'EZ-Bar Biceps Curl',
            targetMuscle: 'Biceps Brachii',
            equipment: 'Barbell',
            targetSets: 3,
            targetReps: '10-12',
            defaultRestSeconds: 60,
            previousBest: '25kg x 10',
            cues: 'Pin elbows to side, no swinging hips, controlled negative.',
          ),
          WorkoutExercise(
            id: 'ex_hammer_curl',
            name: 'Dumbbell Hammer Curl',
            targetMuscle: 'Brachialis & Forearms',
            equipment: 'Dumbbell',
            targetSets: 3,
            targetReps: '12',
            defaultRestSeconds: 60,
            previousBest: '12kg x 12',
            cues: 'Neutral grip palms facing inward, slow 2-second eccentric drop.',
          ),
        ],
      ),

      // Day 3: Legs & Core Foundation
      const WorkoutDay(
        id: 'ppl_day_3_legs',
        programId: 'ppl_hypertrophy',
        dayTitle: 'Legs & Core Power',
        focusDescription: 'Quadriceps drive, hamstring loading, and deep abdominal stability.',
        targetMuscles: ['Quads', 'Hamstrings', 'Glutes', 'Calves'],
        estimatedMinutes: 55,
        exercises: [
          WorkoutExercise(
            id: 'ex_barbell_squat',
            name: 'Barbell Back Squat',
            targetMuscle: 'Quads & Glutes',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '6-8',
            defaultRestSeconds: 120,
            previousBest: '80kg x 6',
            cues: 'Brace abdominal wall, break at hips and knees, hit parallel depth.',
          ),
          WorkoutExercise(
            id: 'ex_romanian_deadlift',
            name: 'Romanian Deadlift (RDL)',
            targetMuscle: 'Hamstrings & Posterior Chain',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '8-10',
            defaultRestSeconds: 90,
            previousBest: '70kg x 8',
            cues: 'Soft knees, push hips back into wall, feel deep hamstring stretch.',
          ),
          WorkoutExercise(
            id: 'ex_leg_press',
            name: '45-Degree Leg Press',
            targetMuscle: 'Quadriceps Sweep',
            equipment: 'Machine',
            targetSets: 3,
            targetReps: '10-12',
            defaultRestSeconds: 75,
            previousBest: '140kg x 10',
            cues: 'Do not lock out knees at top, keep lower back glued to pad.',
          ),
          WorkoutExercise(
            id: 'ex_calf_raise',
            name: 'Standing Calf Raise',
            targetMuscle: 'Gastrocnemius',
            equipment: 'Machine',
            targetSets: 4,
            targetReps: '15',
            defaultRestSeconds: 60,
            previousBest: '60kg x 15',
            cues: 'Full extension onto big toes, 2-second deep stretch at bottom.',
          ),
          WorkoutExercise(
            id: 'ex_hanging_leg_raise',
            name: 'Hanging Leg Raise',
            targetMuscle: 'Lower Rectus Abdominis',
            equipment: 'Bodyweight',
            targetSets: 3,
            targetReps: '12-15',
            defaultRestSeconds: 60,
            previousBest: 'BW x 12',
            cues: 'Posterior pelvic tilt, avoid swinging momentum.',
          ),
        ],
      ),
    ],
  );

  // ----------------------------------------------------
  // PROGRAM 2: UPPER • LOWER ATHLETIC SPLIT - 4 DAYS
  // ----------------------------------------------------
  static final WorkoutProgram upperLower = WorkoutProgram(
    id: 'upper_lower_power',
    title: 'Upper • Lower Split',
    subtitle: 'Strength & Athletic Size',
    description: 'Optimal frequency 4-day protocol focusing on compound multi-joint movements for maximum recovery and dense muscle growth.',
    category: 'Gym Split',
    daysPerWeek: 4,
    totalWeeks: 8,
    difficulty: 'Intermediate',
    days: [
      const WorkoutDay(
        id: 'ul_day_1_upper_a',
        programId: 'upper_lower_power',
        dayTitle: 'Upper Body Power',
        focusDescription: 'Heavy compound upper body presses and rows.',
        targetMuscles: ['Chest', 'Back', 'Shoulders', 'Arms'],
        estimatedMinutes: 48,
        exercises: [
          WorkoutExercise(
            id: 'ex_incline_barbell',
            name: 'Incline Barbell Bench Press',
            targetMuscle: 'Clavicular Pec',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '6-8',
            defaultRestSeconds: 90,
          ),
          WorkoutExercise(
            id: 'ex_barbell_bent_row',
            name: 'Bent-Over Barbell Row',
            targetMuscle: 'Upper Back / Lats',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '6-8',
            defaultRestSeconds: 90,
          ),
          WorkoutExercise(
            id: 'ex_standing_overhead_press',
            name: 'Overhead Barbell Military Press',
            targetMuscle: 'Anterior Delts',
            equipment: 'Barbell',
            targetSets: 3,
            targetReps: '8-10',
            defaultRestSeconds: 90,
          ),
          WorkoutExercise(
            id: 'ex_weighted_dips',
            name: 'Parallel Bar Dips',
            targetMuscle: 'Chest & Triceps',
            equipment: 'Bodyweight',
            targetSets: 3,
            targetReps: '10-12',
            defaultRestSeconds: 75,
          ),
        ],
      ),
      const WorkoutDay(
        id: 'ul_day_2_lower_a',
        programId: 'upper_lower_power',
        dayTitle: 'Lower Body Strength',
        focusDescription: 'Knee-dominant squatting and posterior chain hinge loading.',
        targetMuscles: ['Quads', 'Hamstrings', 'Glutes', 'Calves'],
        estimatedMinutes: 50,
        exercises: [
          WorkoutExercise(
            id: 'ex_barbell_squat_ul',
            name: 'Barbell Back Squat',
            targetMuscle: 'Quads / Glutes',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '6',
            defaultRestSeconds: 120,
          ),
          WorkoutExercise(
            id: 'ex_romanian_deadlift_ul',
            name: 'Romanian Deadlift (RDL)',
            targetMuscle: 'Hamstrings',
            equipment: 'Barbell',
            targetSets: 4,
            targetReps: '8',
            defaultRestSeconds: 90,
          ),
          WorkoutExercise(
            id: 'ex_bulgarian_split_squat',
            name: 'Bulgarian Split Squat',
            targetMuscle: 'Glutes & Quads',
            equipment: 'Dumbbell',
            targetSets: 3,
            targetReps: '10 each',
            defaultRestSeconds: 75,
          ),
        ],
      ),
    ],
  );

  // ----------------------------------------------------
  // PROGRAM 3: DUMBBELL ONLY PROTOCOL - 3 DAYS
  // ----------------------------------------------------
  static final WorkoutProgram dumbbellOnly = WorkoutProgram(
    id: 'dumbbell_hypertrophy',
    title: 'Dumbbell Only Protocol',
    subtitle: 'Home & Travel Ready',
    description: '100% dumbbell movements designed for home setups or hotel gyms without sacrificing muscular hypertrophy.',
    category: 'Dumbbells Only',
    daysPerWeek: 3,
    totalWeeks: 6,
    difficulty: 'Beginner',
    days: [
      const WorkoutDay(
        id: 'db_day_1_fullbody',
        programId: 'dumbbell_hypertrophy',
        dayTitle: 'Full Body Dumbbell Alpha',
        focusDescription: 'High-density multi-joint dumbbell circuit.',
        targetMuscles: ['Chest', 'Lats', 'Quads', 'Shoulders'],
        estimatedMinutes: 42,
        exercises: [
          WorkoutExercise(
            id: 'ex_db_goblet_squat',
            name: 'Dumbbell Goblet Squat',
            targetMuscle: 'Quads & Core',
            equipment: 'Dumbbell',
            targetSets: 4,
            targetReps: '12',
            defaultRestSeconds: 60,
          ),
          WorkoutExercise(
            id: 'ex_db_floor_press',
            name: 'Dumbbell Floor Press',
            targetMuscle: 'Chest & Triceps',
            equipment: 'Dumbbell',
            targetSets: 4,
            targetReps: '10-12',
            defaultRestSeconds: 60,
          ),
          WorkoutExercise(
            id: 'ex_db_single_arm_row',
            name: 'Single-Arm Dumbbell Row',
            targetMuscle: 'Lats & Rhomboids',
            equipment: 'Dumbbell',
            targetSets: 4,
            targetReps: '10 each',
            defaultRestSeconds: 60,
          ),
          WorkoutExercise(
            id: 'ex_db_arnold_press',
            name: 'Arnold Shoulder Press',
            targetMuscle: 'Front & Side Delts',
            equipment: 'Dumbbell',
            targetSets: 3,
            targetReps: '12',
            defaultRestSeconds: 60,
          ),
        ],
      ),
    ],
  );

  // ----------------------------------------------------
  // PROGRAM 4: BODYWEIGHT SHRED & CALISTHENICS - 3 DAYS
  // ----------------------------------------------------
  static final WorkoutProgram bodyweightShred = WorkoutProgram(
    id: 'bodyweight_calisthenics',
    title: 'Bodyweight Calisthenics',
    subtitle: 'Zero Equipment • Maximum Conditioning',
    description: 'Master your own bodyweight with progressive pushups, pullups, core conditioning, and plyometric lower body training.',
    category: 'Home (No Equipment)',
    daysPerWeek: 3,
    totalWeeks: 6,
    difficulty: 'Beginner',
    days: [
      const WorkoutDay(
        id: 'bw_day_1_upper',
        programId: 'bodyweight_calisthenics',
        dayTitle: 'Upper Body Calisthenics',
        focusDescription: 'Push & pull bodyweight strength and core hollow stability.',
        targetMuscles: ['Chest', 'Back', 'Core', 'Triceps'],
        estimatedMinutes: 38,
        exercises: [
          WorkoutExercise(
            id: 'ex_standard_pushup',
            name: 'Deficit / Standard Push-ups',
            targetMuscle: 'Pecs & Triceps',
            equipment: 'Bodyweight',
            targetSets: 4,
            targetReps: '15-20',
            defaultRestSeconds: 60,
          ),
          WorkoutExercise(
            id: 'ex_pullup',
            name: 'Standard Pull-ups',
            targetMuscle: 'Lats & Biceps',
            equipment: 'Bodyweight',
            targetSets: 4,
            targetReps: '8-12',
            defaultRestSeconds: 75,
          ),
          WorkoutExercise(
            id: 'ex_chair_dips',
            name: 'Bench / Chair Triceps Dips',
            targetMuscle: 'Triceps',
            equipment: 'Bodyweight',
            targetSets: 3,
            targetReps: '15',
            defaultRestSeconds: 45,
          ),
          WorkoutExercise(
            id: 'ex_hollow_body',
            name: 'Hollow Body Hold',
            targetMuscle: 'Deep Transverse Abdominis',
            equipment: 'Bodyweight',
            targetSets: 3,
            targetReps: '45 seconds',
            defaultRestSeconds: 45,
          ),
        ],
      ),
    ],
  );

  /// All programs list for the Workouts tab catalog
  static List<WorkoutProgram> get allPrograms => [
    pushPullLegs,
    upperLower,
    dumbbellOnly,
    bodyweightShred,
  ];

  /// Find program by ID
  static WorkoutProgram? getProgramById(String id) {
    try {
      return allPrograms.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Default today's focus session (Day 1 of PPL: Push Power & Core)
  static WorkoutDay get todayDefaultDay => pushPullLegs.days.first;
}
