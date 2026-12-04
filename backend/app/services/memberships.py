from sqlalchemy import case, select

from app.core.time import business_today
from app.models import Member, MemberMembership, MembershipStatus


def effective_status():
    today = business_today()
    return case(
        (MemberMembership.status.in_([MembershipStatus.FROZEN, MembershipStatus.CANCELLED]), MemberMembership.status),
        (MemberMembership.start_date > today, MembershipStatus.UPCOMING.value),
        (MemberMembership.end_date < today, MembershipStatus.EXPIRED.value),
        else_=MembershipStatus.ACTIVE.value,
    )


def current_status(membership):
    """Date-aware display status without mutating a record during a read."""
    if membership.status in (MembershipStatus.FROZEN, MembershipStatus.CANCELLED):
        return membership.status
    today = business_today()
    if membership.start_date > today:
        return MembershipStatus.UPCOMING
    if membership.end_date < today:
        return MembershipStatus.EXPIRED
    return MembershipStatus.ACTIVE


def lock_member(db, member_id, gym_id):
    # Serialize all membership/attendance writes for a member, including inserts.
    return db.scalar(select(Member).where(Member.id == member_id, Member.gym_id == gym_id)
                     .with_for_update().execution_options(populate_existing=True))
