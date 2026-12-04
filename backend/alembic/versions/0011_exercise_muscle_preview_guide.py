"""Add exercise form execution guide and muscle preview columns

Revision ID: 0011
Revises: 0010
"""

from alembic import op
import sqlalchemy as sa


revision = "0011"
down_revision = "0010"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("exercises", sa.Column("setup_steps", sa.JSON(), nullable=True))
    op.add_column("exercises", sa.Column("execution_steps", sa.JSON(), nullable=True))
    op.add_column("exercises", sa.Column("breathing_pattern", sa.String(length=255), nullable=True))
    op.add_column("exercises", sa.Column("mind_muscle_cue", sa.Text(), nullable=True))
    op.add_column("exercises", sa.Column("common_mistakes", sa.JSON(), nullable=True))
    op.add_column("exercises", sa.Column("muscle_activation", sa.JSON(), nullable=True))


def downgrade() -> None:
    op.drop_column("exercises", "muscle_activation")
    op.drop_column("exercises", "common_mistakes")
    op.drop_column("exercises", "mind_muscle_cue")
    op.drop_column("exercises", "breathing_pattern")
    op.drop_column("exercises", "execution_steps")
    op.drop_column("exercises", "setup_steps")
