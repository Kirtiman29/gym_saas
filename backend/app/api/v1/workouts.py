from datetime import date
from typing import Annotated

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import selectinload

from app.api.deps import Database, GymAccess
from app.core.time import business_today
from app.models.gym_user import GymRole
from app.models.member import Member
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
from app.schemas.workout import (
    AssignWorkoutPayload,
    ExerciseCreate,
    ExerciseList,
    ExerciseRead,
    ExerciseUpdate,
    MemberWorkoutAssignmentList,
    MemberWorkoutAssignmentRead,
    MemberWorkoutLogList,
    MemberWorkoutLogRead,
    TodayWorkoutRead,
    WorkoutLogCreate,
    WorkoutPlanCreate,
    WorkoutPlanExerciseRead,
    WorkoutPlanList,
    WorkoutPlanRead,
    WorkoutPlanUpdate,
)
from app.services.audit import audit

router = APIRouter(prefix="/gyms/{gym_id}", tags=["Workouts"])


# ==================== EXERCISES ENDPOINTS ====================

@router.get("/exercises", response_model=ExerciseList)
def list_exercises(
    gym_id: int,
    access: GymAccess,
    db: Database,
    muscle_group: MuscleGroup | None = Query(default=None),
    search: str | None = Query(default=None),
):
    query = select(Exercise).where(
        or_(
            Exercise.gym_id.is_(None),
            Exercise.gym_id == gym_id,
        )
    )

    if muscle_group:
        query = query.where(Exercise.muscle_group == muscle_group)

    if search:
        pattern = f"%{search.strip()}%"
        query = query.where(
            or_(
                Exercise.name.ilike(pattern),
                Exercise.equipment.ilike(pattern),
                Exercise.secondary_muscles.ilike(pattern),
            )
        )

    # Order system exercises first, then custom, alphabetically
    query = query.order_by(Exercise.is_custom.asc(), Exercise.muscle_group.asc(), Exercise.name.asc())
    exercises = db.scalars(query).all()

    return ExerciseList(items=list(exercises), total=len(exercises))


@router.post("/exercises", response_model=ExerciseRead, status_code=201)
def create_exercise(
    gym_id: int,
    payload: ExerciseCreate,
    access: GymAccess,
    db: Database,
):
    # Check if duplicate name in this gym or master
    existing = db.execute(
        select(Exercise).where(
            or_(Exercise.gym_id == gym_id, Exercise.gym_id.is_(None)),
            Exercise.name == payload.name.strip(),
        )
    ).scalar_one_or_none()

    if existing:
        raise HTTPException(status_code=400, detail="An exercise with this name already exists")

    exercise = Exercise(
        gym_id=gym_id,
        name=payload.name.strip(),
        muscle_group=payload.muscle_group,
        secondary_muscles=payload.secondary_muscles,
        equipment=payload.equipment,
        instructions=payload.instructions,
        media_url=payload.media_url,
        setup_steps=payload.setup_steps,
        execution_steps=payload.execution_steps,
        breathing_pattern=payload.breathing_pattern,
        mind_muscle_cue=payload.mind_muscle_cue,
        common_mistakes=payload.common_mistakes,
        muscle_activation=payload.muscle_activation,
        is_custom=True,
    )
    db.add(exercise)
    db.commit()
    db.refresh(exercise)

    audit(db, "exercise.created", access.user_id, gym_id)
    return exercise


@router.put("/exercises/{exercise_id}", response_model=ExerciseRead)
def update_exercise(
    gym_id: int,
    exercise_id: int,
    payload: ExerciseUpdate,
    access: GymAccess,
    db: Database,
):
    exercise = db.scalar(
        select(Exercise).where(
            Exercise.id == exercise_id,
            Exercise.gym_id == gym_id,
        )
    )
    if not exercise:
        raise HTTPException(status_code=404, detail="Custom exercise not found")

    update_data = payload.model_dump(exclude_unset=True)
    for field, val in update_data.items():
        setattr(exercise, field, val)

    db.commit()
    db.refresh(exercise)
    audit(db, "exercise.updated", access.user_id, gym_id)
    return exercise


@router.delete("/exercises/{exercise_id}")
def delete_exercise(
    gym_id: int,
    exercise_id: int,
    access: GymAccess,
    db: Database,
):
    exercise = db.scalar(
        select(Exercise).where(
            Exercise.id == exercise_id,
            Exercise.gym_id == gym_id,
        )
    )
    if not exercise:
        raise HTTPException(
            status_code=404,
            detail="Custom exercise not found or cannot delete master exercise",
        )

    db.delete(exercise)
    db.commit()
    audit(db, "exercise.deleted", access.user_id, gym_id)
    return {"status": "deleted", "id": exercise_id}


# ==================== WORKOUT PLANS ENDPOINTS ====================

@router.get("/workout-plans", response_model=WorkoutPlanList)
def list_workout_plans(
    gym_id: int,
    access: GymAccess,
    db: Database,
    goal: WorkoutGoal | None = Query(default=None),
    difficulty: DifficultyLevel | None = Query(default=None),
    search: str | None = Query(default=None),
    is_active: bool | None = Query(default=None),
):
    query = (
        select(WorkoutPlan)
        .options(
            selectinload(WorkoutPlan.days).selectinload(WorkoutPlanDay.exercises).selectinload(WorkoutPlanExercise.exercise)
        )
        .where(WorkoutPlan.gym_id == gym_id)
    )

    if goal:
        query = query.where(WorkoutPlan.goal == goal)
    if difficulty:
        query = query.where(WorkoutPlan.difficulty == difficulty)
    if is_active is not None:
        query = query.where(WorkoutPlan.is_active == is_active)
    if search:
        query = query.where(WorkoutPlan.name.ilike(f"%{search.strip()}%"))

    query = query.order_by(WorkoutPlan.created_at.desc())
    plans = db.scalars(query).all()

    # Calculate active assigned member counts
    result_items: list[WorkoutPlanRead] = []
    for plan in plans:
        assigned_count = db.scalar(
            select(func.count(MemberWorkoutAssignment.id)).where(
                MemberWorkoutAssignment.workout_plan_id == plan.id,
                MemberWorkoutAssignment.is_active.is_(True),
            )
        ) or 0

        plan_read = WorkoutPlanRead.model_validate(plan)
        plan_read.assigned_members_count = assigned_count
        result_items.append(plan_read)

    return WorkoutPlanList(items=result_items, total=len(result_items))


@router.post("/workout-plans", response_model=WorkoutPlanRead, status_code=201)
def create_workout_plan(
    gym_id: int,
    payload: WorkoutPlanCreate,
    access: GymAccess,
    db: Database,
):
    plan = WorkoutPlan(
        gym_id=gym_id,
        created_by_user_id=access.user_id,
        name=payload.name.strip(),
        description=payload.description,
        goal=payload.goal,
        difficulty=payload.difficulty,
        duration_weeks=payload.duration_weeks,
        is_active=True,
    )
    db.add(plan)
    db.flush()

    for day_idx, day_data in enumerate(payload.days):
        plan_day = WorkoutPlanDay(
            workout_plan_id=plan.id,
            day_of_week=day_data.day_of_week,
            title=day_data.title.strip(),
            is_rest_day=day_data.is_rest_day,
            order_index=day_data.order_index if day_data.order_index is not None else day_idx,
        )
        db.add(plan_day)
        db.flush()

        if not day_data.is_rest_day:
            for ex_idx, ex_data in enumerate(day_data.exercises):
                # Verify exercise exists
                ex_exists = db.scalar(
                    select(Exercise).where(
                        Exercise.id == ex_data.exercise_id,
                        or_(Exercise.gym_id.is_(None), Exercise.gym_id == gym_id),
                    )
                )
                if not ex_exists:
                    raise HTTPException(
                        status_code=400,
                        detail=f"Exercise with id {ex_data.exercise_id} not found in catalog",
                    )

                plan_ex = WorkoutPlanExercise(
                    workout_plan_day_id=plan_day.id,
                    exercise_id=ex_data.exercise_id,
                    order_index=ex_data.order_index if ex_data.order_index is not None else ex_idx,
                    sets=ex_data.sets,
                    reps=ex_data.reps,
                    rest_seconds=ex_data.rest_seconds,
                    notes=ex_data.notes,
                )
                db.add(plan_ex)

    db.commit()

    # Re-fetch with all relationships loaded
    full_plan = db.scalar(
        select(WorkoutPlan)
        .options(
            selectinload(WorkoutPlan.days).selectinload(WorkoutPlanDay.exercises).selectinload(WorkoutPlanExercise.exercise)
        )
        .where(WorkoutPlan.id == plan.id)
    )
    audit(db, "workout_plan.created", access.user_id, gym_id)
    plan_read = WorkoutPlanRead.model_validate(full_plan)
    plan_read.assigned_members_count = 0
    return plan_read


@router.get("/workout-plans/{plan_id}", response_model=WorkoutPlanRead)
def get_workout_plan(
    gym_id: int,
    plan_id: int,
    access: GymAccess,
    db: Database,
):
    plan = db.scalar(
        select(WorkoutPlan)
        .options(
            selectinload(WorkoutPlan.days).selectinload(WorkoutPlanDay.exercises).selectinload(WorkoutPlanExercise.exercise)
        )
        .where(WorkoutPlan.id == plan_id, WorkoutPlan.gym_id == gym_id)
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Workout plan not found")

    assigned_count = db.scalar(
        select(func.count(MemberWorkoutAssignment.id)).where(
            MemberWorkoutAssignment.workout_plan_id == plan.id,
            MemberWorkoutAssignment.is_active.is_(True),
        )
    ) or 0

    plan_read = WorkoutPlanRead.model_validate(plan)
    plan_read.assigned_members_count = assigned_count
    return plan_read


@router.put("/workout-plans/{plan_id}", response_model=WorkoutPlanRead)
def update_workout_plan(
    gym_id: int,
    plan_id: int,
    payload: WorkoutPlanUpdate,
    access: GymAccess,
    db: Database,
):
    plan = db.scalar(
        select(WorkoutPlan).where(WorkoutPlan.id == plan_id, WorkoutPlan.gym_id == gym_id)
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Workout plan not found")

    if payload.name is not None:
        plan.name = payload.name.strip()
    if payload.description is not None:
        plan.description = payload.description
    if payload.goal is not None:
        plan.goal = payload.goal
    if payload.difficulty is not None:
        plan.difficulty = payload.difficulty
    if payload.duration_weeks is not None:
        plan.duration_weeks = payload.duration_weeks
    if payload.is_active is not None:
        plan.is_active = payload.is_active

    if payload.days is not None:
        # Delete old days and their exercises (cascade will handle exercises)
        for existing_day in plan.days:
            db.delete(existing_day)
        db.flush()

        # Re-create days and exercises
        for day_idx, day_data in enumerate(payload.days):
            plan_day = WorkoutPlanDay(
                workout_plan_id=plan.id,
                day_of_week=day_data.day_of_week,
                title=day_data.title.strip(),
                is_rest_day=day_data.is_rest_day,
                order_index=day_data.order_index if day_data.order_index is not None else day_idx,
            )
            db.add(plan_day)
            db.flush()

            if not day_data.is_rest_day:
                for ex_idx, ex_data in enumerate(day_data.exercises):
                    plan_ex = WorkoutPlanExercise(
                        workout_plan_day_id=plan_day.id,
                        exercise_id=ex_data.exercise_id,
                        order_index=ex_data.order_index if ex_data.order_index is not None else ex_idx,
                        sets=ex_data.sets,
                        reps=ex_data.reps,
                        rest_seconds=ex_data.rest_seconds,
                        notes=ex_data.notes,
                    )
                    db.add(plan_ex)

    db.commit()

    full_plan = db.scalar(
        select(WorkoutPlan)
        .options(
            selectinload(WorkoutPlan.days).selectinload(WorkoutPlanDay.exercises).selectinload(WorkoutPlanExercise.exercise)
        )
        .where(WorkoutPlan.id == plan.id)
    )
    audit(db, "workout_plan.updated", access.user_id, gym_id)

    assigned_count = db.scalar(
        select(func.count(MemberWorkoutAssignment.id)).where(
            MemberWorkoutAssignment.workout_plan_id == plan.id,
            MemberWorkoutAssignment.is_active.is_(True),
        )
    ) or 0

    plan_read = WorkoutPlanRead.model_validate(full_plan)
    plan_read.assigned_members_count = assigned_count
    return plan_read


@router.delete("/workout-plans/{plan_id}")
def delete_workout_plan(
    gym_id: int,
    plan_id: int,
    access: GymAccess,
    db: Database,
):
    plan = db.scalar(
        select(WorkoutPlan).where(WorkoutPlan.id == plan_id, WorkoutPlan.gym_id == gym_id)
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Workout plan not found")

    # If active assignments exist, soft delete (deactivate)
    active_assignments = db.scalar(
        select(func.count(MemberWorkoutAssignment.id)).where(
            MemberWorkoutAssignment.workout_plan_id == plan.id,
            MemberWorkoutAssignment.is_active.is_(True),
        )
    ) or 0

    if active_assignments > 0:
        plan.is_active = False
        db.commit()
        audit(db, "workout_plan.deactivated", access.user_id, gym_id)
        return {"status": "deactivated", "id": plan_id, "message": "Plan deactivated because active member assignments exist"}

    db.delete(plan)
    db.commit()
    audit(db, "workout_plan.deleted", access.user_id, gym_id)
    return {"status": "deleted", "id": plan_id}


# ==================== MEMBER WORKOUT ASSIGNMENT ENDPOINTS ====================

@router.post("/members/{member_id}/workout-assignments", response_model=MemberWorkoutAssignmentRead, status_code=201)
def assign_workout_to_member(
    gym_id: int,
    member_id: int,
    payload: AssignWorkoutPayload,
    access: GymAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")

    plan = db.scalar(
        select(WorkoutPlan).where(WorkoutPlan.id == payload.workout_plan_id, WorkoutPlan.gym_id == gym_id)
    )
    if not plan:
        raise HTTPException(status_code=404, detail="Workout plan not found")

    # Deactivate any previous active assignments for this member
    prev_assignments = db.scalars(
        select(MemberWorkoutAssignment).where(
            MemberWorkoutAssignment.gym_id == gym_id,
            MemberWorkoutAssignment.member_id == member_id,
            MemberWorkoutAssignment.is_active.is_(True),
        )
    ).all()
    for prev in prev_assignments:
        prev.is_active = False

    assignment = MemberWorkoutAssignment(
        gym_id=gym_id,
        member_id=member_id,
        workout_plan_id=payload.workout_plan_id,
        assigned_by_user_id=access.user_id,
        start_date=payload.start_date or business_today(),
        end_date=payload.end_date,
        is_active=True,
        notes=payload.notes,
    )
    db.add(assignment)
    db.commit()
    db.refresh(assignment)

    audit(db, "workout.assigned", access.user_id, gym_id)

    return MemberWorkoutAssignmentRead(
        id=assignment.id,
        gym_id=assignment.gym_id,
        member_id=assignment.member_id,
        member_name=member.full_name,
        member_code=member.member_code,
        workout_plan_id=plan.id,
        workout_plan_name=plan.name,
        goal=plan.goal,
        difficulty=plan.difficulty,
        assigned_by_user_id=access.user_id,
        assigned_by_name=access.user.full_name if access.user else None,
        start_date=assignment.start_date,
        end_date=assignment.end_date,
        is_active=assignment.is_active,
        notes=assignment.notes,
        created_at=assignment.created_at,
    )


@router.get("/workout-assignments", response_model=MemberWorkoutAssignmentList)
def list_gym_workout_assignments(
    gym_id: int,
    access: GymAccess,
    db: Database,
    is_active: bool | None = Query(default=None),
    search: str | None = Query(default=None),
):
    query = (
        select(MemberWorkoutAssignment)
        .join(Member, Member.id == MemberWorkoutAssignment.member_id)
        .join(WorkoutPlan, WorkoutPlan.id == MemberWorkoutAssignment.workout_plan_id)
        .where(MemberWorkoutAssignment.gym_id == gym_id)
    )

    if is_active is not None:
        query = query.where(MemberWorkoutAssignment.is_active == is_active)
    if search:
        pattern = f"%{search.strip()}%"
        query = query.where(
            or_(
                Member.full_name.ilike(pattern),
                Member.member_code.ilike(pattern),
                WorkoutPlan.name.ilike(pattern),
            )
        )

    query = query.order_by(MemberWorkoutAssignment.created_at.desc())
    assignments = db.scalars(query).all()

    items = [
        MemberWorkoutAssignmentRead(
            id=a.id,
            gym_id=a.gym_id,
            member_id=a.member_id,
            member_name=a.member.full_name,
            member_code=a.member.member_code,
            workout_plan_id=a.workout_plan.id,
            workout_plan_name=a.workout_plan.name,
            goal=a.workout_plan.goal,
            difficulty=a.workout_plan.difficulty,
            assigned_by_user_id=a.assigned_by_user_id,
            assigned_by_name=a.assigner.full_name if a.assigner else None,
            start_date=a.start_date,
            end_date=a.end_date,
            is_active=a.is_active,
            notes=a.notes,
            created_at=a.created_at,
        )
        for a in assignments
    ]
    return MemberWorkoutAssignmentList(items=items, total=len(items))


@router.get("/members/{member_id}/workout-assignments", response_model=MemberWorkoutAssignmentList)
def list_member_workout_assignments(
    gym_id: int,
    member_id: int,
    access: GymAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")

    assignments = db.scalars(
        select(MemberWorkoutAssignment)
        .where(
            MemberWorkoutAssignment.gym_id == gym_id,
            MemberWorkoutAssignment.member_id == member_id,
        )
        .order_by(MemberWorkoutAssignment.created_at.desc())
    ).all()

    items = [
        MemberWorkoutAssignmentRead(
            id=a.id,
            gym_id=a.gym_id,
            member_id=a.member_id,
            member_name=member.full_name,
            member_code=member.member_code,
            workout_plan_id=a.workout_plan.id,
            workout_plan_name=a.workout_plan.name,
            goal=a.workout_plan.goal,
            difficulty=a.workout_plan.difficulty,
            assigned_by_user_id=a.assigned_by_user_id,
            assigned_by_name=a.assigner.full_name if a.assigner else None,
            start_date=a.start_date,
            end_date=a.end_date,
            is_active=a.is_active,
            notes=a.notes,
            created_at=a.created_at,
        )
        for a in assignments
    ]
    return MemberWorkoutAssignmentList(items=items, total=len(items))


# ==================== TODAY WORKOUT & COMPLETION LOGS ====================

@router.get("/members/{member_id}/today-workout", response_model=TodayWorkoutRead)
def get_today_workout(
    gym_id: int,
    member_id: int,
    access: GymAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")

    today = business_today()
    day_name = today.strftime("%A").lower()
    day_enum = DayOfWeek(day_name)

    # Check active workout assignment
    active_assignment = db.scalar(
        select(MemberWorkoutAssignment)
        .options(
            selectinload(MemberWorkoutAssignment.workout_plan)
            .selectinload(WorkoutPlan.days)
            .selectinload(WorkoutPlanDay.exercises)
            .selectinload(WorkoutPlanExercise.exercise)
        )
        .where(
            MemberWorkoutAssignment.gym_id == gym_id,
            MemberWorkoutAssignment.member_id == member_id,
            MemberWorkoutAssignment.is_active.is_(True),
        )
    )

    if not active_assignment or not active_assignment.workout_plan:
        return TodayWorkoutRead(
            has_active_plan=False,
            member_id=member.id,
            member_name=member.full_name,
            day_of_week=day_enum,
            is_rest_day=True,
            day_title="No Active Workout Routine",
            exercises=[],
            is_completed_today=False,
        )

    plan = active_assignment.workout_plan
    # Find matching day
    matching_day = next((d for d in plan.days if d.day_of_week == day_enum), None)

    # Check if workout already logged today
    existing_log = db.scalar(
        select(MemberWorkoutLog).where(
            MemberWorkoutLog.gym_id == gym_id,
            MemberWorkoutLog.member_id == member_id,
            MemberWorkoutLog.log_date == today,
        )
    )

    if not matching_day or matching_day.is_rest_day:
        return TodayWorkoutRead(
            has_active_plan=True,
            member_id=member.id,
            member_name=member.full_name,
            plan_id=plan.id,
            plan_name=plan.name,
            day_of_week=day_enum,
            is_rest_day=True,
            day_title=matching_day.title if matching_day else "Rest & Recovery Day",
            exercises=[],
            is_completed_today=existing_log is not None,
        )

    # Has exercises scheduled today
    ex_reads = [WorkoutPlanExerciseRead.model_validate(ex) for ex in matching_day.exercises]

    return TodayWorkoutRead(
        has_active_plan=True,
        member_id=member.id,
        member_name=member.full_name,
        plan_id=plan.id,
        plan_name=plan.name,
        day_of_week=day_enum,
        is_rest_day=False,
        day_title=matching_day.title,
        exercises=ex_reads,
        is_completed_today=existing_log is not None,
    )


@router.post("/members/{member_id}/workout-logs", response_model=MemberWorkoutLogRead, status_code=201)
def log_workout_completion(
    gym_id: int,
    member_id: int,
    payload: WorkoutLogCreate,
    access: GymAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")

    log_date = payload.log_date or business_today()

    log_entry = MemberWorkoutLog(
        gym_id=gym_id,
        member_id=member_id,
        workout_plan_id=payload.workout_plan_id,
        workout_plan_day_id=payload.workout_plan_day_id,
        log_date=log_date,
        duration_minutes=payload.duration_minutes,
        completed_exercises_count=payload.completed_exercises_count,
        total_exercises_count=payload.total_exercises_count,
        status=payload.status,
        feedback_notes=payload.feedback_notes,
    )
    db.add(log_entry)
    db.commit()
    db.refresh(log_entry)

    audit(db, "workout.logged", access.user_id, gym_id)

    plan_name = log_entry.workout_plan.name if log_entry.workout_plan else None
    day_title = log_entry.plan_day.title if log_entry.plan_day else None

    return MemberWorkoutLogRead(
        id=log_entry.id,
        gym_id=log_entry.gym_id,
        member_id=log_entry.member_id,
        workout_plan_id=log_entry.workout_plan_id,
        workout_plan_name=plan_name,
        workout_plan_day_id=log_entry.workout_plan_day_id,
        day_title=day_title,
        log_date=log_entry.log_date,
        duration_minutes=log_entry.duration_minutes,
        completed_exercises_count=log_entry.completed_exercises_count,
        total_exercises_count=log_entry.total_exercises_count,
        status=log_entry.status,
        feedback_notes=log_entry.feedback_notes,
        created_at=log_entry.created_at,
    )


@router.get("/members/{member_id}/workout-logs", response_model=MemberWorkoutLogList)
def list_member_workout_logs(
    gym_id: int,
    member_id: int,
    access: GymAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
    )
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")

    logs = db.scalars(
        select(MemberWorkoutLog)
        .where(
            MemberWorkoutLog.gym_id == gym_id,
            MemberWorkoutLog.member_id == member_id,
        )
        .order_by(MemberWorkoutLog.log_date.desc(), MemberWorkoutLog.created_at.desc())
    ).all()

    items = [
        MemberWorkoutLogRead(
            id=log.id,
            gym_id=log.gym_id,
            member_id=log.member_id,
            workout_plan_id=log.workout_plan_id,
            workout_plan_name=log.workout_plan.name if log.workout_plan else None,
            workout_plan_day_id=log.workout_plan_day_id,
            day_title=log.plan_day.title if log.plan_day else None,
            log_date=log.log_date,
            duration_minutes=log.duration_minutes,
            completed_exercises_count=log.completed_exercises_count,
            total_exercises_count=log.total_exercises_count,
            status=log.status,
            feedback_notes=log.feedback_notes,
            created_at=log.created_at,
        )
        for log in logs
    ]
    return MemberWorkoutLogList(items=items, total=len(items))
