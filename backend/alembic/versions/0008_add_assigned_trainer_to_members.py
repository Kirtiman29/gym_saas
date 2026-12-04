"""add assigned_trainer_id to members table

Revision ID: 0008
Revises: 0007
"""

from alembic import op
import sqlalchemy as sa


revision = '0008'
down_revision = '0007'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column('members', sa.Column('assigned_trainer_id', sa.Integer(), nullable=True))
    op.create_index('ix_members_assigned_trainer_id', 'members', ['assigned_trainer_id'])
    op.create_foreign_key(
        'fk_members_assigned_trainer_id_users',
        'members',
        'users',
        ['assigned_trainer_id'],
        ['id'],
        ondelete='SET NULL'
    )


def downgrade() -> None:
    op.drop_constraint('fk_members_assigned_trainer_id_users', 'members', type_='foreignkey')
    op.drop_index('ix_members_assigned_trainer_id', table_name='members')
    op.drop_column('members', 'assigned_trainer_id')
