from app.db.session import SessionLocal
from app.models import Gym, Member, User
from app.models.workout import DayOfWeek, DifficultyLevel, Exercise, MemberWorkoutAssignment, MemberWorkoutLog, MuscleGroup, WorkoutGoal, WorkoutPlan, WorkoutPlanDay, WorkoutPlanExercise
from sqlalchemy import select

def seed_demo():
    with SessionLocal() as db:
        # Find owner gym
        owner = db.scalar(select(User).where(User.email == "owner@gmail.com"))
        if not owner:
            print("Owner not found")
            return
        gym = db.scalar(select(Gym).join(Gym.user_memberships).where(Gym.user_memberships.any(user_id=owner.id)))
        if not gym:
            print("Gym not found")
            return
        
        member = db.scalar(select(Member).where(Member.gym_id == gym.id))

        # Check if plan already exists
        plan = db.scalar(select(WorkoutPlan).where(WorkoutPlan.gym_id == gym.id, WorkoutPlan.name == "Hypertrophy Push-Pull-Legs Split"))
        if not plan:
            plan = WorkoutPlan(
                gym_id=gym.id,
                created_by_user_id=owner.id,
                name="Hypertrophy Push-Pull-Legs Split",
                description="8-week premier aesthetic body recomposition and progressive overload protocol.",
                goal=WorkoutGoal.MUSCLE_BUILDING,
                difficulty=DifficultyLevel.INTERMEDIATE,
                duration_weeks=8,
                is_active=True,
            )
            db.add(plan)
            db.flush()

            bench = db.scalar(select(Exercise).where(Exercise.name == "Barbell Bench Press"))
            incline = db.scalar(select(Exercise).where(Exercise.name == "Incline Dumbbell Press"))
            deadlift = db.scalar(select(Exercise).where(Exercise.name == "Barbell Deadlift"))
            squat = db.scalar(select(Exercise).where(Exercise.name == "Barbell Back Squat"))

            # Mon: Push
            d1 = WorkoutPlanDay(workout_plan_id=plan.id, day_of_week=DayOfWeek.MONDAY, title="Chest, Delts & Triceps Power", is_rest_day=False, order_index=0)
            db.add(d1)
            db.flush()
            if bench:
                db.add(WorkoutPlanExercise(workout_plan_day_id=d1.id, exercise_id=bench.id, order_index=0, sets=4, reps="8-10", rest_seconds=90, notes="Pyramid weight up each set"))
            if incline:
                db.add(WorkoutPlanExercise(workout_plan_day_id=d1.id, exercise_id=incline.id, order_index=1, sets=3, reps="10-12", rest_seconds=60, notes="30 degree incline"))

            # Tue: Pull
            d2 = WorkoutPlanDay(workout_plan_id=plan.id, day_of_week=DayOfWeek.TUESDAY, title="Back & Biceps Thickness", is_rest_day=False, order_index=1)
            db.add(d2)
            db.flush()
            if deadlift:
                db.add(WorkoutPlanExercise(workout_plan_day_id=d2.id, exercise_id=deadlift.id, order_index=0, sets=4, reps="6-8", rest_seconds=120, notes="Maintain neutral spine"))

            # Wed: Legs
            d3 = WorkoutPlanDay(workout_plan_id=plan.id, day_of_week=DayOfWeek.WEDNESDAY, title="Quads & Hamstrings Hypertrophy", is_rest_day=False, order_index=2)
            db.add(d3)
            db.flush()
            if squat:
                db.add(WorkoutPlanExercise(workout_plan_day_id=d3.id, exercise_id=squat.id, order_index=0, sets=4, reps="8-10", rest_seconds=90, notes="Full parallel depth"))

            # Sun: Rest
            d4 = WorkoutPlanDay(workout_plan_id=plan.id, day_of_week=DayOfWeek.SUNDAY, title="Active Recovery & Mobility", is_rest_day=True, order_index=3)
            db.add(d4)

            # Plan 2: Metabolic Conditioning
            plan2 = WorkoutPlan(
                gym_id=gym.id,
                created_by_user_id=owner.id,
                name="Elite HIIT & Fat Shred Protocol",
                description="High intensity metabolic conditioning and endurance intervals for rapid fat reduction.",
                goal=WorkoutGoal.FAT_LOSS,
                difficulty=DifficultyLevel.BEGINNER,
                duration_weeks=6,
                is_active=True,
            )
            db.add(plan2)
            db.flush()

            db.commit()
            print("Created demo workout plans!")

        if member and plan:
            assign = db.scalar(select(MemberWorkoutAssignment).where(MemberWorkoutAssignment.gym_id == gym.id, MemberWorkoutAssignment.member_id == member.id))
            if not assign:
                assign = MemberWorkoutAssignment(
                    gym_id=gym.id,
                    member_id=member.id,
                    workout_plan_id=plan.id,
                    assigned_by_user_id=owner.id,
                    is_active=True,
                    notes="Focus on form and gradual overload.",
                )
                db.add(assign)
                db.flush()

                # Also add a sample log
                log = MemberWorkoutLog(
                    gym_id=gym.id,
                    member_id=member.id,
                    workout_plan_id=plan.id,
                    completed_exercises_count=2,
                    total_exercises_count=2,
                    duration_minutes=50,
                    status="completed",
                    feedback_notes="Felt energized, completed all prescribed working sets.",
                )
                db.add(log)
                db.commit()
                print("Created demo member assignment and workout log!")

if __name__ == "__main__":
    seed_demo()
