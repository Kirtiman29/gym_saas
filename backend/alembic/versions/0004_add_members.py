"""add members table

Revision ID: 0004
Revises: 0003
"""

from alembic import op
import sqlalchemy as sa


revision = '0004'
down_revision = '0003'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'members',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('gym_id', sa.Integer(), nullable=False),
        sa.Column('user_id', sa.Integer(), nullable=True),
        sa.Column('member_code', sa.String(length=32), nullable=False),
        sa.Column('full_name', sa.String(length=100), nullable=False),
        sa.Column('phone', sa.String(length=20), nullable=False),
        sa.Column('email', sa.String(length=254), nullable=True),
        sa.Column('gender', sa.Enum('male', 'female', 'other', name='member_gender'), nullable=True),
        sa.Column('date_of_birth', sa.Date(), nullable=True),
        sa.Column('joining_date', sa.Date(), server_default=sa.text('(CURRENT_DATE)'), nullable=False),
        sa.Column('emergency_contact_name', sa.String(length=100), nullable=True),
        sa.Column('emergency_contact_phone', sa.String(length=20), nullable=True),
        sa.Column('address', sa.Text(), nullable=True),
        sa.Column('photo_url', sa.String(length=2048), nullable=True),
        sa.Column('status', sa.Enum('active', 'inactive', 'blocked', name='member_status'), server_default='active', nullable=False),
        sa.Column('notes', sa.Text(), nullable=True),
        sa.Column('created_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.CheckConstraint('length(trim(full_name)) > 0', name=op.f('ck_members_nonempty_member_name')),
        sa.CheckConstraint('length(trim(member_code)) > 0', name=op.f('ck_members_nonempty_member_code')),
        sa.CheckConstraint('length(trim(phone)) >= 7', name=op.f('ck_members_valid_member_phone')),
        sa.ForeignKeyConstraint(['gym_id'], ['gyms.id'], name=op.f('fk_members_gym_id_gyms'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], name=op.f('fk_members_user_id_users'), ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_members')),
        sa.UniqueConstraint('gym_id', 'member_code', name='uq_members_gym_member_code'),
        mysql_charset='utf8mb4',
        mysql_collate='utf8mb4_unicode_ci',
        mysql_engine='InnoDB'
    )
    op.create_index('ix_members_gym_status', 'members', ['gym_id', 'status'], unique=False)
    op.create_index('ix_members_gym_phone', 'members', ['gym_id', 'phone'], unique=False)
    op.create_index(op.f('ix_members_user_id'), 'members', ['user_id'], unique=False)


def downgrade() -> None:
    op.drop_index(op.f('ix_members_user_id'), table_name='members')
    op.drop_index('ix_members_gym_phone', table_name='members')
    op.drop_index('ix_members_gym_status', table_name='members')
    op.drop_table('members')
