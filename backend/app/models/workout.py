from datetime import date, datetime
from enum import Enum
from typing import TYPE_CHECKING

from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    Enum as SQLEnum,
    ForeignKey,
    Index,
    Integer,
    JSON,
    String,
    Text,
    func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.gym import Gym
    from app.models.member import Member
    from app.models.user import User


class MuscleGroup(str, Enum):
    CHEST = "chest"
    BACK = "back"
    SHOULDERS = "shoulders"
    BICEPS = "biceps"
    TRICEPS = "triceps"
    LEGS = "legs"
    CORE = "core"
    CARDIO = "cardio"
    FULL_BODY = "full_body"


class WorkoutGoal(str, Enum):
    STRENGTH = "strength"
    FAT_LOSS = "fat_loss"
    MUSCLE_BUILDING = "muscle_building"
    ENDURANCE = "endurance"
    GENERAL_FITNESS = "general_fitness"


class DifficultyLevel(str, Enum):
    BEGINNER = "beginner"
    INTERMEDIATE = "intermediate"
    ADVANCED = "advanced"


class DayOfWeek(str, Enum):
    MONDAY = "monday"
    TUESDAY = "tuesday"
    WEDNESDAY = "wednesday"
    THURSDAY = "thursday"
    FRIDAY = "friday"
    SATURDAY = "saturday"
    SUNDAY = "sunday"


class Exercise(Base):
    __tablename__ = "exercises"
    __table_args__ = (
        Index("ix_exercises_gym", "gym_id"),
        Index("ix_exercises_muscle", "muscle_group"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int | None] = mapped_column(
        ForeignKey("gyms.id", ondelete="CASCADE"), nullable=True
    )
    name: Mapped[str] = mapped_column(String(100), index=True)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    muscle_group: Mapped[MuscleGroup] = mapped_column(
        SQLEnum(
            MuscleGroup,
            values_callable=lambda v: [x.value for x in v],
            name="exercise_muscle_group",
            validate_strings=True,
        )
    )
    secondary_muscles: Mapped[str | None] = mapped_column(String(200), nullable=True)
    equipment: Mapped[str | None] = mapped_column(String(100), nullable=True)
    instructions: Mapped[str | None] = mapped_column(Text, nullable=True)
    media_url: Mapped[str | None] = mapped_column(String(2048), nullable=True)
    setup_steps: Mapped[list | None] = mapped_column(JSON, nullable=True)
    execution_steps: Mapped[list | None] = mapped_column(JSON, nullable=True)
    breathing_pattern: Mapped[str | None] = mapped_column(String(255), nullable=True)
    mind_muscle_cue: Mapped[str | None] = mapped_column(Text, nullable=True)
    common_mistakes: Mapped[list | None] = mapped_column(JSON, nullable=True)
    muscle_activation: Mapped[dict | None] = mapped_column(JSON, nullable=True)
    is_custom: Mapped[bool] = mapped_column(Boolean, default=False, server_default="0")
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )


class WorkoutPlan(Base):
    __tablename__ = "workout_plans"
    __table_args__ = (
        Index("ix_workout_plans_gym", "gym_id"),
        Index("ix_workout_plans_goal", "gym_id", "goal"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    created_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    name: Mapped[str] = mapped_column(String(120), index=True)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    goal: Mapped[WorkoutGoal] = mapped_column(
        SQLEnum(
            WorkoutGoal,
            values_callable=lambda v: [x.value for x in v],
            name="workout_plan_goal",
            validate_strings=True,
        ),
        default=WorkoutGoal.GENERAL_FITNESS,
        server_default=WorkoutGoal.GENERAL_FITNESS.value,
    )
    difficulty: Mapped[DifficultyLevel] = mapped_column(
        SQLEnum(
            DifficultyLevel,
            values_callable=lambda v: [x.value for x in v],
            name="workout_plan_difficulty",
            validate_strings=True,
        ),
        default=DifficultyLevel.BEGINNER,
        server_default=DifficultyLevel.BEGINNER.value,
    )
    duration_weeks: Mapped[int] = mapped_column(Integer, default=4, server_default="4")
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default="1")
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    days: Mapped[list["WorkoutPlanDay"]] = relationship(
        back_populates="workout_plan",
        cascade="all, delete-orphan",
        order_by="WorkoutPlanDay.order_index",
        lazy="selectin",
    )
    creator: Mapped["User | None"] = relationship(lazy="joined")


class WorkoutPlanDay(Base):
    __tablename__ = "workout_plan_days"
    __table_args__ = (
        Index("ix_workout_plan_days_plan", "workout_plan_id"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    workout_plan_id: Mapped[int] = mapped_column(
        ForeignKey("workout_plans.id", ondelete="CASCADE")
    )
    day_of_week: Mapped[DayOfWeek] = mapped_column(
        SQLEnum(
            DayOfWeek,
            values_callable=lambda v: [x.value for x in v],
            name="workout_day_of_week",
            validate_strings=True,
        )
    )
    title: Mapped[str] = mapped_column(String(100))
    is_rest_day: Mapped[bool] = mapped_column(Boolean, default=False, server_default="0")
    order_index: Mapped[int] = mapped_column(Integer, default=0, server_default="0")

    workout_plan: Mapped["WorkoutPlan"] = relationship(back_populates="days")
    exercises: Mapped[list["WorkoutPlanExercise"]] = relationship(
        back_populates="plan_day",
        cascade="all, delete-orphan",
        order_by="WorkoutPlanExercise.order_index",
        lazy="selectin",
    )


class WorkoutPlanExercise(Base):
    __tablename__ = "workout_plan_exercises"
    __table_args__ = (
        Index("ix_workout_plan_exercises_day", "workout_plan_day_id"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    workout_plan_day_id: Mapped[int] = mapped_column(
        ForeignKey("workout_plan_days.id", ondelete="CASCADE")
    )
    exercise_id: Mapped[int] = mapped_column(
        ForeignKey("exercises.id", ondelete="CASCADE")
    )
    order_index: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    sets: Mapped[int] = mapped_column(Integer, default=3, server_default="3")
    reps: Mapped[str] = mapped_column(String(30), default="10-12", server_default="10-12")
    rest_seconds: Mapped[int] = mapped_column(Integer, default=60, server_default="60")
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    plan_day: Mapped["WorkoutPlanDay"] = relationship(back_populates="exercises")
    exercise: Mapped["Exercise"] = relationship(lazy="joined")


class MemberWorkoutAssignment(Base):
    __tablename__ = "member_workout_assignments"
    __table_args__ = (
        Index("ix_member_workout_assignments_member", "gym_id", "member_id"),
        Index("ix_member_workout_assignments_active", "gym_id", "is_active"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id", ondelete="CASCADE"))
    workout_plan_id: Mapped[int] = mapped_column(
        ForeignKey("workout_plans.id", ondelete="CASCADE")
    )
    assigned_by_user_id: Mapped[int | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    start_date: Mapped[date] = mapped_column(Date, server_default=func.current_date())
    end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default="1")
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )

    member: Mapped["Member"] = relationship(lazy="joined")
    workout_plan: Mapped["WorkoutPlan"] = relationship(lazy="joined")
    assigner: Mapped["User | None"] = relationship(lazy="joined")


class MemberWorkoutLog(Base):
    __tablename__ = "member_workout_logs"
    __table_args__ = (
        Index("ix_member_workout_logs_date", "gym_id", "member_id", "log_date"),
        dict(Base.__table_args__),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    gym_id: Mapped[int] = mapped_column(ForeignKey("gyms.id", ondelete="CASCADE"))
    member_id: Mapped[int] = mapped_column(ForeignKey("members.id", ondelete="CASCADE"))
    workout_plan_id: Mapped[int | None] = mapped_column(
        ForeignKey("workout_plans.id", ondelete="SET NULL"), nullable=True
    )
    workout_plan_day_id: Mapped[int | None] = mapped_column(
        ForeignKey("workout_plan_days.id", ondelete="SET NULL"), nullable=True
    )
    log_date: Mapped[date] = mapped_column(Date, server_default=func.current_date())
    duration_minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)
    completed_exercises_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    total_exercises_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    status: Mapped[str] = mapped_column(String(20), default="completed", server_default="completed")
    feedback_notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())

    member: Mapped["Member"] = relationship(lazy="joined")
    workout_plan: Mapped["WorkoutPlan | None"] = relationship(lazy="joined")
    plan_day: Mapped["WorkoutPlanDay | None"] = relationship(lazy="joined")
