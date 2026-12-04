"""add member memberships table

Revision ID: 0005
Revises: 0004
"""

from alembic import op
import sqlalchemy as sa


revision = '0005'
down_revision = '0004'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'member_memberships',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('gym_id', sa.Integer(), nullable=False),
        sa.Column('member_id', sa.Integer(), nullable=False),
        sa.Column('plan_id', sa.Integer(), nullable=True),
        sa.Column('plan_name_snapshot', sa.String(length=100), nullable=False),
        sa.Column('agreed_price', sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column('currency', sa.String(length=3), server_default='INR', nullable=False),
        sa.Column('start_date', sa.Date(), nullable=False),
        sa.Column('end_date', sa.Date(), nullable=False),
        sa.Column(
            'status',
            sa.Enum('active', 'upcoming', 'expired', 'frozen', 'cancelled', name='membership_status'),
            server_default='active',
            nullable=False
        ),
        sa.Column('frozen_at', sa.Date(), nullable=True),
        sa.Column('freeze_reason', sa.String(length=255), nullable=True),
        sa.Column('cancellation_reason', sa.String(length=255), nullable=True),
        sa.Column('notes', sa.Text(), nullable=True),
        sa.Column('created_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.CheckConstraint('agreed_price >= 0', name=op.f('ck_member_memberships_nonnegative_price')),
        sa.CheckConstraint('end_date >= start_date', name=op.f('ck_member_memberships_valid_date_range')),
        sa.ForeignKeyConstraint(['gym_id'], ['gyms.id'], name=op.f('fk_member_memberships_gym_id_gyms'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['member_id'], ['members.id'], name=op.f('fk_member_memberships_member_id_members'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['plan_id'], ['membership_plans.id'], name=op.f('fk_member_memberships_plan_id_membership_plans'), ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_member_memberships')),
        mysql_charset='utf8mb4',
        mysql_collate='utf8mb4_unicode_ci',
        mysql_engine='InnoDB'
    )
    op.create_index('ix_member_memberships_gym_status', 'member_memberships', ['gym_id', 'status'], unique=False)
    op.create_index('ix_member_memberships_member', 'member_memberships', ['member_id'], unique=False)
    op.create_index('ix_member_memberships_expiry', 'member_memberships', ['gym_id', 'end_date', 'status'], unique=False)


def downgrade() -> None:
    op.drop_index('ix_member_memberships_expiry', table_name='member_memberships')
    op.drop_index('ix_member_memberships_member', table_name='member_memberships')
    op.drop_index('ix_member_memberships_gym_status', table_name='member_memberships')
    op.drop_table('member_memberships')
