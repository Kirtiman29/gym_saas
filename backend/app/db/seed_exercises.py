"""Master Exercise Library Seeder.

Seeds standard master exercises with execution guides, target muscle breakdown,
mind-muscle cues, breathing patterns, and common mistakes.
"""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.workout import Exercise, MuscleGroup


MASTER_EXERCISES = [
    # ==================== CHEST ====================
    {
        "name": "Barbell Bench Press",
        "muscle_group": MuscleGroup.CHEST,
        "secondary_muscles": "Triceps, Front Delts",
        "equipment": "Barbell & Bench",
        "instructions": "Lie on bench, grip bar slightly wider than shoulder-width, lower to mid-chest with control, press up explosively.",
        "media_url": "https://images.unsplash.com/photo-1517838277536-f5f99be501cd?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Pectoralis Major (Mid & Lower Chest)",
            "secondary": ["Anterior Deltoids", "Triceps Brachii"],
            "stabilizers": ["Latissimus Dorsi", "Core", "Rotator Cuff"],
        },
        "setup_steps": [
            "Lie flat on the bench with eyes directly under the racked barbell.",
            "Grip the bar slightly wider than shoulder width with thumbs securely wrapped around.",
            "Plant feet flat on the floor, retract shoulder blades together into the bench, and maintain a slight natural arch in the lower back.",
        ],
        "execution_steps": [
            "Unrack the bar and hold it steady directly over mid-chest with elbows locked.",
            "Lower the bar under strict control (3-second tempo) to touch lower-sternum lightly.",
            "Drive the bar up explosively by pressing through the palms, keeping forearms vertical.",
            "Squeeze the chest hard at the top without over-extending the shoulder blades.",
        ],
        "breathing_pattern": "Inhale deeply into diaphragm on the descent; exhale forcefully through the sticking point on the press.",
        "mind_muscle_cue": "Focus on pulling your inner biceps together across your chest rather than just pushing with your hands.",
        "common_mistakes": [
            "Bouncing the bar forcefully off the sternum.",
            "Flaring elbows out at a 90-degree angle (causes severe rotator cuff impingement).",
            "Lifting glutes off the bench to cheat the weight.",
        ],
    },
    {
        "name": "Incline Dumbbell Press",
        "muscle_group": MuscleGroup.CHEST,
        "secondary_muscles": "Upper Chest, Anterior Deltoids, Triceps",
        "equipment": "Dumbbells & Incline Bench",
        "instructions": "Set bench to 30-45 degrees, press dumbbells upward focusing on upper chest contraction, lower under control.",
        "media_url": "https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Upper Pectoralis Major (Clavicular Head)",
            "secondary": ["Anterior Deltoids", "Triceps Brachii"],
            "stabilizers": ["Rotator Cuff", "Serratus Anterior"],
        },
        "setup_steps": [
            "Set incline bench to 30 to 45 degrees (higher angles shift excessive load to shoulders).",
            "Sit with dumbbells resting vertically on your knees.",
            "Kick dumbbells up one by one as you lie back, pinching shoulder blades tight.",
        ],
        "execution_steps": [
            "Hold dumbbells at shoulder height with palms angled slightly inward (45 degrees).",
            "Lower dumbbells smoothly until you feel a deep stretch in the upper chest.",
            "Press upward in a slight converging arc without banging the weights together.",
        ],
        "breathing_pattern": "Inhale on the 3-second descent; exhale as you press dumbbells upward.",
        "mind_muscle_cue": "Think of pushing your inner elbows toward your chin to isolate the upper clavicular chest fibers.",
        "common_mistakes": [
            "Setting bench angle too steep (>45°), turning it into a shoulder press.",
            "Banging dumbbells at the top, which releases peak muscle tension.",
            "Allowing wrists to bend backward under heavy loads.",
        ],
    },
    {
        "name": "Cable Chest Flyes",
        "muscle_group": MuscleGroup.CHEST,
        "secondary_muscles": "Anterior Deltoids",
        "equipment": "Cable Crossover",
        "instructions": "Stand between pulleys with slight forward lean, bring hands together in a hugging arc, squeeze pecs hard at peak.",
        "media_url": "https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Sternal & Lower Pectoralis Major (Inner Chest Contraction)",
            "secondary": ["Anterior Deltoids", "Biceps Short Head"],
            "stabilizers": ["Core & Obliques"],
        },
        "setup_steps": [
            "Set cable pulleys at chest or slightly above shoulder height.",
            "Take one handle in each hand and step forward into a staggered stance.",
            "Lean torso slightly forward with core braced and maintain a soft bend in elbows.",
        ],
        "execution_steps": [
            "Open arms wide in a hugging arc until you feel a deep pectoral stretch.",
            "Bring hands together in front of mid-chest, squeezing pecs for 1 second at the peak.",
            "Control the return phase smoothly over 3 seconds without letting elbows snap back.",
        ],
        "breathing_pattern": "Inhale as you open arms wide; exhale as you bring hands together and squeeze.",
        "mind_muscle_cue": "Imagine hugging a massive tree trunk and bring your elbow pits together.",
        "common_mistakes": [
            "Turning the fly into a press by bending elbows past 90 degrees.",
            "Using momentum and rocking the body forward and back.",
            "Over-stretching shoulders past your active range of motion.",
        ],
    },
    {
        "name": "Push-ups",
        "muscle_group": MuscleGroup.CHEST,
        "secondary_muscles": "Triceps, Core, Front Delts",
        "equipment": "Bodyweight",
        "instructions": "Keep body in a rigid plank line, lower chest until an inch from floor, push back up firmly.",
        "media_url": "https://images.unsplash.com/photo-1598971639058-fab3c3109a00?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Pectoralis Major",
            "secondary": ["Triceps Brachii", "Anterior Deltoids"],
            "stabilizers": ["Rectus Abdominis", "Gluteus Maximus", "Serratus Anterior"],
        },
        "setup_steps": [
            "Place hands shoulder-width apart on the floor with fingers spread wide.",
            "Extend legs straight back, engaging quads and glutes to form a straight line from head to heels.",
            "Keep neck neutral looking slightly ahead of hands.",
        ],
        "execution_steps": [
            "Lower entire body by bending elbows at a 45-degree angle to torso.",
            "Descend until chest is about 1 inch from the floor.",
            "Push the ground away forcefully to full arm extension.",
        ],
        "breathing_pattern": "Inhale as you descend; exhale as you push up.",
        "mind_muscle_cue": "Screw your hands into the floor to lock lats and drive through your palms.",
        "common_mistakes": [
            "Sagging lower back (weak core engagement).",
            "Flaring elbows out at 90 degrees.",
            "Craning neck downward instead of moving the entire chest.",
        ],
    },

    # ==================== BACK ====================
    {
        "name": "Barbell Deadlift",
        "muscle_group": MuscleGroup.BACK,
        "secondary_muscles": "Hamstrings, Glutes, Traps, Forearms",
        "equipment": "Barbell",
        "instructions": "Hinge at hips, keep spine neutral, grip bar firmly, drive through heels and extend hips to lock out at the top.",
        "media_url": "https://images.unsplash.com/photo-1534367507873-d2d7e24c797f?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Erector Spinae, Gluteus Maximus, Hamstrings",
            "secondary": ["Latissimus Dorsi", "Trapezius", "Forearms (Grip)"],
            "stabilizers": ["Core & Abdominals", "Quadriceps"],
        },
        "setup_steps": [
            "Stand with feet hip-width apart, bar over mid-foot (1 inch from shins).",
            "Hinge at hips, grip bar just outside knees with double overhand or hook grip.",
            "Pull chest forward, squeeze lats, and pull the slack out of the barbell.",
        ],
        "execution_steps": [
            "Take deep diaphragmatic breath and brace core as if bracing for a punch.",
            "Drive the floor away through mid-foot, keeping bar dragged against shins.",
            "As bar passes knees, drive hips forward to stand tall and squeeze glutes.",
            "Hinge back down smoothly keeping bar close to legs.",
        ],
        "breathing_pattern": "Inhale and brace before lift; hold breath through pull; exhale at lockout.",
        "mind_muscle_cue": "Leg press the floor away rather than pulling the bar up with your lower back.",
        "common_mistakes": [
            "Rounding the lumbar spine under load.",
            "Letting the bar drift away from the shins.",
            "Hyperextending lower back backwards at lockout.",
        ],
    },
    {
        "name": "Lat Pulldown",
        "muscle_group": MuscleGroup.BACK,
        "secondary_muscles": "Biceps, Rear Delts",
        "equipment": "Cable Lat Pulldown Machine",
        "instructions": "Grip wide bar, pull smoothly down towards upper chest while driving elbows downward and back.",
        "media_url": "https://images.unsplash.com/photo-1605296867304-46d5465a13f1?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Latissimus Dorsi (Back Width)",
            "secondary": ["Biceps Brachii", "Rhomboids", "Posterior Deltoids"],
            "stabilizers": ["Forearms", "Core"],
        },
        "setup_steps": [
            "Adjust thigh pad so legs are locked snugly with feet flat on the floor.",
            "Grip wide bar with overhand grip slightly wider than shoulders.",
            "Sit upright with chest tall and lean back approximately 10 degrees.",
        ],
        "execution_steps": [
            "Initiate movement by depressing shoulder blades downward.",
            "Pull bar down towards collarbone while driving elbows into back pockets.",
            "Hold contraction for 1 second, then control bar upward for a 3-second stretch.",
        ],
        "breathing_pattern": "Exhale as you pull the bar down; inhale as you slowly return to top stretch.",
        "mind_muscle_cue": "Imagine your hands are hooks and pull exclusively through your elbows.",
        "common_mistakes": [
            "Swinging torso backward using momentum.",
            "Pulling the bar behind the neck (severe cervical and rotator stress).",
            "Cutting range of motion short at the top.",
        ],
    },
    {
        "name": "Barbell Bent-Over Row",
        "muscle_group": MuscleGroup.BACK,
        "secondary_muscles": "Rhomboids, Biceps, Rear Delts",
        "equipment": "Barbell",
        "instructions": "Hinge at 45 degrees with flat spine, pull bar to lower sternum, squeezing shoulder blades together.",
        "media_url": "https://images.unsplash.com/photo-1526506118085-60ce8714f8c5?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Rhomboids, Mid & Lower Traps, Latissimus Dorsi",
            "secondary": ["Biceps Brachii", "Posterior Deltoids"],
            "stabilizers": ["Erector Spinae", "Hamstrings", "Core"],
        },
        "setup_steps": [
            "Stand with feet shoulder-width, hold barbell with overhand grip.",
            "Hinge at hips to a 45-degree angle with knees softly bent and back rigid.",
            "Let bar hang directly below shoulders with arms extended.",
        ],
        "execution_steps": [
            "Drive elbows back and pull barbell smoothly into lower ribcage/navel.",
            "Pinch shoulder blades hard together at top for 1 second.",
            "Lower under full control without rounding shoulders.",
        ],
        "breathing_pattern": "Exhale as you row the bar to abdomen; inhale as you lower the weight.",
        "mind_muscle_cue": "Crush a walnut between your shoulder blades at the peak of each rep.",
        "common_mistakes": [
            "Jerking torso upward to heave heavy weight.",
            "Rounding the spine during the set.",
            "Pulling too high to upper chest instead of lower ribs.",
        ],
    },
    {
        "name": "Pull-ups",
        "muscle_group": MuscleGroup.BACK,
        "secondary_muscles": "Biceps, Core, Rhomboids",
        "equipment": "Pull-up Bar",
        "instructions": "Overhand grip slightly wider than shoulders, pull up smoothly until chin clears bar, lower with full control.",
        "media_url": "https://images.unsplash.com/photo-1599058917212-d750089bc07e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Latissimus Dorsi",
            "secondary": ["Biceps Brachii", "Teres Major", "Rhomboids"],
            "stabilizers": ["Core & Abdominals", "Brachioradialis"],
        },
        "setup_steps": [
            "Grip pull-up bar with overhand grip slightly wider than shoulders.",
            "Hang in a dead hang with arms fully extended and core braced.",
        ],
        "execution_steps": [
            "Engage lats by depressing scapulae.",
            "Pull body up smoothly until chin comfortably clears the bar.",
            "Lower with full 3-second control back to a dead hang.",
        ],
        "breathing_pattern": "Exhale on the pull upward; inhale on the descent.",
        "mind_muscle_cue": "Drive your elbows down towards your ribs and pull chest up to meet the bar.",
        "common_mistakes": [
            "Kicking legs and using kipping momentum.",
            "Only doing partial repetitions without full extension.",
            "Reaching with chin instead of pulling with lats.",
        ],
    },

    # ==================== SHOULDERS ====================
    {
        "name": "Overhead Barbell Military Press",
        "muscle_group": MuscleGroup.SHOULDERS,
        "secondary_muscles": "Triceps, Upper Chest, Core",
        "equipment": "Barbell",
        "instructions": "Stand tall with glutes and core braced, press barbell directly overhead from collarbones to full arm extension.",
        "media_url": "https://images.unsplash.com/photo-1541534741688-6078c6bfb5c5?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Anterior & Lateral Deltoids",
            "secondary": ["Triceps Brachii", "Upper Pectoralis", "Trapezius"],
            "stabilizers": ["Glutes & Core", "Rotator Cuff"],
        },
        "setup_steps": [
            "Grip barbell just outside shoulder width with forearms vertically stacked.",
            "Rest bar across clavicle and front deltoids with proud chest.",
            "Stand with feet shoulder-width, squeeze glutes, and brace core.",
        ],
        "execution_steps": [
            "Tilt head back slightly so bar travels straight vertically.",
            "Press bar straight overhead, pushing head forward through arms at lockout.",
            "Lock elbows at the top with bar aligned directly over mid-foot.",
            "Lower with control back to collarbone.",
        ],
        "breathing_pattern": "Inhale and brace at bottom; exhale as bar clears forehead and locks out.",
        "mind_muscle_cue": "Push the floor away and press the ceiling to lockout.",
        "common_mistakes": [
            "Hyperextending lower back excessively.",
            "Using leg drive on a strict press.",
            "Pressing bar forward in an arc instead of straight vertical.",
        ],
    },
    {
        "name": "Dumbbell Lateral Raise",
        "muscle_group": MuscleGroup.SHOULDERS,
        "secondary_muscles": "Traps",
        "equipment": "Dumbbells",
        "instructions": "Slight forward lean, raise dumbbells out to sides leading with elbows until parallel to floor, pause and lower.",
        "media_url": "https://images.unsplash.com/photo-1532029837206-abbe2b7620e3?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Lateral Deltoid (Shoulder Cap Width)",
            "secondary": ["Supraspinatus", "Upper Trapezius"],
            "stabilizers": ["Core", "Forearms"],
        },
        "setup_steps": [
            "Stand holding dumbbells at sides with slight forward torso hinge (10 degrees).",
            "Keep a soft, locked bend in elbows throughout.",
        ],
        "execution_steps": [
            "Raise dumbbells out to sides leading with elbows until arms are parallel to floor.",
            "Hold at peak for 1 second with pinkies slightly higher than thumbs.",
            "Lower slowly over 3 seconds, resisting gravity.",
        ],
        "breathing_pattern": "Exhale as you raise arms; inhale on the controlled descent.",
        "mind_muscle_cue": "Imagine pouring water out of two pitchers at the top and push dumbbells outward toward walls.",
        "common_mistakes": [
            "Using body sway and leg bounce to swing weights up.",
            "Raising weights higher than shoulder level recruiting pure traps.",
            "Shrugging neck instead of isolating side delts.",
        ],
    },
    {
        "name": "Face Pulls",
        "muscle_group": MuscleGroup.SHOULDERS,
        "secondary_muscles": "Rear Deltoids, Rotator Cuff, Traps",
        "equipment": "Cable Pulley with Rope",
        "instructions": "Set pulley to eye level, pull rope attachment towards face flaring elbows high and rotating hands back.",
        "media_url": "https://images.unsplash.com/photo-1574680096145-d05b474e2155?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Posterior Deltoids & Infraspinatus (Rear Delts & Rotator Cuff)",
            "secondary": ["Rhomboids", "Mid Trapezius"],
            "stabilizers": ["Core"],
        },
        "setup_steps": [
            "Set cable pulley at eye or forehead height with rope attachment.",
            "Grip rope ends with thumbs pointing backward toward you.",
            "Step back into staggered stance with arms fully extended.",
        ],
        "execution_steps": [
            "Pull rope directly towards bridge of nose, flaring elbows high and wide.",
            "Externally rotate shoulders so knuckles point back at full contraction.",
            "Hold contraction for 1 second, then control back to start.",
        ],
        "breathing_pattern": "Exhale as you pull to face; inhale on the return.",
        "mind_muscle_cue": "Spread the rope ends apart and squeeze the back of your shoulders.",
        "common_mistakes": [
            "Using too much weight and jerking torso backward.",
            "Dropping elbows low turning it into an upright row.",
            "Failing to externally rotate hands back at the finish.",
        ],
    },

    # ==================== BICEPS ====================
    {
        "name": "Barbell Bicep Curl",
        "muscle_group": MuscleGroup.BICEPS,
        "secondary_muscles": "Forearms, Brachialis",
        "equipment": "Barbell / EZ Bar",
        "instructions": "Keep upper arms motionless against ribs, curl barbell up toward shoulders, pause for 1 second, lower slowly.",
        "media_url": "https://images.unsplash.com/photo-1583454110551-21f2fa2afe61?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Biceps Brachii (Short & Long Heads)",
            "secondary": ["Brachialis", "Brachioradialis"],
            "stabilizers": ["Anterior Deltoids", "Core"],
        },
        "setup_steps": [
            "Stand tall holding barbell with shoulder-width underhand grip.",
            "Pin elbows closely against your sides and brace core.",
        ],
        "execution_steps": [
            "Curl barbell upward in an arc toward front shoulders.",
            "Keep upper arms pinned in place without swinging elbows forward.",
            "Squeeze biceps forcefully at the top for 1 second.",
            "Lower barbell over 3 seconds to full stretch.",
        ],
        "breathing_pattern": "Exhale as you curl the weight up; inhale on the controlled descent.",
        "mind_muscle_cue": "Drive your pinkies up hard and keep upper arms frozen like statues.",
        "common_mistakes": [
            "Swinging lower back to heave weight upward.",
            "Letting elbows drift forward losing tension at the top.",
            "Dropping the weight quickly without eccentric control.",
        ],
    },
    {
        "name": "Incline Dumbbell Curl",
        "muscle_group": MuscleGroup.BICEPS,
        "secondary_muscles": "Biceps Long Head",
        "equipment": "Dumbbells & Incline Bench",
        "instructions": "Lie back on 45-degree incline bench, curl dumbbells up supinating wrists, feeling deep stretch.",
        "media_url": "https://images.unsplash.com/photo-1584735935682-2f2b69dff9d2?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Biceps Long Head (Peak Development)",
            "secondary": ["Brachialis"],
            "stabilizers": ["Forearms"],
        },
        "setup_steps": [
            "Set bench to 45-degree angle and lie back with head supported.",
            "Let dumbbells hang straight down behind torso with palms facing inward.",
        ],
        "execution_steps": [
            "Curl dumbbells upward while supinating wrists (turning palms up).",
            "Keep elbows pointing directly at the floor throughout the movement.",
            "Squeeze biceps at the top, then lower over 3 seconds into a full stretch.",
        ],
        "breathing_pattern": "Exhale on curl; inhale on slow stretch descent.",
        "mind_muscle_cue": "Feel the intense stretch at the bottom before contracting up.",
        "common_mistakes": [
            "Pulling elbows forward off vertical alignment.",
            "Setting bench too flat causing shoulder discomfort.",
        ],
    },
    {
        "name": "Hammer Curls",
        "muscle_group": MuscleGroup.BICEPS,
        "secondary_muscles": "Brachioradialis, Forearms",
        "equipment": "Dumbbells",
        "instructions": "Hold dumbbells with neutral palms facing inward, curl up smoothly without swinging elbows.",
        "media_url": "https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Brachialis & Brachioradialis (Arm Thickness & Forearm Strength)",
            "secondary": ["Biceps Brachii"],
            "stabilizers": ["Core"],
        },
        "setup_steps": [
            "Stand holding dumbbells with neutral palms facing each other throughout.",
            "Keep posture upright and shoulders relaxed back.",
        ],
        "execution_steps": [
            "Curl dumbbells upward keeping palms facing each other like swinging a hammer.",
            "Pause at shoulder height with full contraction.",
            "Lower slowly with control.",
        ],
        "breathing_pattern": "Exhale on curl; inhale on lowering.",
        "mind_muscle_cue": "Squeeze the outer arm and forearm at the top of each rep.",
        "common_mistakes": [
            "Using momentum and swinging hips.",
            "Rotating wrists into supinated grip.",
        ],
    },

    # ==================== TRICEPS ====================
    {
        "name": "Triceps Rope Pushdown",
        "muscle_group": MuscleGroup.TRICEPS,
        "secondary_muscles": "Triceps Lateral Head",
        "equipment": "Cable Pulley with Rope",
        "instructions": "Keep elbows tucked to torso, push rope straight down until arms lock out, fan ends apart for peak contraction.",
        "media_url": "https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Triceps Brachii Lateral & Medial Heads",
            "secondary": ["Anconeus"],
            "stabilizers": ["Core", "Forearms"],
        },
        "setup_steps": [
            "Attach rope to high pulley, grip ends with palms facing each other.",
            "Tuck elbows tightly against ribcage and lean torso forward 5-10 degrees.",
        ],
        "execution_steps": [
            "Push rope straight down extending elbows fully.",
            "At the bottom lockout, flare the rope ends apart and squeeze triceps hard for 1 second.",
            "Allow forearms to rise back up to 90 degrees while keeping elbows pinned.",
        ],
        "breathing_pattern": "Exhale as you push down to lockout; inhale as you return.",
        "mind_muscle_cue": "Lock the elbow joints into your ribs and snap the triceps at the bottom.",
        "common_mistakes": [
            "Allowing elbows to drift forward and backward (shoulder movement).",
            "Using body weight to slam down on the cable.",
        ],
    },
    {
        "name": "Skull Crushers (Lying Triceps Extension)",
        "muscle_group": MuscleGroup.TRICEPS,
        "secondary_muscles": "Triceps Long Head",
        "equipment": "EZ Bar / Bench",
        "instructions": "Lie on bench holding bar above chest, bend elbows to lower bar towards forehead/crown, extend back up.",
        "media_url": "https://images.unsplash.com/photo-1517838277536-f5f99be501cd?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Triceps Long Head",
            "secondary": ["Triceps Medial & Lateral Heads"],
            "stabilizers": ["Rotator Cuff", "Forearms"],
        },
        "setup_steps": [
            "Lie on flat bench holding EZ curl bar with narrow overhand grip.",
            "Extend arms straight up, then angle them back slightly (10 degrees) past vertical.",
        ],
        "execution_steps": [
            "Keeping upper arms fixed in place, bend elbows to lower bar toward hairline/crown.",
            "Feel a deep stretch in the long head of triceps.",
            "Extend elbows to press bar back to starting angled position.",
        ],
        "breathing_pattern": "Inhale as you lower bar to forehead; exhale as you extend arms.",
        "mind_muscle_cue": "Keep elbows pointing straight at ceiling and squeeze triceps at full extension.",
        "common_mistakes": [
            "Flaring elbows wide out to sides.",
            "Turning movement into a close-grip press.",
        ],
    },
    {
        "name": "Overhead Dumbbell Triceps Extension",
        "muscle_group": MuscleGroup.TRICEPS,
        "secondary_muscles": "Triceps Long Head",
        "equipment": "Dumbbell",
        "instructions": "Hold single dumbbell with both hands overhead, bend elbows to lower weight behind neck, press to lockout.",
        "media_url": "https://images.unsplash.com/photo-1532029837206-abbe2b7620e3?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Triceps Brachii Long Head (Full Stretch Overhead)",
            "secondary": ["Lateral & Medial Heads"],
            "stabilizers": ["Core & Shoulders"],
        },
        "setup_steps": [
            "Sit on a bench with back support, holding a heavy dumbbell with both hands under inner plate.",
            "Press dumbbell directly overhead with elbows tucked close to ears.",
        ],
        "execution_steps": [
            "Lower dumbbell behind head by bending elbows while keeping upper arms vertical.",
            "Descend until you feel full stretch in triceps.",
            "Press dumbbell back overhead to full lockout.",
        ],
        "breathing_pattern": "Inhale as you lower behind head; exhale as you press overhead.",
        "mind_muscle_cue": "Feel the stretch deep in the back of your arm before contracting up.",
        "common_mistakes": [
            "Flaring elbows wide out to sides.",
            "Arching lower back excessively.",
        ],
    },

    # ==================== LEGS ====================
    {
        "name": "Barbell Back Squat",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Glutes, Hamstrings, Core",
        "equipment": "Barbell & Squat Rack",
        "instructions": "Rest bar across upper back, descend with knees tracking over toes until thighs are parallel, drive up explosively.",
        "media_url": "https://images.unsplash.com/photo-1574680096145-d05b474e2155?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Quadriceps & Gluteus Maximus",
            "secondary": ["Hamstrings", "Adductors", "Erector Spinae"],
            "stabilizers": ["Core & Abdominals", "Calves"],
        },
        "setup_steps": [
            "Step under bar resting it across upper traps, grip bar firmly.",
            "Unrack with a solid 2-step walkout, setting feet slightly wider than shoulders with toes flared 15-30 degrees.",
            "Take deep breath and brace core 360 degrees.",
        ],
        "execution_steps": [
            "Hinge hips and bend knees simultaneously, pushing knees outward in line with toes.",
            "Descend until hip crease is level with or below top of knee (parallel depth).",
            "Drive through mid-foot and stand tall, squeezing glutes at the top.",
        ],
        "breathing_pattern": "Deep inhale and core brace at top; descend and ascend, exhaling past sticking point.",
        "mind_muscle_cue": "Spread the floor apart with your feet and drive hips straight up.",
        "common_mistakes": [
            "Knees caving inward on ascent (valgus collapse).",
            "Heels lifting off the floor.",
            "Rounding lower back at bottom (butt wink).",
        ],
    },
    {
        "name": "Leg Press",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Quads, Glutes",
        "equipment": "45-Degree Leg Press Machine",
        "instructions": "Position feet hip-width on sled, release safety, lower sled until knees reach 90 degrees, press platform away.",
        "media_url": "https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Quadriceps (Vastus Lateralis, Medialis, Intermedius)",
            "secondary": ["Gluteus Maximus", "Adductors"],
            "stabilizers": ["Hamstrings", "Calves"],
        },
        "setup_steps": [
            "Sit firmly with back and head supported against backrest.",
            "Place feet shoulder-width on platform at middle height.",
            "Disengage safety levers holding side handles firmly.",
        ],
        "execution_steps": [
            "Lower sled smoothly until knees form a 90-degree angle.",
            "Ensure lower back stays pinned to seat without curling up.",
            "Press through mid-foot and heels to push sled back up without hyperextending knees.",
        ],
        "breathing_pattern": "Inhale as sled descends; exhale forcefully as you press platform away.",
        "mind_muscle_cue": "Drive through the whole foot and keep tension continuous on the quads.",
        "common_mistakes": [
            "Locking knees violently at the top (dangerous joint hyperextension).",
            "Allowing lower back to curl off the seat at bottom.",
        ],
    },
    {
        "name": "Romanian Deadlift (RDL)",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Hamstrings, Glutes, Lower Back",
        "equipment": "Barbell / Dumbbells",
        "instructions": "Soft knees, hinge hips straight back while sliding bar down shins until deep hamstring stretch, squeeze glutes to return.",
        "media_url": "https://images.unsplash.com/photo-1534367507873-d2d7e24c797f?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Hamstrings & Gluteus Maximus",
            "secondary": ["Erector Spinae", "Adductor Magnus"],
            "stabilizers": ["Latissimus Dorsi", "Core", "Forearms"],
        },
        "setup_steps": [
            "Stand tall holding barbell with shoulder-width overhand grip.",
            "Maintain a soft unlock in knees (15 degrees) that stays fixed throughout.",
            "Pack shoulders back and brace core.",
        ],
        "execution_steps": [
            "Push hips straight backward toward the wall behind you.",
            "Slide bar down along thighs and shins until deep hamstring stretch.",
            "Drive hips forward forcefully to return to standing position, squeezing glutes.",
        ],
        "breathing_pattern": "Inhale and brace before hip hinge; exhale as hips thrust forward to lockout.",
        "mind_muscle_cue": "Imagine pushing a car door shut with your buttocks while keeping chest proud.",
        "common_mistakes": [
            "Bending knees into a squat instead of hinging hips back.",
            "Allowing bar to drift away from legs.",
            "Rounding the spine.",
        ],
    },
    {
        "name": "Leg Extensions",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Quadriceps Isolation",
        "equipment": "Leg Extension Machine",
        "instructions": "Sit with back supported, hook shins beneath roller pad, extend legs fully and hold quad squeeze for 1 second.",
        "media_url": "https://images.unsplash.com/photo-1581009146145-b5ef050c2e1e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Rectus Femoris & Quadriceps Isolation",
            "secondary": ["Vastus Medialis (Teardrop)"],
            "stabilizers": ["Core"],
        },
        "setup_steps": [
            "Align knee joints with machine's pivot point axis.",
            "Position lower pad comfortably against lower shins just above ankles.",
        ],
        "execution_steps": [
            "Extend legs upward until knees are straight.",
            "Hold contraction for 1 second squeezing quads intensely.",
            "Lower weight smoothly over 3 seconds without letting weight stack crash.",
        ],
        "breathing_pattern": "Exhale as you extend legs; inhale as you lower.",
        "mind_muscle_cue": "Squeeze the front of your thighs so hard you see the quadriceps separation.",
        "common_mistakes": [
            "Kicking weight up with explosive momentum.",
            "Setting seat too far forward or back misaligning knee axis.",
        ],
    },
    {
        "name": "Lying Leg Curls",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Hamstrings Isolation",
        "equipment": "Leg Curl Machine",
        "instructions": "Lie prone on machine, curl pad towards glutes with controlled tempo, lower slowly resisting weight.",
        "media_url": "https://images.unsplash.com/photo-1605296867304-46d5465a13f1?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Hamstrings (Biceps Femoris, Semitendinosus, Semimembranosus)",
            "secondary": ["Gastrocnemius (Calves)"],
            "stabilizers": ["Glutes"],
        },
        "setup_steps": [
            "Lie prone on bench, aligning knees with the machine pivot point.",
            "Position roller pad behind ankles just below calf muscles.",
        ],
        "execution_steps": [
            "Curl pad upward towards buttocks keeping hips pressed into bench.",
            "Hold peak contraction for 1 second.",
            "Lower weight slowly over 3 seconds under full tension.",
        ],
        "breathing_pattern": "Exhale as you curl heels to glutes; inhale as you lower.",
        "mind_muscle_cue": "Keep hips pinned to pad so hamstrings do 100% of the work.",
        "common_mistakes": [
            "Lifting hips off the bench to assist the curl.",
            "Swinging weights with sudden jerk.",
        ],
    },
    {
        "name": "Standing Calf Raises",
        "muscle_group": MuscleGroup.LEGS,
        "secondary_muscles": "Gastrocnemius, Soleus",
        "equipment": "Calf Raise Machine / Step",
        "instructions": "Lower heels fully for deep calf stretch, push through balls of feet to highest contraction point, pause.",
        "media_url": "https://images.unsplash.com/photo-1599058917212-d750089bc07e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Gastrocnemius (Upper Calf Diamond)",
            "secondary": ["Soleus", "Plantaris"],
            "stabilizers": ["Foot Arch", "Core"],
        },
        "setup_steps": [
            "Place balls of feet on edge of platform with heels hanging off.",
            "Rest shoulder pads comfortably on upper traps with knees straight but unlocked.",
        ],
        "execution_steps": [
            "Lower heels fully below platform level for a deep 2-second calf stretch.",
            "Drive forcefully through big toes to peak extension.",
            "Hold contraction at top for 2 seconds before descending.",
        ],
        "breathing_pattern": "Exhale as you rise up onto toes; inhale as you lower heels.",
        "mind_muscle_cue": "Push straight through the ball of the big toe to maximize calf contraction.",
        "common_mistakes": [
            "Bouncing quickly off the Achilles tendon without pausing at the bottom.",
            "Bending knees to bounce up.",
        ],
    },

    # ==================== CORE ====================
    {
        "name": "Hanging Leg Raises",
        "muscle_group": MuscleGroup.CORE,
        "secondary_muscles": "Lower Abs, Hip Flexors, Grip",
        "equipment": "Pull-up Bar",
        "instructions": "Hang steadily from bar, contract lower abdominals to raise legs to horizontal without swinging momentum.",
        "media_url": "https://images.unsplash.com/photo-1599058917212-d750089bc07e?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Rectus Abdominis (Lower Region)",
            "secondary": ["Iliopsoas (Hip Flexors)", "Obliques"],
            "stabilizers": ["Forearms (Grip)", "Lats"],
        },
        "setup_steps": [
            "Hang from pull-up bar with overhand grip and legs straight together.",
            "Engage shoulders so you are not hanging passively.",
        ],
        "execution_steps": [
            "Tilt pelvis upward and raise legs forward until at least parallel to floor.",
            "Hold for 1 second at top without swinging.",
            "Lower legs slowly with full abdominal control.",
        ],
        "breathing_pattern": "Exhale as you raise legs; inhale as you lower legs.",
        "mind_muscle_cue": "Roll your pelvis toward your ribcage rather than just swinging legs up.",
        "common_mistakes": [
            "Swinging body back and forth using momentum.",
            "Arching lower back on the way down.",
        ],
    },
    {
        "name": "Plank Hold",
        "muscle_group": MuscleGroup.CORE,
        "secondary_muscles": "Transverse Abdominis, Shoulders, Glutes",
        "equipment": "Exercise Mat",
        "instructions": "Rest on forearms and toes, maintain flat neutral spine, aggressively brace core as if anticipating a punch.",
        "media_url": "https://images.unsplash.com/photo-1598971639058-fab3c3109a00?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Transverse Abdominis (Deep Core Belt) & Rectus Abdominis",
            "secondary": ["Internal & External Obliques", "Gluteus Maximus"],
            "stabilizers": ["Anterior Deltoids", "Quadriceps"],
        },
        "setup_steps": [
            "Place forearms on floor with elbows directly below shoulders.",
            "Extend legs back on toes, body forming a straight horizontal line.",
        ],
        "execution_steps": [
            "Squeeze glutes tightly, pull belly button into spine, and lock quads.",
            "Tuck chin slightly keeping neck neutral.",
            "Hold rigid isometric contraction for the target time interval.",
        ],
        "breathing_pattern": "Shallow, rhythmic belly breaths while maintaining continuous core brace.",
        "mind_muscle_cue": "Pull your elbows and toes toward each other isometrically to intensify core tension.",
        "common_mistakes": [
            "Sagging hips toward floor causing lumbar strain.",
            "Piking hips high up into the air.",
        ],
    },
    {
        "name": "Cable Woodchoppers",
        "muscle_group": MuscleGroup.CORE,
        "secondary_muscles": "Obliques, Rotational Core",
        "equipment": "Cable Machine",
        "instructions": "Hold handle with both hands diagonally across body, pivot feet and rotate torso forcefully engaging obliques.",
        "media_url": "https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Internal & External Obliques (Rotational Power)",
            "secondary": ["Transverse Abdominis", "Deltoids"],
            "stabilizers": ["Hips & Glutes"],
        },
        "setup_steps": [
            "Set cable pulley at high position, attach single handle.",
            "Stand sideways to machine with feet wider than shoulders.",
            "Hold handle with both hands and arms extended across upper shoulder.",
        ],
        "execution_steps": [
            "Rotate torso diagonally downward across body toward opposite hip.",
            "Pivot rear foot as hips rotate.",
            "Control return back to starting position over 3 seconds.",
        ],
        "breathing_pattern": "Exhale forcefully on the downward chop; inhale on the return.",
        "mind_muscle_cue": "Initiate the rotation from your core and waist rather than pulling with arms.",
        "common_mistakes": [
            "Bending arms and pulling with biceps.",
            "Not pivoting back foot, putting rotational torque on knee joint.",
        ],
    },

    # ==================== CARDIO & CONDITIONING ====================
    {
        "name": "Treadmill Incline Sprints",
        "muscle_group": MuscleGroup.CARDIO,
        "secondary_muscles": "Calves, Quads, Hamstrings",
        "equipment": "Treadmill",
        "instructions": "Set incline to 4-8%, perform intervals of 30 seconds sprint followed by 45 seconds active walking recovery.",
        "media_url": "https://images.unsplash.com/photo-1538805060514-97d9cc17730c?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Cardiovascular Aerobic/Anaerobic Capacity & Glutes",
            "secondary": ["Quadriceps", "Hamstrings", "Gastrocnemius"],
            "stabilizers": ["Core"],
        },
        "setup_steps": [
            "Set treadmill incline to 4-8% and allow belt to reach target sprint velocity.",
            "Warm up with 2 minutes of brisk walking.",
        ],
        "execution_steps": [
            "Step onto belt carefully holding side rails until in sync.",
            "Sprint with high knee drive and upright posture for 30 seconds.",
            "Straddle the side rails and walk at recovery speed for 45 seconds.",
        ],
        "breathing_pattern": "Deep rhythmic belly breathing, avoiding shallow panting.",
        "mind_muscle_cue": "Drive through the balls of feet and maintain powerful arm pump.",
        "common_mistakes": [
            "Holding onto front console while sprinting.",
            "Leaning backward on an incline.",
        ],
    },
    {
        "name": "Stationary Bike HIIT",
        "muscle_group": MuscleGroup.CARDIO,
        "secondary_muscles": "Legs, Cardiovascular Capacity",
        "equipment": "Spin Bike / Upright Bike",
        "instructions": "Perform high-intensity pedal bursts at heavy resistance alternating with steady cadence recovery.",
        "media_url": "https://images.unsplash.com/photo-1517838277536-f5f99be501cd?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Quadriceps & Cardiovascular System",
            "secondary": ["Gluteus Maximus", "Hamstrings", "Calves"],
            "stabilizers": ["Core"],
        },
        "setup_steps": [
            "Adjust saddle height to hip level when standing next to bike.",
            "Strap feet securely into pedals with balls of feet over pedal axle.",
        ],
        "execution_steps": [
            "Pedal at maximum effort (above 100 RPM) against moderate-heavy resistance for 20 seconds.",
            "Dial resistance back and pedal smoothly at 60 RPM for 40 seconds recovery.",
            "Repeat for prescribed intervals.",
        ],
        "breathing_pattern": "Continuous rhythmic oxygen intake, keeping chest open.",
        "mind_muscle_cue": "Push and pull pedals in complete circular strokes.",
        "common_mistakes": [
            "Seat set too low causing knee joint friction.",
            "Slouching shoulders over handlebars.",
        ],
    },
    {
        "name": "Rowing Machine Intervals",
        "muscle_group": MuscleGroup.CARDIO,
        "secondary_muscles": "Back, Shoulders, Legs, Core",
        "equipment": "Concept 2 Rower",
        "instructions": "Drive powerfully with legs, lean slightly back, pull handle smoothly into lower ribs, return with controlled pace.",
        "media_url": "https://images.unsplash.com/photo-1541534741688-6078c6bfb5c5?w=800&auto=format&fit=crop&q=60",
        "muscle_activation": {
            "primary": "Full Posterior Chain (Hamstrings, Glutes, Lats)",
            "secondary": ["Quadriceps", "Biceps", "Core"],
            "stabilizers": ["Upper Back & Rhomboids"],
        },
        "setup_steps": [
            "Fasten foot straps over widest part of shoes.",
            "Set damper to 4-6 for optimal aerobic training resistance.",
            "Hold handle with relaxed overhand grip and flat wrists.",
        ],
        "execution_steps": [
            "Catch: Knees bent, shins vertical, torso tilted slightly forward.",
            "Drive: Push aggressively through legs, swing torso back 10 degrees, then pull handle to lower sternum.",
            "Recovery: Extend arms, hinge torso forward, then slide knees back to catch.",
        ],
        "breathing_pattern": "Exhale forcefully on the drive; inhale smoothly on the recovery slide.",
        "mind_muscle_cue": "60% legs, 20% core swing, 20% arm pull.",
        "common_mistakes": [
            "Bending knees before arms have extended on recovery.",
            "Pulling with arms before legs have driven.",
        ],
    },
]


def seed_master_exercises(db: Session) -> int:
    """Seed or update master exercises with execution guides and muscle cues."""
    updated_count = 0
    created_count = 0

    for ex_data in MASTER_EXERCISES:
        existing = db.execute(
            select(Exercise).where(
                Exercise.gym_id.is_(None),
                Exercise.name == ex_data["name"],
            )
        ).scalar_one_or_none()

        if existing:
            # Update execution guides and muscle previews
            existing.setup_steps = ex_data.get("setup_steps")
            existing.execution_steps = ex_data.get("execution_steps")
            existing.breathing_pattern = ex_data.get("breathing_pattern")
            existing.mind_muscle_cue = ex_data.get("mind_muscle_cue")
            existing.common_mistakes = ex_data.get("common_mistakes")
            existing.muscle_activation = ex_data.get("muscle_activation")
            existing.instructions = ex_data.get("instructions")
            existing.equipment = ex_data.get("equipment")
            existing.secondary_muscles = ex_data.get("secondary_muscles")
            updated_count += 1
        else:
            exercise = Exercise(
                gym_id=None,
                name=ex_data["name"],
                muscle_group=ex_data["muscle_group"],
                secondary_muscles=ex_data.get("secondary_muscles"),
                equipment=ex_data.get("equipment"),
                instructions=ex_data.get("instructions"),
                media_url=ex_data.get("media_url"),
                setup_steps=ex_data.get("setup_steps"),
                execution_steps=ex_data.get("execution_steps"),
                breathing_pattern=ex_data.get("breathing_pattern"),
                mind_muscle_cue=ex_data.get("mind_muscle_cue"),
                common_mistakes=ex_data.get("common_mistakes"),
                muscle_activation=ex_data.get("muscle_activation"),
                is_custom=False,
            )
            db.add(exercise)
            created_count += 1

    db.commit()
    return created_count + updated_count


if __name__ == "__main__":
    from app.db.session import SessionLocal
    with SessionLocal() as session:
        count = seed_master_exercises(session)
        print(f"Master exercises processed with muscle guides: {count}")
