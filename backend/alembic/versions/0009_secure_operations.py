"""Persist staff phones and payment request identities.

Revision ID: 0009
Revises: 0008
"""
from alembic import op
import sqlalchemy as sa

revision = "0009"
down_revision = "0008"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("gym_users", sa.Column("phone", sa.String(20), nullable=True))
    op.add_column("payments", sa.Column("idempotency_key", sa.String(64), nullable=True))
    op.add_column("payments", sa.Column("request_hash", sa.String(64), nullable=True))
    op.create_unique_constraint("uq_payments_gym_request", "payments", ["gym_id", "idempotency_key"])


def downgrade():
    op.drop_constraint("uq_payments_gym_request", "payments", type_="unique")
    op.drop_column("payments", "request_hash")
    op.drop_column("payments", "idempotency_key")
    op.drop_column("gym_users", "phone")
