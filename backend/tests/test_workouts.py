import os
import unittest
from datetime import date, timedelta
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.security import create_access_token, utcnow
from app.core.time import business_today
from app.db.seed_exercises import seed_master_exercises
from app.db.session import get_db
from app.main import app
from app.models import (
    AuthSession,
    Gym,
    GymRole,
    GymUser,
    Member,
    MemberStatus,
    User,
)
from app.models.workout import (
    DayOfWeek,
    DifficultyLevel,
    Exercise,
    MemberWorkoutAssignment,
    MemberWorkoutLog,
    MuscleGroup,
    WorkoutGoal,
    WorkoutPlan,
    WorkoutPlanDay,
    WorkoutPlanExercise,
)


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "MySQL tests are opt-in")
class WorkoutAPITests(unittest.TestCase):
    def setUp(self):
        from app.db.session import engine

        connection = engine.connect()
        self.addCleanup(connection.close)
        transaction = connection.begin()
        self.addCleanup(transaction.rollback)
        self.db = Session(bind=connection, join_transaction_mode="create_savepoint", expire_on_commit=False)
        self.addCleanup(self.db.close)

        def override_db():
            try:
                yield self.db
            finally:
                self.db.rollback()

        app.dependency_overrides[get_db] = override_db
        self.addCleanup(app.dependency_overrides.clear)

        # Seed master exercises if needed
        seed_master_exercises(self.db)

        # Create test users and gyms
        owner = User(
            full_name="Workout Owner",
            email=f"owner-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        trainer = User(
            full_name="Workout Trainer",
            email=f"trainer-{uuid4().hex}@example.com",
            hashed_password="test",
            is_email_verified=True,
        )
        gym_a = Gym(name="Aurum Gold Club", phone="9988776655", email="gold@aurum.com")
        gym_b = Gym(name="Iron Fitness Gym", phone="8877665544", email="iron@fitness.com")

        self.db.add_all([owner, trainer, gym_a, gym_b])
        self.db.flush()

        self.owner = owner
        self.trainer = trainer
        self.gym_a = gym_a
        self.gym_b = gym_b

        # Memberships
        self.db.add_all([
            GymUser(user_id=owner.id, gym_id=gym_a.id, role=GymRole.OWNER),
            GymUser(user_id=trainer.id, gym_id=gym_a.id, role=GymRole.TRAINER),
            GymUser(user_id=owner.id, gym_id=gym_b.id, role=GymRole.OWNER),
        ])

        # Test members
        self.member1 = Member(
            gym_id=gym_a.id,
            member_code="MEM-001",
            full_name="Arjun Rampal",
            phone="9876543210",
            status=MemberStatus.ACTIVE,
        )
        self.member2 = Member(
            gym_id=gym_a.id,
            member_code="MEM-002",
            full_name="Pooja Hegde",
            phone="9876543211",
            status=MemberStatus.ACTIVE,
        )
        self.member_b = Member(
            gym_id=gym_b.id,
            member_code="MEM-B01",
            full_name="Rohit Sharma",
            phone="9876543299",
            status=MemberStatus.ACTIVE,
        )
        self.db.add_all([self.member1, self.member2, self.member_b])
        self.db.flush()

        # Auth tokens
        owner_session = AuthSession(
            id=uuid4().hex,
            user_id=owner.id,
            expires_at=utcnow() + timedelta(days=1),
        )
        self.db.add(owner_session)
        self.db.commit()

        token = create_access_token(owner.id, owner_session.id)
        self.client = TestClient(app)
        self.client.headers.update({"Authorization": f"Bearer {token}"})

    def test_list_exercises_and_filtering(self):
        res = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/exercises")
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertGreaterEqual(data["total"], 25)
        names = [item["name"] for item in data["items"]]
        self.assertIn("Barbell Bench Press", names)
        self.assertIn("Barbell Deadlift", names)
        self.assertIn("Barbell Back Squat", names)

        bench_item = next(item for item in data["items"] if item["name"] == "Barbell Bench Press")
        self.assertIsNotNone(bench_item.get("muscle_activation"))
        self.assertIn("Pectoralis", str(bench_item["muscle_activation"]))
        self.assertGreater(len(bench_item.get("setup_steps") or []), 0)
        self.assertIsNotNone(bench_item.get("mind_muscle_cue"))

        # Filter by chest
        res_chest = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/exercises?muscle_group=chest")
        self.assertEqual(res_chest.status_code, 200)
        chest_data = res_chest.json()
        for item in chest_data["items"]:
            self.assertEqual(item["muscle_group"], "chest")

        # Search by keyword
        res_search = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/exercises?search=bench")
        self.assertEqual(res_search.status_code, 200)
        search_data = res_search.json()
        self.assertGreaterEqual(search_data["total"], 1)
        self.assertTrue(any("bench" in item["name"].lower() for item in search_data["items"]))

    def test_create_and_delete_custom_exercise(self):
        create_payload = {
            "name": "Custom Bulgarian Split Squat",
            "muscle_group": "legs",
            "secondary_muscles": "Glutes, Hamstrings",
            "equipment": "Dumbbells & Bench",
            "instructions": "Place rear foot on bench, descend into single-leg squat, drive through front heel.",
        }
        res = self.client.post(f"/api/v1/gyms/{self.gym_a.id}/exercises", json=create_payload)
        self.assertEqual(res.status_code, 201)
        created = res.json()
        self.assertEqual(created["name"], "Custom Bulgarian Split Squat")
        self.assertTrue(created["is_custom"])
        self.assertEqual(created["gym_id"], self.gym_a.id)

        # Duplicate should fail
        res_dup = self.client.post(f"/api/v1/gyms/{self.gym_a.id}/exercises", json=create_payload)
        self.assertEqual(res_dup.status_code, 400)

        # Delete custom exercise
        del_res = self.client.delete(f"/api/v1/gyms/{self.gym_a.id}/exercises/{created['id']}")
        self.assertEqual(del_res.status_code, 200)

    def test_create_and_read_workout_plan(self):
        # Fetch an exercise ID
        bench = self.db.scalar(select(Exercise).where(Exercise.name == "Barbell Bench Press"))
        squat = self.db.scalar(select(Exercise).where(Exercise.name == "Barbell Back Squat"))

        plan_payload = {
            "name": "Elite Push-Pull-Legs Split",
            "description": "Comprehensive 3-day split for muscle hypertrophy",
            "goal": "muscle_building",
            "difficulty": "intermediate",
            "duration_weeks": 8,
            "days": [
                {
                    "day_of_week": "monday",
                    "title": "Push Day - Chest, Shoulders & Triceps",
                    "is_rest_day": False,
                    "order_index": 0,
                    "exercises": [
                        {
                            "exercise_id": bench.id,
                            "order_index": 0,
                            "sets": 4,
                            "reps": "8-10",
                            "rest_seconds": 90,
                            "notes": "Pyramid up to heavy working set",
                        }
                    ],
                },
                {
                    "day_of_week": "wednesday",
                    "title": "Legs Day - Quads & Hamstrings",
                    "is_rest_day": False,
                    "order_index": 1,
                    "exercises": [
                        {
                            "exercise_id": squat.id,
                            "order_index": 0,
                            "sets": 4,
                            "reps": "6-8",
                            "rest_seconds": 120,
                            "notes": "Focus on deep parallel depth",
                        }
                    ],
                },
                {
                    "day_of_week": "sunday",
                    "title": "Active Recovery & Mobility",
                    "is_rest_day": True,
                    "order_index": 2,
                    "exercises": [],
                },
            ],
        }

        res = self.client.post(f"/api/v1/gyms/{self.gym_a.id}/workout-plans", json=plan_payload)
        self.assertEqual(res.status_code, 201)
        plan = res.json()
        self.assertEqual(plan["name"], "Elite Push-Pull-Legs Split")
        self.assertEqual(len(plan["days"]), 3)
        self.assertEqual(plan["days"][0]["day_of_week"], "monday")
        self.assertEqual(len(plan["days"][0]["exercises"]), 1)
        self.assertEqual(plan["days"][0]["exercises"][0]["exercise"]["name"], "Barbell Bench Press")

        # Read single plan
        read_res = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/workout-plans/{plan['id']}")
        self.assertEqual(read_res.status_code, 200)
        self.assertEqual(read_res.json()["id"], plan["id"])

        # List plans
        list_res = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/workout-plans")
        self.assertEqual(list_res.status_code, 200)
        self.assertGreaterEqual(list_res.json()["total"], 1)

    def test_assign_workout_to_member_and_today_workout(self):
        # Create a workout plan with today's day of week
        today = business_today()
        today_dow = today.strftime("%A").lower()
        bench = self.db.scalar(select(Exercise).where(Exercise.name == "Barbell Bench Press"))

        plan_payload = {
            "name": "Today Active Plan",
            "goal": "strength",
            "difficulty": "advanced",
            "duration_weeks": 4,
            "days": [
                {
                    "day_of_week": today_dow,
                    "title": f"Power Session ({today_dow.capitalize()})",
                    "is_rest_day": False,
                    "exercises": [
                        {
                            "exercise_id": bench.id,
                            "sets": 5,
                            "reps": "5",
                            "rest_seconds": 180,
                            "notes": "5x5 heavy strength protocol",
                        }
                    ],
                }
            ],
        }
        res_plan = self.client.post(f"/api/v1/gyms/{self.gym_a.id}/workout-plans", json=plan_payload)
        self.assertEqual(res_plan.status_code, 201)
        plan_id = res_plan.json()["id"]

        # Before assignment: today-workout should indicate no active routine
        today_before = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/today-workout")
        self.assertEqual(today_before.status_code, 200)
        self.assertFalse(today_before.json()["has_active_plan"])

        # Assign workout plan
        assign_payload = {
            "workout_plan_id": plan_id,
            "start_date": str(today),
            "notes": "Focus on form and progression",
        }
        res_assign = self.client.post(
            f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/workout-assignments",
            json=assign_payload,
        )
        self.assertEqual(res_assign.status_code, 201)
        assign_data = res_assign.json()
        self.assertEqual(assign_data["workout_plan_id"], plan_id)
        self.assertTrue(assign_data["is_active"])

        # Now check today's workout
        today_after = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/today-workout")
        self.assertEqual(today_after.status_code, 200)
        today_data = today_after.json()
        self.assertTrue(today_data["has_active_plan"])
        self.assertFalse(today_data["is_rest_day"])
        self.assertEqual(len(today_data["exercises"]), 1)
        self.assertEqual(today_data["exercises"][0]["exercise"]["name"], "Barbell Bench Press")
        self.assertFalse(today_data["is_completed_today"])

        # Log workout completion
        log_payload = {
            "workout_plan_id": plan_id,
            "duration_minutes": 55,
            "completed_exercises_count": 1,
            "total_exercises_count": 1,
            "status": "completed",
            "feedback_notes": "Great session, felt strong on bench press!",
        }
        res_log = self.client.post(
            f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/workout-logs",
            json=log_payload,
        )
        self.assertEqual(res_log.status_code, 201)
        log_data = res_log.json()
        self.assertEqual(log_data["duration_minutes"], 55)
        self.assertEqual(log_data["status"], "completed")

        # Today workout should now show completed
        today_completed = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/today-workout")
        self.assertTrue(today_completed.json()["is_completed_today"])

        # Check member workout logs history
        history_res = self.client.get(f"/api/v1/gyms/{self.gym_a.id}/members/{self.member1.id}/workout-logs")
        self.assertEqual(history_res.status_code, 200)
        self.assertEqual(history_res.json()["total"], 1)

    def test_tenant_isolation(self):
        # Create plan in Gym A
        plan_a = WorkoutPlan(
            gym_id=self.gym_a.id,
            name="Confidential Gym A Routine",
            goal=WorkoutGoal.FAT_LOSS,
            difficulty=DifficultyLevel.BEGINNER,
        )
        self.db.add(plan_a)
        self.db.flush()

        # Query from Gym B -> should not find it
        res = self.client.get(f"/api/v1/gyms/{self.gym_b.id}/workout-plans/{plan_a.id}")
        self.assertEqual(res.status_code, 404)
