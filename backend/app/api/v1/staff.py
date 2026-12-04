from datetime import datetime
import secrets
from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, select, update

from app.api.deps import Database, GymAccess, OwnerAccess, StaffOrOwnerAccess
from app.core.security import hash_password
from app.models import (
    GymRole,
    GymUser,
    Member,
    MemberMembership,
    MembershipStatus,
    User,
)
from app.schemas.member import MemberRead
from app.schemas.staff import (
    AssignTrainerPayload,
    StaffCreate,
    StaffList,
    StaffMemberRead,
    StaffSummary,
    StaffUpdate,
    TraineeItem,
    TrainerTraineesList,
)
from app.services.audit import audit
from app.services.auth import issue_action
from app.services import mail

router = APIRouter(prefix="/gyms/{gym_id}", tags=["Staff & Trainers"])


@router.get("/staff", response_model=StaffList)
def list_gym_staff(
    membership: GymAccess,
    db: Database,
    role: GymRole | None = None,
    is_active: bool | None = None,
    q: str = Query("", max_length=100),
):
    if membership.role == GymRole.MEMBER:
        raise HTTPException(403, "Insufficient permissions to view staff directory")

    # Base query for all non-member staff in this gym
    base_query = (
        select(GymUser, User)
        .join(User, GymUser.user_id == User.id)
        .where(
            GymUser.gym_id == membership.gym_id,
            GymUser.role != GymRole.MEMBER,
        )
    )

    if role is not None:
        base_query = base_query.where(GymUser.role == role)
    if is_active is not None:
        base_query = base_query.where(GymUser.is_active == is_active)
    if q.strip():
        search = f"%{q.strip()}%"
        base_query = base_query.where(
            User.full_name.ilike(search) | User.email.ilike(search)
        )

    base_query = base_query.order_by(GymUser.created_at.asc(), User.full_name.asc())
    results = db.execute(base_query).all()

    # Pre-calculate assigned trainees count per user_id in this gym
    trainee_counts = dict(
        db.execute(
            select(Member.assigned_trainer_id, func.count(Member.id))
            .where(
                Member.gym_id == membership.gym_id,
                Member.assigned_trainer_id.is_not(None),
            )
            .group_by(Member.assigned_trainer_id)
        ).all()
    )

    # Optional phone lookup from Member profile if user has one
    member_phones = dict(
        db.execute(
            select(Member.user_id, Member.phone).where(
                Member.gym_id == membership.gym_id,
                Member.user_id.is_not(None),
            )
        ).all()
    )

    items: list[StaffMemberRead] = []
    for gym_user, user in results:
        items.append(
            StaffMemberRead(
                gym_user_id=gym_user.id,
                user_id=user.id,
                full_name=user.full_name,
                email=user.email,
                phone=gym_user.phone or member_phones.get(user.id),
                role=gym_user.role.value if isinstance(gym_user.role, GymRole) else str(gym_user.role),
                is_active=gym_user.is_active,
                is_email_verified=user.is_email_verified,
                assigned_trainees_count=trainee_counts.get(user.id, 0),
                created_at=gym_user.created_at,
            )
        )

    # Calculate overall KPIs for the gym
    all_staff_records = db.scalars(
        select(GymUser).where(
            GymUser.gym_id == membership.gym_id,
            GymUser.role != GymRole.MEMBER,
        )
    ).all()

    total_staff = len(all_staff_records)
    active_trainers = sum(1 for s in all_staff_records if s.role == GymRole.TRAINER and s.is_active)
    active_front_desk = sum(1 for s in all_staff_records if s.role == GymRole.STAFF and s.is_active)
    total_assigned_trainees = db.scalar(
        select(func.count(Member.id)).where(
            Member.gym_id == membership.gym_id,
            Member.assigned_trainer_id.is_not(None),
        )
    ) or 0

    return StaffList(
        summary=StaffSummary(
            total_staff=total_staff,
            active_trainers=active_trainers,
            active_front_desk=active_front_desk,
            total_assigned_trainees=total_assigned_trainees,
        ),
        items=items,
    )


@router.post("/staff", response_model=StaffMemberRead, status_code=201)
def add_staff_member(
    payload: StaffCreate,
    membership: OwnerAccess,
    db: Database,
):
    if payload.role not in (GymRole.TRAINER, GymRole.STAFF):
        raise HTTPException(400, "Role must be 'trainer' or 'staff'")

    target_email = payload.email.lower()
    user = db.scalar(select(User).where(User.email == target_email))

    if not user:
        user = User(
            email=target_email,
            full_name=payload.full_name,
            hashed_password=hash_password(secrets.token_urlsafe(48)),
            is_email_verified=False,
            is_active=True,
        )
        db.add(user)
        db.flush()

    existing_gym_user = db.scalar(
        select(GymUser).where(
            GymUser.gym_id == membership.gym_id,
            GymUser.user_id == user.id,
        )
    )

    if existing_gym_user:
        if existing_gym_user.role == GymRole.OWNER:
            raise HTTPException(400, "Cannot change the gym owner role via staff onboarding")
        if existing_gym_user.is_active and existing_gym_user.role != GymRole.MEMBER:
            raise HTTPException(409, "User is already an active staff member in this gym")
        # Reactivate or promote
        existing_gym_user.role = payload.role
        existing_gym_user.is_active = True
        gym_user = existing_gym_user
    else:
        gym_user = GymUser(
            gym_id=membership.gym_id,
            user_id=user.id,
            role=payload.role,
            is_active=True,
        )
        db.add(gym_user)
        db.flush()

    if not user.is_active:
        raise HTTPException(400, "This account is inactive")
    gym_user.phone = payload.phone
    message_id = issue_action(db, user, "staff_setup") if not user.is_email_verified else None
    audit(db, "staff.added", membership.user_id, membership.gym_id)
    db.commit()
    if message_id is not None:
        mail.deliver_pending(db, [message_id])
    db.refresh(gym_user)

    assigned_count = db.scalar(
        select(func.count(Member.id)).where(
            Member.gym_id == membership.gym_id,
            Member.assigned_trainer_id == user.id,
        )
    ) or 0

    return StaffMemberRead(
        gym_user_id=gym_user.id,
        user_id=user.id,
        full_name=user.full_name,
        email=user.email,
        phone=payload.phone,
        role=gym_user.role.value if isinstance(gym_user.role, GymRole) else str(gym_user.role),
        is_active=gym_user.is_active,
        is_email_verified=user.is_email_verified,
        assigned_trainees_count=assigned_count,
        created_at=gym_user.created_at,
    )


@router.patch("/staff/{gym_user_id}", response_model=StaffMemberRead)
def update_staff_member(
    gym_user_id: int,
    payload: StaffUpdate,
    membership: OwnerAccess,
    db: Database,
):
    target = db.scalar(
        select(GymUser).where(
            GymUser.id == gym_user_id,
            GymUser.gym_id == membership.gym_id,
        )
    )
    if not target or target.role == GymRole.MEMBER:
        raise HTTPException(404, "Staff member not found")

    if target.role == GymRole.OWNER:
        if payload.is_active is False:
            raise HTTPException(400, "You cannot deactivate your own owner account")
        if payload.role is not None and payload.role != GymRole.OWNER:
            raise HTTPException(400, "You cannot change your own owner role")

    if payload.role is not None:
        if payload.role not in (GymRole.TRAINER, GymRole.STAFF):
            raise HTTPException(400, "Role must be 'trainer' or 'staff'")
        target.role = payload.role

    if payload.is_active is not None:
        target.is_active = payload.is_active

    if "phone" in payload.model_fields_set:
        target.phone = payload.phone
    if payload.is_active is False:
        db.execute(update(Member).where(Member.gym_id == membership.gym_id, Member.assigned_trainer_id == target.user_id).values(assigned_trainer_id=None))
    audit(db, "staff.updated", membership.user_id, membership.gym_id)
    db.commit()
    db.refresh(target)

    user = db.get(User, target.user_id)
    assigned_count = db.scalar(
        select(func.count(Member.id)).where(
            Member.gym_id == membership.gym_id,
            Member.assigned_trainer_id == target.user_id,
        )
    ) or 0

    return StaffMemberRead(
        gym_user_id=target.id,
        user_id=target.user_id,
        full_name=user.full_name if user else "Staff",
        email=user.email if user else "",
        phone=target.phone,
        role=target.role.value if isinstance(target.role, GymRole) else str(target.role),
        is_active=target.is_active,
        is_email_verified=user.is_email_verified if user else False,
        assigned_trainees_count=assigned_count,
        created_at=target.created_at,
    )


@router.delete("/staff/{gym_user_id}")
def remove_staff_member(
    gym_user_id: int,
    membership: OwnerAccess,
    db: Database,
):
    target = db.scalar(
        select(GymUser).where(
            GymUser.id == gym_user_id,
            GymUser.gym_id == membership.gym_id,
        )
    )
    if not target or target.role == GymRole.MEMBER:
        raise HTTPException(404, "Staff member not found")

    if target.user_id == membership.user_id or target.role == GymRole.OWNER:
        raise HTTPException(400, "Cannot remove the gym owner")

    # Unassign any members assigned to this trainer
    db.execute(
        update(Member)
        .where(
            Member.gym_id == membership.gym_id,
            Member.assigned_trainer_id == target.user_id,
        )
        .values(assigned_trainer_id=None)
    )

    db.delete(target)
    audit(db, "staff.removed", membership.user_id, membership.gym_id)
    db.commit()

    return {"success": True, "message": "Staff member removed successfully"}


@router.post("/staff/{gym_user_id}/resend-invitation")
def resend_invitation(gym_user_id: int, membership: OwnerAccess, db: Database):
    target = db.scalar(select(GymUser).where(GymUser.id == gym_user_id, GymUser.gym_id == membership.gym_id, GymUser.is_active.is_(True)))
    if not target or target.role not in (GymRole.TRAINER, GymRole.STAFF):
        raise HTTPException(404, "Staff member not found")
    if target.user.is_email_verified:
        raise HTTPException(409, "This account is already verified; use password recovery")
    from app.services.rate_limit import account_limit
    account_limit(db, "staff_setup", target.user.email)
    message_id = issue_action(db, target.user, "staff_setup")
    audit(db, "staff.invitation_resent", membership.user_id, membership.gym_id)
    db.commit()
    mail.deliver_pending(db, [message_id])
    return {"message": "Invitation queued"}


@router.get("/trainers/{trainer_id}/trainees", response_model=TrainerTraineesList)
def get_trainer_trainees(
    trainer_id: int,
    membership: GymAccess,
    db: Database,
):
    if membership.role == GymRole.MEMBER:
        raise HTTPException(403, "Insufficient permissions")

    if membership.role == GymRole.TRAINER and membership.user_id != trainer_id:
        raise HTTPException(403, "Trainers can only view their own assigned trainees")

    trainer_gu = db.scalar(
        select(GymUser).where(
            GymUser.gym_id == membership.gym_id,
            GymUser.user_id == trainer_id,
            GymUser.role.in_([GymRole.TRAINER, GymRole.STAFF, GymRole.OWNER]),
        )
    )
    if not trainer_gu:
        raise HTTPException(404, "Trainer not found in this gym")

    trainer_user = db.get(User, trainer_id)
    trainer_name = trainer_user.full_name if trainer_user else "Trainer"

    trainees_db = db.scalars(
        select(Member).where(
            Member.gym_id == membership.gym_id,
            Member.assigned_trainer_id == trainer_id,
        ).order_by(Member.full_name.asc())
    ).all()

    member_ids = [m.id for m in trainees_db]
    active_plans: dict[int, str] = {}
    if member_ids:
        plan_rows = db.execute(
            select(MemberMembership.member_id, MemberMembership.plan_name_snapshot)
            .where(
                MemberMembership.gym_id == membership.gym_id,
                MemberMembership.member_id.in_(member_ids),
                MemberMembership.status == MembershipStatus.ACTIVE,
            )
        ).all()
        for mid, pname in plan_rows:
            active_plans[mid] = pname

    trainees = [
        TraineeItem(
            member_id=m.id,
            member_name=m.full_name,
            member_code=m.member_code,
            phone=m.phone,
            status=m.status.value,
            plan_name=active_plans.get(m.id),
            joining_date=m.joining_date,
        )
        for m in trainees_db
    ]

    return TrainerTraineesList(
        trainer_user_id=trainer_id,
        trainer_name=trainer_name,
        trainees=trainees,
    )


@router.post("/members/{member_id}/assign-trainer", response_model=MemberRead)
def assign_trainer_to_member(
    member_id: int,
    payload: AssignTrainerPayload,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member = db.scalar(
        select(Member).where(
            Member.id == member_id,
            Member.gym_id == membership.gym_id,
        )
    )
    if not member:
        raise HTTPException(404, "Member not found")

    if payload.trainer_user_id is not None:
        trainer_gu = db.scalar(
            select(GymUser).where(
                GymUser.gym_id == membership.gym_id,
                GymUser.user_id == payload.trainer_user_id,
                GymUser.role.in_([GymRole.TRAINER, GymRole.STAFF, GymRole.OWNER]),
                GymUser.is_active.is_(True),
            )
        )
        if not trainer_gu:
            raise HTTPException(400, "Assigned trainer must be an active trainer or staff member in this gym")
        member.assigned_trainer_id = payload.trainer_user_id
    else:
        member.assigned_trainer_id = None

    audit(db, "member.trainer_assigned", membership.user_id, membership.gym_id)
    db.commit()
    db.refresh(member)

    return member
