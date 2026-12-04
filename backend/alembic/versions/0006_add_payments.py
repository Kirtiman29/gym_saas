"""add payments and receipts table

Revision ID: 0006
Revises: 0005
"""

from alembic import op
import sqlalchemy as sa


revision = '0006'
down_revision = '0005'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'payments',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('gym_id', sa.Integer(), nullable=False),
        sa.Column('member_id', sa.Integer(), nullable=False),
        sa.Column('membership_id', sa.Integer(), nullable=True),
        sa.Column('receipt_number', sa.String(length=32), nullable=False),
        sa.Column('amount_paid', sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column('total_amount', sa.Numeric(precision=10, scale=2), nullable=False),
        sa.Column('balance_due', sa.Numeric(precision=10, scale=2), server_default='0.00', nullable=False),
        sa.Column(
            'payment_method',
            sa.Enum('cash', 'upi', 'card', 'bank_transfer', 'cheque', 'other', name='payment_method'),
            server_default='cash',
            nullable=False
        ),
        sa.Column(
            'payment_status',
            sa.Enum('paid', 'partial', 'pending', 'refunded', name='payment_status'),
            server_default='paid',
            nullable=False
        ),
        sa.Column('transaction_reference', sa.String(length=100), nullable=True),
        sa.Column('notes', sa.Text(), nullable=True),
        sa.Column('collected_by_user_id', sa.Integer(), nullable=True),
        sa.Column('payment_date', sa.Date(), server_default=sa.text('(CURRENT_DATE)'), nullable=False),
        sa.Column('created_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(), server_default=sa.text('now()'), nullable=False),
        sa.CheckConstraint('amount_paid >= 0', name=op.f('ck_payments_nonnegative_amount_paid')),
        sa.CheckConstraint('total_amount >= 0', name=op.f('ck_payments_nonnegative_total_amount')),
        sa.CheckConstraint('balance_due >= 0', name=op.f('ck_payments_nonnegative_balance_due')),
        sa.ForeignKeyConstraint(['gym_id'], ['gyms.id'], name=op.f('fk_payments_gym_id_gyms'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['member_id'], ['members.id'], name=op.f('fk_payments_member_id_members'), ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['membership_id'], ['member_memberships.id'], name=op.f('fk_payments_membership_id_member_memberships'), ondelete='SET NULL'),
        sa.ForeignKeyConstraint(['collected_by_user_id'], ['users.id'], name=op.f('fk_payments_collected_by_user_id_users'), ondelete='SET NULL'),
        sa.PrimaryKeyConstraint('id', name=op.f('pk_payments')),
        sa.UniqueConstraint('gym_id', 'receipt_number', name='uq_payments_gym_receipt'),
        mysql_charset='utf8mb4',
        mysql_collate='utf8mb4_unicode_ci',
        mysql_engine='InnoDB'
    )
    op.create_index('ix_payments_gym_date', 'payments', ['gym_id', 'payment_date'], unique=False)
    op.create_index('ix_payments_member', 'payments', ['gym_id', 'member_id'], unique=False)
    op.create_index('ix_payments_membership', 'payments', ['membership_id'], unique=False)
    op.create_index('ix_payments_status', 'payments', ['gym_id', 'payment_status'], unique=False)


def downgrade() -> None:
    op.drop_index('ix_payments_status', table_name='payments')
    op.drop_index('ix_payments_membership', table_name='payments')
    op.drop_index('ix_payments_member', table_name='payments')
    op.drop_index('ix_payments_gym_date', table_name='payments')
    op.drop_table('payments')
