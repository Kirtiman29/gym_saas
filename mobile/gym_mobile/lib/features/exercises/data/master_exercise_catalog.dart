import '../models/exercise_detail.dart';

/// Master 100% offline Exercise Biomechanics Catalog
/// Contains 28+ comprehensive gym exercises with anatomy cues, setup steps, and mistakes
class MasterExerciseCatalog {
  MasterExerciseCatalog._();

  static const List<String> categories = [
    'All',
    'Chest',
    'Back',
    'Shoulders',
    'Arms',
    'Legs',
    'Core',
  ];

  static const List<String> equipmentTypes = [
    'All Equipment',
    'Barbell',
    'Dumbbell',
    'Cable',
    'Machine',
    'Bodyweight',
  ];

  static const List<ExerciseDetail> allExercises = [
    // ----------------------------------------------------
    // CHEST
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_barbell_bench_press',
      name: 'Barbell Bench Press',
      category: 'Chest',
      primaryMuscle: 'Pectoralis Major (Mid & Lower Sternal Head)',
      secondaryMuscles: ['Anterior Deltoids', 'Triceps Brachii'],
      equipment: 'Barbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Pull inner biceps across chest rather than just pushing upward.',
      setupSteps: [
        'Lie flat on the bench with eyes directly aligned under the racked barbell.',
        'Plant feet flat into the floor to generate firm, stable lower-body leg drive.',
        'Retract scapulae back and down into bench, creating a natural athletic spinal arch.',
        'Grip the bar with thumbs wrapped, slightly wider than shoulder-width apart.',
      ],
      executionSteps: [
        'Unrack the barbell with locked lats and settle it steadily over mid-chest.',
        'Inhale deeply and lower the bar under strict control (tempo 3-1-0) to lower sternum.',
        'Lightly touch chest without bouncing; maintain elbow tuck at approximately 45°–60°.',
        'Drive through feet and press barbell upward and slightly backward towards eye level.',
      ],
      commonMistakes: [
        'Flaring elbows out at 90° which causes extreme shoulder rotator cuff impingement.',
        'Bouncing the barbell violently off the sternum to generate false rebound momentum.',
        'Lifting glutes off the bench during heavy concentric press.',
      ],
      targetSetsRecommendation: '4 Sets × 6-10 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0025.gif',
    ),
    ExerciseDetail(
      id: 'ex_barbell_back_squat',
      name: 'Barbell Back Squat',
      category: 'Legs',
      primaryMuscle: 'Quadriceps & Gluteus Maximus',
      secondaryMuscles: ['Hamstrings', 'Adductors', 'Calves', 'Core'],
      equipment: 'Barbell',
      difficulty: 'Advanced',
      mechanics: 'Compound',
      activationCue: 'Screw feet into floor, brace core 360°, and sit down between hips.',
      setupSteps: [
        'Set bar on squat rack at mid-chest height. Step under and place bar across upper traps.',
        'Grip bar firmly with hands close to shoulders to create a tight upper back shelf.',
        'Unrack with both legs, step back with 2-3 precise steps, feet shoulder-width with toes 15°-30° out.',
      ],
      executionSteps: [
        'Take deep diaphragmatic breath into belly and brace abs tightly.',
        'Descend by breaking simultaneously at hips and knees, pushing knees out in line with toes.',
        'Descend until hip crease is lower than top of knee (parallel or below).',
        'Drive through mid-foot explosively upward while keeping chest upright.',
      ],
      commonMistakes: [
        'Knees caving inward (valgus collapse) on concentric ascent.',
        'Chest collapsing forward (good morning squat) due to weak quads or tight ankles.',
        'Cutting depth well above parallel.',
      ],
      targetSetsRecommendation: '4-5 Sets × 6-10 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0026.gif',
    ),
    ExerciseDetail(
      id: 'ex_incline_dumbbell_press',
      name: 'Incline Dumbbell Press',
      category: 'Chest',
      primaryMuscle: 'Pectoralis Major (Upper Clavicular Head)',
      secondaryMuscles: ['Anterior Deltoids', 'Triceps Brachii'],
      equipment: 'Dumbbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Focus on bringing elbows inward at the top for maximum upper-pec contraction.',
      setupSteps: [
        'Set adjustable bench to an angle of 30° to 45° (higher angles recruit too much shoulder).',
        'Sit down with dumbbells resting on thighs, then kick them up one at a time as you recline.',
        'Pin shoulder blades into the bench and plant feet firmly on the gym floor.',
      ],
      executionSteps: [
        'Start with dumbbells held over upper chest with palms facing slightly inward (semi-neutral).',
        'Lower dumbbells with control until you feel a deep, comfortable stretch across upper pecs.',
        'Press upward along a slight converging arc without banging dumbbells together at top.',
      ],
      commonMistakes: [
        'Setting the bench too steep (> 45°), turning the movement into a shoulder press.',
        'Banging dumbbells together at the top, which relieves muscle tension.',
        'Cutting depth short before achieving full pectoral myofibril stretch.',
      ],
      targetSetsRecommendation: '3-4 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0314.gif',
    ),
    ExerciseDetail(
      id: 'ex_cable_crossover_flyes',
      name: 'High-to-Low Cable Flyes',
      category: 'Chest',
      primaryMuscle: 'Pectoralis Major (Sternal & Inner Head)',
      secondaryMuscles: ['Anterior Deltoids'],
      equipment: 'Cable',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Envision hugging a massive tree; squeeze pecs tightly at the bottom.',
      setupSteps: [
        'Attach single handles to the highest pulley setting on dual cable towers.',
        'Take a step forward into a staggered stance with a slight forward torso lean.',
        'Keep a soft, locked bend in both elbows throughout the entire arc.',
      ],
      executionSteps: [
        'Open arms out wide to feel an intense stretch across chest fibers.',
        'Drive hands downward and inward in a wide arc until hands meet at hip level.',
        'Hold the peak contraction for 1 full second before returning with a 3-second eccentric.',
      ],
      commonMistakes: [
        'Turning the flye into a pressing motion by bending and extending elbows.',
        'Using heavy momentum by rocking the torso back and forth.',
      ],
      targetSetsRecommendation: '3 Sets × 12-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0188.gif',
    ),
    ExerciseDetail(
      id: 'ex_chest_dips',
      name: 'Parallel Bar Chest Dips',
      category: 'Chest',
      primaryMuscle: 'Lower Pectoralis Major',
      secondaryMuscles: ['Triceps Brachii', 'Anterior Deltoids'],
      equipment: 'Bodyweight',
      difficulty: 'Advanced',
      mechanics: 'Compound',
      activationCue: 'Lean torso forward 30° and flare elbows slightly to bias chest over triceps.',
      setupSteps: [
        'Mount dip bars with arms straight and shoulders depressed down away from ears.',
        'Bend knees and lean upper body forward at a 30-degree angle.',
      ],
      executionSteps: [
        'Lower yourself by bending elbows until upper arms are parallel to floor (90°).',
        'Feel the deep stretch across the lower pecs before pressing upward through palms.',
        'Lock out softly at top while maintaining the forward chest lean.',
      ],
      commonMistakes: [
        'Staying completely upright, which shifts load primarily onto triceps.',
        'Dropping too deep past comfortable shoulder mobility, straining anterior capsules.',
      ],
      targetSetsRecommendation: '3-4 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0019.gif',
    ),

    // ----------------------------------------------------
    // BACK
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_barbell_deadlift',
      name: 'Barbell Deadlift',
      category: 'Back',
      primaryMuscle: 'Erector Spinae & Latissimus Dorsi',
      secondaryMuscles: ['Gluteus Maximus', 'Hamstrings', 'Trapezius', 'Forearms'],
      equipment: 'Barbell',
      difficulty: 'Advanced',
      mechanics: 'Compound',
      activationCue: 'Push the floor away like a leg press, and pull slack out of the bar before liftoff.',
      setupSteps: [
        'Stand with mid-foot directly beneath barbell, feet hip-width apart.',
        'Hinge hips back and grip bar just outside knees (overhand or mixed grip).',
        'Drop hips until shins touch bar; pull shoulders back and squeeze lats tight.',
      ],
      executionSteps: [
        'Take a deep belly breath and brace core (Valsalva maneuver).',
        'Drive through heels and push floor away, keeping bar in continuous contact with legs.',
        'Lock out hips and knees simultaneously by squeezing glutes; do not hyperextend lower back.',
        'Hinge hips backward under control to return barbell smoothly to floor.',
      ],
      commonMistakes: [
        'Rounding lumbar spine under heavy load, transferring shear force to spinal discs.',
        'Letting the bar drift forward away from shins during first pull.',
        'Jerking the barbell off the floor rather than pulling slack out first.',
      ],
      targetSetsRecommendation: '3-5 Sets × 4-6 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0032.gif',
    ),
    ExerciseDetail(
      id: 'ex_wide_grip_lat_pulldown',
      name: 'Wide-Grip Lat Pulldown',
      category: 'Back',
      primaryMuscle: 'Latissimus Dorsi (Outer Width)',
      secondaryMuscles: ['Biceps Brachii', 'Rhomboids', 'Rear Deltoids'],
      equipment: 'Cable',
      difficulty: 'Beginner',
      mechanics: 'Compound',
      activationCue: 'Drive your elbows down and back into your back pockets.',
      setupSteps: [
        'Secure thigh pads snugly over legs so knees cannot lift during the movement.',
        'Grip wide bar with palms facing away, approximately 1.5x shoulder width.',
        'Lean torso back very slightly (10°–15°) with chest proudly elevated.',
      ],
      executionSteps: [
        'Depress shoulder blades first before bending elbows.',
        'Pull bar down smoothly until it touches upper chest / clavicle level.',
        'Pause for 1 second, squeezing lats, then let bar elevate under full 3-second control.',
      ],
      commonMistakes: [
        'Swinging torso excessively backward using momentum to pull the weight down.',
        'Pulling bar behind the neck, which puts extreme stress on cervical spine and rotator cuff.',
      ],
      targetSetsRecommendation: '3-4 Sets × 10-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0150.gif',
    ),
    ExerciseDetail(
      id: 'ex_bent_over_barbell_row',
      name: 'Bent-Over Barbell Row',
      category: 'Back',
      primaryMuscle: 'Middle Trapezius & Rhomboids',
      secondaryMuscles: ['Latissimus Dorsi', 'Posterior Deltoids', 'Biceps'],
      equipment: 'Barbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Lead with your elbows and pinch shoulder blades together at top.',
      setupSteps: [
        'Hold barbell with an overhand or underhand grip just wider than shoulder width.',
        'Hinge at hips with knees softly bent until torso is roughly 45° to horizontal.',
        'Keep spine in neutral alignment with gaze directed 4 feet ahead on floor.',
      ],
      executionSteps: [
        'Pull barbell smoothly towards lower ribcage / navel.',
        'Keep elbows tracking close to torso; squeeze scapulae tightly together at apex.',
        'Lower barbell under control without changing hip angle.',
      ],
      commonMistakes: [
        'Using legs and torso momentum to heave the bar upward.',
        'Rounding upper spine and losing lumbar brace.',
      ],
      targetSetsRecommendation: '4 Sets × 8-10 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0027.gif',
    ),
    ExerciseDetail(
      id: 'ex_seated_cable_row',
      name: 'Seated Cable Row',
      category: 'Back',
      primaryMuscle: 'Rhomboids & Lower Latissimus Dorsi',
      secondaryMuscles: ['Biceps Brachii', 'Middle Trapezius'],
      equipment: 'Cable',
      difficulty: 'Beginner',
      mechanics: 'Compound',
      activationCue: 'Keep chest high and proud; pull hands straight into lower abdomen.',
      setupSteps: [
        'Sit on cable row bench with feet on footplates and knees slightly bent.',
        'Grip close-grip V-bar attachment with an upright neutral spine.',
      ],
      executionSteps: [
        'Pull handle into lower abdomen while driving elbows back.',
        'Hold contraction for 1 second with chest pushed forward.',
        'Extend arms forward allowing scapulae to protract and stretch lats fully.',
      ],
      commonMistakes: [
        'Rocking forward and backward through the lower back to move weight.',
        'Shrugging shoulders upward towards ears during the pull.',
      ],
      targetSetsRecommendation: '3-4 Sets × 10-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0198.gif',
    ),
    ExerciseDetail(
      id: 'ex_face_pulls',
      name: 'Rope Cable Face Pulls',
      category: 'Back',
      primaryMuscle: 'Rear Deltoids & External Rotators',
      secondaryMuscles: ['Upper Trapezius', 'Infraspinatus'],
      equipment: 'Cable',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Pull rope ends apart and make a double-bicep flex pose at your forehead.',
      setupSteps: [
        'Set pulley at eye height and attach double rope.',
        'Grip rope with thumbs facing backwards towards you.',
      ],
      executionSteps: [
        'Step back into athletic staggered stance.',
        'Pull rope towards forehead, flaring hands apart so elbows finish high and back.',
        'Squeeze rear delts for 1 second before extending arms slowly.',
      ],
      commonMistakes: [
        'Pulling towards chin instead of eyes, reducing external rotation benefit.',
        'Using too much weight and turning the movement into a jerky row.',
      ],
      targetSetsRecommendation: '3 Sets × 15-20 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0247.gif',
    ),

    // ----------------------------------------------------
    // SHOULDERS
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_standing_overhead_press',
      name: 'Standing Overhead Press (OHP)',
      category: 'Shoulders',
      primaryMuscle: 'Anterior & Lateral Deltoids',
      secondaryMuscles: ['Triceps Brachii', 'Upper Chest', 'Core'],
      equipment: 'Barbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Lock glutes, squeeze core, and press head through the window once bar clears forehead.',
      setupSteps: [
        'Rack barbell at collarbone height. Grip bar just outside shoulders.',
        'Unrack bar onto anterior deltoids, step back, and clamp glutes and abs tight.',
      ],
      executionSteps: [
        'Tilt head slightly back to allow straight vertical bar path.',
        'Press barbell explosively upward in a direct vertical line.',
        'As bar passes forehead, push head forward through arms and lock out overhead.',
        'Lower bar under control back to clavicle level.',
      ],
      commonMistakes: [
        'Hyperextending lumbar spine excessively to compensate for weak shoulder drive.',
        'Pressing the bar around face in an inefficient forward curving arc.',
      ],
      targetSetsRecommendation: '4 Sets × 6-8 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0044.gif',
    ),
    ExerciseDetail(
      id: 'ex_dumbbell_lateral_raise',
      name: 'Dumbbell Lateral Raise',
      category: 'Shoulders',
      primaryMuscle: 'Lateral Deltoids (Shoulder Width)',
      secondaryMuscles: ['Upper Trapezius'],
      equipment: 'Dumbbell',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Pour out two pitchers of water at the top; lead with elbows, not wrists.',
      setupSteps: [
        'Stand tall with dumbbells held at sides with a slight forward torso lean (10°).',
        'Keep a soft 15° bend in elbows with wrists locked.',
      ],
      executionSteps: [
        'Raise arms out to sides in the scapular plane (30° forward of coronal plane).',
        'Stop when elbows reach shoulder height; hold for 0.5s pause.',
        'Lower dumbbells with slow 3-second eccentric tempo.',
      ],
      commonMistakes: [
        'Swinging torso and shrugging traps to heave heavy dumbbells.',
        'Lifting wrists higher than elbows, reducing lateral delt activation.',
      ],
      targetSetsRecommendation: '4 Sets × 12-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0334.gif',
    ),
    ExerciseDetail(
      id: 'ex_seated_dumbbell_shoulder_press',
      name: 'Seated Dumbbell Shoulder Press',
      category: 'Shoulders',
      primaryMuscle: 'Anterior Deltoids',
      secondaryMuscles: ['Lateral Deltoids', 'Triceps Brachii'],
      equipment: 'Dumbbell',
      difficulty: 'Beginner',
      mechanics: 'Compound',
      activationCue: 'Press overhead in an arc that brings weights close together without clashing.',
      setupSteps: [
        'Set adjustable bench upright (80°–85° angle).',
        'Kick dumbbells up to shoulder height with palms facing forward or semi-neutral.',
      ],
      executionSteps: [
        'Inhale and press dumbbells upward until arms are almost fully extended.',
        'Lower under control until dumbbells are level with earlobes.',
      ],
      commonMistakes: [
        'Arching lower back off bench pad to engage upper chest.',
        'Flaring elbows straight back rather than keeping them 30° forward.',
      ],
      targetSetsRecommendation: '3-4 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0426.gif',
    ),

    // ----------------------------------------------------
    // ARMS
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_barbell_bicep_curl',
      name: 'Barbell Bicep Curl',
      category: 'Arms',
      primaryMuscle: 'Biceps Brachii (Short & Long Head)',
      secondaryMuscles: ['Brachialis', 'Brachioradialis'],
      equipment: 'Barbell',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Keep elbows glued to ribs; do not let elbows drift forward at top.',
      setupSteps: [
        'Stand with feet shoulder-width apart, holding barbell with an underhand grip.',
        'Squeeze glutes and brace abs to prevent torso sway.',
      ],
      executionSteps: [
        'Curl the bar upward by flexing biceps while keeping upper arms strictly vertical.',
        'Squeeze biceps peak at top for 1 second.',
        'Lower bar with full extension and eccentric control.',
      ],
      commonMistakes: [
        'Using lower back momentum to swing the bar up.',
        'Letting elbows drift forward, transferring work to anterior deltoids.',
      ],
      targetSetsRecommendation: '3-4 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0031.gif',
    ),
    ExerciseDetail(
      id: 'ex_incline_dumbbell_curl',
      name: 'Incline Dumbbell Curl',
      category: 'Arms',
      primaryMuscle: 'Biceps Brachii (Long Head Peak)',
      secondaryMuscles: ['Brachialis'],
      equipment: 'Dumbbell',
      difficulty: 'Intermediate',
      mechanics: 'Isolation',
      activationCue: 'Let arms hang straight down behind torso to maximize long-head bicep stretch.',
      setupSteps: [
        'Set bench to a 45° to 60° angle.',
        'Lie back holding dumbbells with arms hanging directly perpendicular to floor.',
      ],
      executionSteps: [
        'Curl dumbbells upward while supinating wrists (palms turning outward).',
        'Squeeze biceps hard at top without lifting elbows.',
        'Lower dumbbells slowly to feel maximum stretch in the extended bicep tendon.',
      ],
      commonMistakes: [
        'Raising elbows forward off the vertical plane.',
        'Letting weights drop quickly without resisting the eccentric phase.',
      ],
      targetSetsRecommendation: '3 Sets × 10-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0315.gif',
    ),
    ExerciseDetail(
      id: 'ex_triceps_rope_pushdown',
      name: 'Triceps Rope Pushdown',
      category: 'Arms',
      primaryMuscle: 'Triceps Brachii (Lateral & Medial Head)',
      secondaryMuscles: ['Triceps Long Head'],
      equipment: 'Cable',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Flare the rope handles apart at bottom lockout like opening scissors.',
      setupSteps: [
        'Attach rope attachment to high cable pulley.',
        'Grip rope firmly, step back slightly, and hinge torso forward 15°.',
        'Pin elbows tightly to your sides.',
      ],
      executionSteps: [
        'Extend elbows downward, spreading rope ends apart at the bottom.',
        'Fully lock out triceps and squeeze for 1 second.',
        'Allow forearms to rise back up to 90° while keeping upper arms stationary.',
      ],
      commonMistakes: [
        'Allowing elbows to flare outward away from ribs.',
        'Using bodyweight to lean down onto the rope instead of isolating triceps.',
      ],
      targetSetsRecommendation: '3-4 Sets × 10-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0241.gif',
    ),
    ExerciseDetail(
      id: 'ex_skull_crushers',
      name: 'EZ-Bar Skull Crushers',
      category: 'Arms',
      primaryMuscle: 'Triceps Brachii (Long Head)',
      secondaryMuscles: ['Medial & Lateral Triceps'],
      equipment: 'Barbell',
      difficulty: 'Intermediate',
      mechanics: 'Isolation',
      activationCue: 'Lower bar slightly behind head rather than to forehead to maintain continuous tension.',
      setupSteps: [
        'Lie on a flat bench holding an EZ-bar directly above shoulders with arms extended.',
        'Tilt arms slightly backward (10°) towards head to keep triceps loaded.',
      ],
      executionSteps: [
        'Hinge exclusively at elbows to lower bar smoothly towards crown of head / bench.',
        'Keep elbows tucked and pointing straight up towards ceiling.',
        'Extend elbows back to starting position, contracting triceps hard.',
      ],
      commonMistakes: [
        'Flaring elbows out to the sides, shifting stress to elbow joints.',
        'Moving upper arms back and forth like a pullover.',
      ],
      targetSetsRecommendation: '3 Sets × 10-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0061.gif',
    ),

    // ----------------------------------------------------
    // LEGS
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_romanian_deadlift',
      name: 'Romanian Deadlift (RDL)',
      category: 'Legs',
      primaryMuscle: 'Hamstrings & Gluteus Maximus',
      secondaryMuscles: ['Erector Spinae', 'Latissimus Dorsi', 'Forearms'],
      equipment: 'Barbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Think about pushing your hips back against an imaginary wall behind you.',
      setupSteps: [
        'Stand tall holding barbell with shoulder-width overhand grip.',
        'Unlock knees into a slight 15° soft bend; maintain this exact bend throughout.',
      ],
      executionSteps: [
        'Hinge at hips, driving pelvis straight backward while bar stays glued against thighs.',
        'Lower bar just below knees until you feel an intense stretch in hamstrings.',
        'Drive hips forward and squeeze glutes hard to return to standing lockout.',
      ],
      commonMistakes: [
        'Bending knees excessively, turning the movement into a squat.',
        'Rounding lumbar spine to reach lower to the floor instead of hinging.',
      ],
      targetSetsRecommendation: '3-4 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0085.gif',
    ),
    ExerciseDetail(
      id: 'ex_bulgarian_split_squat',
      name: 'Bulgarian Split Squat',
      category: 'Legs',
      primaryMuscle: 'Quadriceps & Gluteus Medius',
      secondaryMuscles: ['Hamstrings', 'Calves'],
      equipment: 'Dumbbell',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Keep front shin vertical to bias glutes, or forward to bias quads.',
      setupSteps: [
        'Stand 2-3 feet in front of a flat bench holding dumbbells at sides.',
        'Elevate rear foot on the bench with laces resting flat.',
      ],
      executionSteps: [
        'Descend into a deep lunge until rear knee hovers 1 inch above floor.',
        'Drive through the mid-foot of front working leg to return to top.',
        'Complete all reps on one leg before switching sides.',
      ],
      commonMistakes: [
        'Front foot placed too close to bench, compressing knee joint.',
        'Collapsing torso forward onto thigh.',
      ],
      targetSetsRecommendation: '3 Sets × 8-12 Reps per leg',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0381.gif',
    ),
    ExerciseDetail(
      id: 'ex_leg_press_45',
      name: '45° Incline Leg Press',
      category: 'Legs',
      primaryMuscle: 'Quadriceps',
      secondaryMuscles: ['Gluteus Maximus', 'Adductors'],
      equipment: 'Machine',
      difficulty: 'Beginner',
      mechanics: 'Compound',
      activationCue: 'Press through entire foot surface; never lock knees out at top.',
      setupSteps: [
        'Sit firmly in sled with lower back and hips pressed completely against backrest.',
        'Place feet shoulder-width apart in middle of footplate.',
      ],
      executionSteps: [
        'Disengage safety levers and lower sled slowly until knees are at 90° angle.',
        'Drive through mid-foot and heels to push sled upward.',
        'Stop just short of full knee hyperextension.',
      ],
      commonMistakes: [
        'Letting pelvis tuck and lift off backrest at bottom (causes lower back injury).',
        'Violently locking knees out at top of repetition.',
      ],
      targetSetsRecommendation: '4 Sets × 10-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0739.gif',
    ),
    ExerciseDetail(
      id: 'ex_seated_calf_raise',
      name: 'Standing Calf Raise',
      category: 'Legs',
      primaryMuscle: 'Gastrocnemius (Calf Peak)',
      secondaryMuscles: ['Soleus', 'Achilles Tendon'],
      equipment: 'Machine',
      difficulty: 'Beginner',
      mechanics: 'Isolation',
      activationCue: 'Pause 2 seconds at the bottom stretch and 1 second at maximum elevation.',
      setupSteps: [
        'Adjust shoulder pads to fit comfortably over clavicles with balls of feet on step.',
        'Drop heels down into a deep, loaded calf stretch.',
      ],
      executionSteps: [
        'Press balls of feet into platform, elevating heels as high as humanly possible.',
        'Squeeze calves hard at the apex.',
        'Lower under a controlled 3-second tempo into a full bottom stretch.',
      ],
      commonMistakes: [
        'Bouncing up and down quickly using Achilles recoil rather than muscle contraction.',
        'Bending knees to assist the lift.',
      ],
      targetSetsRecommendation: '4 Sets × 12-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0088.gif',
    ),

    // ----------------------------------------------------
    // CORE
    // ----------------------------------------------------
    ExerciseDetail(
      id: 'ex_hanging_leg_raises',
      name: 'Hanging Leg Raises',
      category: 'Core',
      primaryMuscle: 'Rectus Abdominis (Lower Region)',
      secondaryMuscles: ['Hip Flexors', 'Obliques', 'Forearms'],
      equipment: 'Bodyweight',
      difficulty: 'Intermediate',
      mechanics: 'Compound',
      activationCue: 'Roll pelvis upward towards chest; do not simply swing legs.',
      setupSteps: [
        'Hang from a pull-up bar with an overhand grip, shoulders engaged.',
        'Squeeze legs together with toes pointed.',
      ],
      executionSteps: [
        'Inhale, brace core, and lift legs upward by flexing lower abs.',
        'Tilt pelvis upward at top so knees/toes reach bar height.',
        'Lower legs with strict control without swinging body.',
      ],
      commonMistakes: [
        'Using swinging pendulum momentum to toss legs upward.',
        'Using only hip flexors without posterior pelvic tilt.',
      ],
      targetSetsRecommendation: '3 Sets × 10-15 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0011.gif',
    ),
    ExerciseDetail(
      id: 'ex_cable_woodchopper',
      name: 'Cable Diagonal Woodchopper',
      category: 'Core',
      primaryMuscle: 'Internal & External Obliques',
      secondaryMuscles: ['Transverse Abdominis', 'Shoulders'],
      equipment: 'Cable',
      difficulty: 'Intermediate',
      mechanics: 'Isolation',
      activationCue: 'Rotate through core torso, driving from hip pivot.',
      setupSteps: [
        'Set cable pulley to shoulder or high height with a single handle.',
        'Stand sideways to cable tower, holding handle with both hands extended.',
      ],
      executionSteps: [
        'Rotate torso diagonally across body in a chopping motion.',
        'Pivot rear foot and keep arms extended with slight elbow bend.',
        'Control handle back to start position with oblique resistance.',
      ],
      commonMistakes: [
        'Pulling with arms rather than rotating through the thoracic core.',
        'Keeping rear foot glued to floor, causing knee torque.',
      ],
      targetSetsRecommendation: '3 Sets × 12 Reps per side',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0245.gif',
    ),
    ExerciseDetail(
      id: 'ex_ab_wheel_rollout',
      name: 'Ab Wheel Rollout',
      category: 'Core',
      primaryMuscle: 'Transverse Abdominis & Rectus Abdominis',
      secondaryMuscles: ['Lats', 'Shoulders'],
      equipment: 'Bodyweight',
      difficulty: 'Advanced',
      mechanics: 'Compound',
      activationCue: 'Tuck tailbone, hollow out core, and pull wheel back with abs, not hips.',
      setupSteps: [
        'Kneel on a soft pad with ab wheel on floor directly beneath shoulders.',
        'Round upper back slightly into a hollow-body position.',
      ],
      executionSteps: [
        'Roll wheel slowly forward, extending arms and lowering torso towards floor.',
        'Extend as far as possible while maintaining pelvic posterior tilt.',
        'Contract abs forcefully to pull wheel back to starting position.',
      ],
      commonMistakes: [
        'Letting lower back sag into hyperextension, stressing lumbar spine.',
        'Leading back with hips instead of pulling with abs.',
      ],
      targetSetsRecommendation: '3 Sets × 8-12 Reps',
      gifUrl: 'https://raw.githubusercontent.com/omercotkd/exercises-gifs/main/assets/0001.gif',
    ),
  ];

  static List<ExerciseDetail> getByCategory(String category) {
    if (category == 'All') return allExercises;
    return allExercises.where((e) => e.category.toLowerCase() == category.toLowerCase()).toList();
  }

  static List<ExerciseDetail> search({
    String query = '',
    String category = 'All',
    String equipment = 'All Equipment',
  }) {
    return allExercises.where((exercise) {
      // Category match
      final matchCategory = category == 'All' ||
          exercise.category.toLowerCase() == category.toLowerCase();

      // Equipment match
      final matchEquipment = equipment == 'All Equipment' ||
          exercise.equipment.toLowerCase() == equipment.toLowerCase();

      // Search query match
      final q = query.trim().toLowerCase();
      final matchQuery = q.isEmpty ||
          exercise.name.toLowerCase().contains(q) ||
          exercise.primaryMuscle.toLowerCase().contains(q) ||
          exercise.equipment.toLowerCase().contains(q) ||
          exercise.secondaryMuscles.any((m) => m.toLowerCase().contains(q));

      return matchCategory && matchEquipment && matchQuery;
    }).toList();
  }
}
