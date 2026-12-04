from datetime import date, datetime
from pydantic import BaseModel, ConfigDict, Field

from app.models.workout import DayOfWeek, DifficultyLevel, MuscleGroup, WorkoutGoal


# ==================== EXERCISE SCHEMAS ====================

class ExerciseBase(BaseModel):
    name: str = Field(..., min_length=2, max_length=100)
    muscle_group: MuscleGroup
    description: str | None = None
    secondary_muscles: str | None = Field(default=None, max_length=200)
    equipment: str | None = Field(default=None, max_length=100)
    instructions: str | None = None
    media_url: str | None = Field(default=None, max_length=2048)
    setup_steps: list[str] | None = None
    execution_steps: list[str] | None = None
    breathing_pattern: str | None = None
    mind_muscle_cue: str | None = None
    common_mistakes: list[str] | None = None
    muscle_activation: dict | None = None


class ExerciseCreate(ExerciseBase):
    pass


class ExerciseUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    muscle_group: MuscleGroup | None = None
    description: str | None = None
    secondary_muscles: str | None = Field(default=None, max_length=200)
    equipment: str | None = Field(default=None, max_length=100)
    instructions: str | None = None
    media_url: str | None = Field(default=None, max_length=2048)
    setup_steps: list[str] | None = None
    execution_steps: list[str] | None = None
    breathing_pattern: str | None = None
    mind_muscle_cue: str | None = None
    common_mistakes: list[str] | None = None
    muscle_activation: dict | None = None


class ExerciseRead(ExerciseBase):
    id: int
    gym_id: int | None = None
    is_custom: bool = False
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class ExerciseList(BaseModel):
    items: list[ExerciseRead]
    total: int


# ==================== WORKOUT PLAN EXERCISE SCHEMAS ====================

class WorkoutPlanExerciseCreate(BaseModel):
    exercise_id: int
    order_index: int = 0
    sets: int = Field(default=3, ge=1, le=20)
    reps: str = Field(default="10-12", max_length=30)
    rest_seconds: int = Field(default=60, ge=0, le=600)
    notes: str | None = None


class WorkoutPlanExerciseRead(BaseModel):
    id: int
    workout_plan_day_id: int
    exercise_id: int
    order_index: int
    sets: int
    reps: str
    rest_seconds: int
    notes: str | None = None
    exercise: ExerciseRead

    model_config = ConfigDict(from_attributes=True)


# ==================== WORKOUT PLAN DAY SCHEMAS ====================

class WorkoutPlanDayCreate(BaseModel):
    day_of_week: DayOfWeek
    title: str = Field(..., min_length=2, max_length=100)
    is_rest_day: bool = False
    order_index: int = 0
    exercises: list[WorkoutPlanExerciseCreate] = []


class WorkoutPlanDayRead(BaseModel):
    id: int
    workout_plan_id: int
    day_of_week: DayOfWeek
    title: str
    is_rest_day: bool
    order_index: int
    exercises: list[WorkoutPlanExerciseRead] = []

    model_config = ConfigDict(from_attributes=True)


# ==================== WORKOUT PLAN SCHEMAS ====================

class WorkoutPlanCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=120)
    description: str | None = None
    goal: WorkoutGoal = WorkoutGoal.GENERAL_FITNESS
    difficulty: DifficultyLevel = DifficultyLevel.BEGINNER
    duration_weeks: int = Field(default=4, ge=1, le=52)
    days: list[WorkoutPlanDayCreate] = []


class WorkoutPlanUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    description: str | None = None
    goal: WorkoutGoal | None = None
    difficulty: DifficultyLevel | None = None
    duration_weeks: int | None = Field(default=None, ge=1, le=52)
    is_active: bool | None = None
    days: list[WorkoutPlanDayCreate] | None = None


class WorkoutPlanRead(BaseModel):
    id: int
    gym_id: int
    created_by_user_id: int | None = None
    name: str
    description: str | None = None
    goal: WorkoutGoal
    difficulty: DifficultyLevel
    duration_weeks: int
    is_active: bool
    created_at: datetime
    updated_at: datetime
    days: list[WorkoutPlanDayRead] = []
    assigned_members_count: int = 0

    model_config = ConfigDict(from_attributes=True)


class WorkoutPlanList(BaseModel):
    items: list[WorkoutPlanRead]
    total: int


# ==================== MEMBER WORKOUT ASSIGNMENT SCHEMAS ====================

class AssignWorkoutPayload(BaseModel):
    workout_plan_id: int
    start_date: date | None = None
    end_date: date | None = None
    notes: str | None = None


class MemberWorkoutAssignmentRead(BaseModel):
    id: int
    gym_id: int
    member_id: int
    member_name: str
    member_code: str
    workout_plan_id: int
    workout_plan_name: str
    goal: WorkoutGoal
    difficulty: DifficultyLevel
    assigned_by_user_id: int | None = None
    assigned_by_name: str | None = None
    start_date: date
    end_date: date | None = None
    is_active: bool
    notes: str | None = None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class MemberWorkoutAssignmentList(BaseModel):
    items: list[MemberWorkoutAssignmentRead]
    total: int


# ==================== WORKOUT LOG SCHEMAS ====================

class WorkoutLogCreate(BaseModel):
    workout_plan_id: int | None = None
    workout_plan_day_id: int | None = None
    log_date: date | None = None
    duration_minutes: int | None = Field(default=None, ge=1, le=360)
    completed_exercises_count: int = Field(default=0, ge=0)
    total_exercises_count: int = Field(default=0, ge=0)
    status: str = Field(default="completed", max_length=20)
    feedback_notes: str | None = None


class MemberWorkoutLogRead(BaseModel):
    id: int
    gym_id: int
    member_id: int
    workout_plan_id: int | None = None
    workout_plan_name: str | None = None
    workout_plan_day_id: int | None = None
    day_title: str | None = None
    log_date: date
    duration_minutes: int | None = None
    completed_exercises_count: int
    total_exercises_count: int
    status: str
    feedback_notes: str | None = None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class MemberWorkoutLogList(BaseModel):
    items: list[MemberWorkoutLogRead]
    total: int


# ==================== TODAY WORKOUT DYNAMIC SCHEMA ====================

class TodayWorkoutRead(BaseModel):
    has_active_plan: bool
    member_id: int
    member_name: str
    plan_id: int | None = None
    plan_name: str | None = None
    day_of_week: DayOfWeek
    is_rest_day: bool = False
    day_title: str | None = None
    exercises: list[WorkoutPlanExerciseRead] = []
    is_completed_today: bool = False
