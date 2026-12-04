"""add member attendance and live access tracking table

Revision ID: 0007
Revises: 0006
"""

from alembic import op
import sqlalchemy as sa


revision = '0007'
down_revision = '0006'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'member_attendance',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('gym_id', sa.Integer(), nullable=False),
        sa.Column('member_id', sa.Integer(), nullable=False),
        sa.Column('membership_id', sa.Integer(), nullable=True),
        sa.Column('check_in_time', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.Column('check_out_time', sa.DateTime(), nullable=True),
        sa.Column('attendance_date', sa.Date(), server_default=sa.text('(CURRENT_DATE)'), nullable=False),
        sa.Column('duration_minutes', sa.Integer(), nullable=True),
        sa.Column(
            'punch_source',
            sa.Enum('desk_manual', 'member_app_qr', 'staff_scan', 'biometric', name='punch_source'),
            server_default='desk_manual',
            nullable=False
        ),
        sa.Column(
            'status',
            sa.Enum('inside', 'completed', 'auto_checked_out', name='attendance_status'),
            server_default='inside',
            nullable=False
        ),
        sa.Column('notes', sa.Text(), nullable=True),
        sa.Column('recorded_by_user_id', sa.Integer(), nullable=True),
        sa.Column('created_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.ForeignKeyConstraint(['gym_id'], ['gyms.id'], name=op.f('fk_attendance_gym_id_gyms'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['member_id'], ['members.id'], name=op.f('fk_attendance_member_id_members'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['membership_id'], ['member_memberships.id'], name=op.f('fk_attendance_membership_id_member_memberships'), ondelete='SET NULL'),
        sa.ForeignKeyConstraint(['recorded_by_user_id'], ['users.id'], name=op.f('fk_attendance_recorded_by_user_id_users'), ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_member_attendance')),
        mysql_charset='utf8mb4',
        mysql_collate='utf8mb4_unicode_ci',
        mysql_engine='InnoDB'
    )
    op.create_index('ix_attendance_gym_date', 'member_attendance', ['gym_id', 'attendance_date'], unique=False)
    op.create_index('ix_attendance_gym_status', 'member_attendance', ['gym_id', 'status'], unique=False)
    op.create_index('ix_attendance_member_date', 'member_attendance', ['member_id', 'attendance_date'], unique=False)


def downgrade() -> None:
    op.drop_index('ix_attendance_member_date', table_name='member_attendance')
    op.drop_index('ix_attendance_gym_status', table_name='member_attendance')
    op.drop_index('ix_attendance_gym_date', table_name='member_attendance')
    op.drop_table('member_attendance')
