"""Add workout management engine tables

Revision ID: 0010
Revises: 0009
"""

from alembic import op
import sqlalchemy as sa


revision = "0010"
down_revision = "0009"
branch_labels = None
depends_on = None


def upgrade() -> None:
    # 1. exercises
    op.create_table(
        "exercises",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=True),
        sa.Column("name", sa.String(length=100), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column(
            "muscle_group",
            sa.Enum(
                "chest", "back", "shoulders", "biceps", "triceps", "legs", "core", "cardio", "full_body",
                name="exercise_muscle_group"
            ),
            nullable=False,
        ),
        sa.Column("secondary_muscles", sa.String(length=200), nullable=True),
        sa.Column("equipment", sa.String(length=100), nullable=True),
        sa.Column("instructions", sa.Text(), nullable=True),
        sa.Column("media_url", sa.String(length=2048), nullable=True),
        sa.Column("is_custom", sa.Boolean(), server_default="0", nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_exercises_gym_id_gyms"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_exercises")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_exercises_gym", "exercises", ["gym_id"], unique=False)
    op.create_index("ix_exercises_muscle", "exercises", ["muscle_group"], unique=False)
    op.create_index(op.f("ix_exercises_name"), "exercises", ["name"], unique=False)

    # 2. workout_plans
    op.create_table(
        "workout_plans",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("created_by_user_id", sa.Integer(), nullable=True),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column(
            "goal",
            sa.Enum(
                "strength", "fat_loss", "muscle_building", "endurance", "general_fitness",
                name="workout_plan_goal"
            ),
            server_default="general_fitness",
            nullable=False,
        ),
        sa.Column(
            "difficulty",
            sa.Enum(
                "beginner", "intermediate", "advanced",
                name="workout_plan_difficulty"
            ),
            server_default="beginner",
            nullable=False,
        ),
        sa.Column("duration_weeks", sa.Integer(), server_default="4", nullable=False),
        sa.Column("is_active", sa.Boolean(), server_default="1", nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_workout_plans_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["created_by_user_id"], ["users.id"], name=op.f("fk_workout_plans_created_by_user_id_users"), ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_plans")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_workout_plans_gym", "workout_plans", ["gym_id"], unique=False)
    op.create_index("ix_workout_plans_goal", "workout_plans", ["gym_id", "goal"], unique=False)
    op.create_index(op.f("ix_workout_plans_name"), "workout_plans", ["name"], unique=False)

    # 3. workout_plan_days
    op.create_table(
        "workout_plan_days",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("workout_plan_id", sa.Integer(), nullable=False),
        sa.Column(
            "day_of_week",
            sa.Enum(
                "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
                name="workout_day_of_week"
            ),
            nullable=False,
        ),
        sa.Column("title", sa.String(length=100), nullable=False),
        sa.Column("is_rest_day", sa.Boolean(), server_default="0", nullable=False),
        sa.Column("order_index", sa.Integer(), server_default="0", nullable=False),
        sa.ForeignKeyConstraint(["workout_plan_id"], ["workout_plans.id"], name=op.f("fk_workout_plan_days_workout_plan_id_workout_plans"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_plan_days")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_workout_plan_days_plan", "workout_plan_days", ["workout_plan_id"], unique=False)

    # 4. workout_plan_exercises
    op.create_table(
        "workout_plan_exercises",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("workout_plan_day_id", sa.Integer(), nullable=False),
        sa.Column("exercise_id", sa.Integer(), nullable=False),
        sa.Column("order_index", sa.Integer(), server_default="0", nullable=False),
        sa.Column("sets", sa.Integer(), server_default="3", nullable=False),
        sa.Column("reps", sa.String(length=30), server_default="10-12", nullable=False),
        sa.Column("rest_seconds", sa.Integer(), server_default="60", nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.ForeignKeyConstraint(["workout_plan_day_id"], ["workout_plan_days.id"], name=op.f("fk_workout_plan_exercises_workout_plan_day_id_workout_plan_days"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["exercise_id"], ["exercises.id"], name=op.f("fk_workout_plan_exercises_exercise_id_exercises"), ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_plan_exercises")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_workout_plan_exercises_day", "workout_plan_exercises", ["workout_plan_day_id"], unique=False)

    # 5. member_workout_assignments
    op.create_table(
        "member_workout_assignments",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=False),
        sa.Column("workout_plan_id", sa.Integer(), nullable=False),
        sa.Column("assigned_by_user_id", sa.Integer(), nullable=True),
        sa.Column("start_date", sa.Date(), server_default=sa.text("(CURRENT_DATE)"), nullable=False),
        sa.Column("end_date", sa.Date(), nullable=True),
        sa.Column("is_active", sa.Boolean(), server_default="1", nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_member_workout_assignments_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_member_workout_assignments_member_id_members"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["workout_plan_id"], ["workout_plans.id"], name=op.f("fk_member_workout_assignments_workout_plan_id_workout_plans"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["assigned_by_user_id"], ["users.id"], name=op.f("fk_member_workout_assignments_assigned_by_user_id_users"), ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_member_workout_assignments")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_member_workout_assignments_member", "member_workout_assignments", ["gym_id", "member_id"], unique=False)
    op.create_index("ix_member_workout_assignments_active", "member_workout_assignments", ["gym_id", "is_active"], unique=False)

    # 6. member_workout_logs
    op.create_table(
        "member_workout_logs",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("gym_id", sa.Integer(), nullable=False),
        sa.Column("member_id", sa.Integer(), nullable=False),
        sa.Column("workout_plan_id", sa.Integer(), nullable=True),
        sa.Column("workout_plan_day_id", sa.Integer(), nullable=True),
        sa.Column("log_date", sa.Date(), server_default=sa.text("(CURRENT_DATE)"), nullable=False),
        sa.Column("duration_minutes", sa.Integer(), nullable=True),
        sa.Column("completed_exercises_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("total_exercises_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("status", sa.String(length=20), server_default="completed", nullable=False),
        sa.Column("feedback_notes", sa.Text(), nullable=True),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.ForeignKeyConstraint(["gym_id"], ["gyms.id"], name=op.f("fk_member_workout_logs_gym_id_gyms"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["member_id"], ["members.id"], name=op.f("fk_member_workout_logs_member_id_members"), ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["workout_plan_id"], ["workout_plans.id"], name=op.f("fk_member_workout_logs_workout_plan_id_workout_plans"), ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["workout_plan_day_id"], ["workout_plan_days.id"], name=op.f("fk_member_workout_logs_workout_plan_day_id_workout_plan_days"), ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_member_workout_logs")),
        mysql_charset="utf8mb4",
        mysql_collate="utf8mb4_unicode_ci",
        mysql_engine="InnoDB",
    )
    op.create_index("ix_member_workout_logs_date", "member_workout_logs", ["gym_id", "member_id", "log_date"], unique=False)


def downgrade() -> None:
    op.drop_table("member_workout_logs")
    op.drop_table("member_workout_assignments")
    op.drop_table("workout_plan_exercises")
    op.drop_table("workout_plan_days")
    op.drop_table("workout_plans")
    op.drop_table("exercises")
