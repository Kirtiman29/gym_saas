from datetime import date, timedelta
from pathlib import Path
from uuid import uuid4

from fastapi import APIRouter, File, HTTPException, Query, UploadFile
from pydantic import ValidationError
from sqlalchemy import case, func, or_, select
from sqlalchemy.exc import IntegrityError

from app.api.deps import Database, GymAccess, StaffOrOwnerAccess
from app.core.config import BACKEND_DIR
from app.models import Member, MemberMembership, MembershipStatus, MemberStatus, User
from app.schemas.member import (
    LinkUserAccount, MemberCreate, MemberList, MemberRead, MemberUpdate,
)
from app.services.audit import audit
from app.services.access import member_scope, validate_trainer
from app.services.memberships import effective_status

router = APIRouter(prefix="/gyms/{gym_id}/members", tags=["Members"])

ALLOWED_IMAGE_TYPES = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
}
MAX_PHOTO_SIZE = 5 * 1024 * 1024  # 5 MB


def commit_member(db: Database) -> None:
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        orig_msg = str(getattr(exc, "orig", ""))
        if getattr(exc.orig, "args", (None,))[0] == 1062 or "UNIQUE" in orig_msg.upper():
            raise HTTPException(409, "A member with this code already exists in this gym") from None
        raise


def generate_next_member_code(db: Database, gym_id: int) -> str:
    codes = db.scalars(
        select(Member.member_code).where(
            Member.gym_id == gym_id,
            Member.member_code.like("MEM-%"),
        )
    ).all()
    max_num = 0
    for code in codes:
        suffix = code[4:]
        if suffix.isdigit():
            val = int(suffix)
            if val > max_num:
                max_num = val

    next_num = max_num + 1
    next_code = f"MEM-{next_num:04d}"
    while db.scalar(
        select(Member.id).where(
            Member.gym_id == gym_id,
            Member.member_code == next_code,
        )
    ):
        next_num += 1
        next_code = f"MEM-{next_num:04d}"
    return next_code


@router.get("", response_model=MemberList)
def list_members(
    membership: GymAccess,
    db: Database,
    q: str = Query("", max_length=100),
    status: MemberStatus | None = None,
    expiring_in_days: int | None = Query(None, ge=1, le=90),
    offset: int = Query(0, ge=0),
    limit: int = Query(20, ge=1, le=100),
):
    base_filter = [member_scope(membership)]
    query_filters = list(base_filter)

    search = q.strip()
    if search:
        query_filters.append(
            or_(
                Member.full_name.contains(search, autoescape=True),
                Member.phone.contains(search, autoescape=True),
                Member.member_code.contains(search, autoescape=True),
            )
        )
    if status is not None:
        query_filters.append(Member.status == status)

    today = date.today()
    if expiring_in_days:
        expiring_member_ids_subquery = (
            select(MemberMembership.member_id)
            .where(
                MemberMembership.gym_id == membership.gym_id,
                effective_status() == MembershipStatus.ACTIVE.value,
                MemberMembership.end_date >= today,
                MemberMembership.end_date <= today + timedelta(days=expiring_in_days),
            )
            .scalar_subquery()
        )
        query_filters.append(Member.id.in_(expiring_member_ids_subquery))

    total = db.scalar(select(func.count()).select_from(Member).where(*query_filters)) or 0
    members = db.scalars(
        select(Member)
        .where(*query_filters)
        .order_by(Member.id.desc())
        .offset(offset)
        .limit(limit)
    ).all()

    # Compute stats for the whole gym regardless of current search filters
    stats_row = db.execute(
        select(
            func.count(Member.id).label("total"),
            func.coalesce(func.sum(case((Member.status == MemberStatus.ACTIVE, 1), else_=0)), 0).label("active"),
            func.coalesce(func.sum(case((Member.status == MemberStatus.INACTIVE, 1), else_=0)), 0).label("inactive"),
            func.coalesce(func.sum(case((Member.status == MemberStatus.BLOCKED, 1), else_=0)), 0).label("blocked"),
        ).where(*base_filter)
    ).one()

    expiring_soon_count = db.scalar(
        select(func.count(func.distinct(MemberMembership.member_id)))
        .where(
            member_scope(membership, MemberMembership),
            effective_status() == MembershipStatus.ACTIVE.value,
            MemberMembership.end_date >= today,
            MemberMembership.end_date <= today + timedelta(days=7),
        )
    ) or 0

    stats = {
        "total": int(stats_row.total),
        "active": int(stats_row.active),
        "inactive": int(stats_row.inactive),
        "blocked": int(stats_row.blocked),
        "expiring_soon": int(expiring_soon_count),
    }

    return {"items": members, "total": total, "offset": offset, "limit": limit, "stats": stats}


@router.post("", response_model=MemberRead, status_code=201)
def create_member(data: MemberCreate, membership: StaffOrOwnerAccess, db: Database):
    validate_trainer(db, membership.gym_id, data.assigned_trainer_id)
    code = data.member_code or generate_next_member_code(db, membership.gym_id)
    joining = data.joining_date or date.today()

    dump = data.model_dump(exclude={"member_code", "joining_date"})
    member = Member(
        gym_id=membership.gym_id,
        member_code=code,
        joining_date=joining,
        **dump,
    )
    db.add(member)
    audit(db, "member.created", membership.user_id, membership.gym_id)
    commit_member(db)
    return member


@router.get("/{member_id}", response_model=MemberRead)
def get_member(member_id: int, membership: GymAccess, db: Database):
    member = db.scalar(
        select(Member).where(
            Member.id == member_id,
            member_scope(membership),
        )
    )
    if not member:
        raise HTTPException(404, "Member not found")
    return member


@router.patch("/{member_id}", response_model=MemberRead)
def update_member(member_id: int, data: MemberUpdate, membership: StaffOrOwnerAccess, db: Database):
    member = db.scalar(
        select(Member)
        .where(Member.id == member_id, Member.gym_id == membership.gym_id)
        .with_for_update()
    )
    if not member:
        raise HTTPException(404, "Member not found")

    changes = data.model_dump(exclude_unset=True)
    if not changes:
        raise HTTPException(422, "Provide at least one field to update")

    # Validate against MemberCreate constraints on the combined state
    merged = {name: getattr(member, name) for name in MemberCreate.model_fields}
    try:
        MemberCreate.model_validate({**merged, **changes})
    except ValidationError as exc:
        raise HTTPException(
            422,
            [{"loc": ["body", *e["loc"]], "msg": e["msg"], "type": e["type"]} for e in exc.errors()],
        ) from None

    if "assigned_trainer_id" in changes:
        validate_trainer(db, membership.gym_id, changes["assigned_trainer_id"])
    old_status = member.status
    for name, value in changes.items():
        setattr(member, name, value)

    audit(db, "member.updated", membership.user_id, membership.gym_id)
    if "status" in changes and old_status != member.status:
        audit(db, f"member.status_{member.status.value}", membership.user_id, membership.gym_id)

    commit_member(db)
    return member


@router.post("/{member_id}/photo", response_model=MemberRead)
async def upload_member_photo(
    member_id: int,
    membership: StaffOrOwnerAccess,
    db: Database,
    file: UploadFile = File(...),
):
    member = db.scalar(
        select(Member)
        .where(Member.id == member_id, Member.gym_id == membership.gym_id)
        .with_for_update()
    )
    if not member:
        raise HTTPException(404, "Member not found")

    content_type = file.content_type or ""
    if content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(400, "Supported formats: JPEG, PNG, or WebP image")

    contents = await file.read()
    if len(contents) > MAX_PHOTO_SIZE:
        raise HTTPException(413, "Photo must not exceed 5 MB")
    if len(contents) < 16:
        raise HTTPException(400, "Invalid image file")

    # Basic magic byte signatures
    is_jpeg = contents.startswith(b"\xff\xd8\xff")
    is_png = contents.startswith(b"\x89PNG\r\n\x1a\n")
    is_webp = contents.startswith(b"RIFF") and b"WEBP" in contents[8:16]

    if not (is_jpeg or is_png or is_webp):
        raise HTTPException(400, "Corrupted or invalid image data")

    ext = ALLOWED_IMAGE_TYPES[content_type]
    upload_dir = BACKEND_DIR / "var" / "uploads" / "members"
    upload_dir.mkdir(parents=True, exist_ok=True)

    # Delete previous local file if it belongs to this directory
    if member.photo_url and member.photo_url.startswith("/api/v1/uploads/members/"):
        old_filename = Path(member.photo_url).name
        old_file = upload_dir / old_filename
        if old_file.exists():
            old_file.unlink(missing_ok=True)

    filename = f"gym_{membership.gym_id}_mem_{member_id}_{uuid4().hex[:10]}.{ext}"
    target_path = upload_dir / filename
    target_path.write_bytes(contents)

    member.photo_url = f"/api/v1/uploads/members/{filename}"
    audit(db, "member.photo_uploaded", membership.user_id, membership.gym_id)
    commit_member(db)
    return member


@router.delete("/{member_id}/photo", response_model=MemberRead)
def remove_member_photo(member_id: int, membership: StaffOrOwnerAccess, db: Database):
    member = db.scalar(
        select(Member)
        .where(Member.id == member_id, Member.gym_id == membership.gym_id)
        .with_for_update()
    )
    if not member:
        raise HTTPException(404, "Member not found")

    if member.photo_url and member.photo_url.startswith("/api/v1/uploads/members/"):
        upload_dir = BACKEND_DIR / "var" / "uploads" / "members"
        old_file = upload_dir / Path(member.photo_url).name
        old_file.unlink(missing_ok=True)

    member.photo_url = None
    audit(db, "member.photo_deleted", membership.user_id, membership.gym_id)
    commit_member(db)
    return member


@router.post("/{member_id}/link-account", response_model=MemberRead)
def link_member_account(
    member_id: int,
    data: LinkUserAccount,
    membership: StaffOrOwnerAccess,
    db: Database,
):
    member = db.scalar(
        select(Member)
        .where(Member.id == member_id, Member.gym_id == membership.gym_id)
        .with_for_update()
    )
    if not member:
        raise HTTPException(404, "Member not found")

    user = db.scalar(select(User).where(User.email == data.email.lower()))
    if not user:
        raise HTTPException(404, "User account with this email does not exist")

    # Ensure no other member in this gym is linked to this user
    already_linked = db.scalar(
        select(Member).where(
            Member.gym_id == membership.gym_id,
            Member.user_id == user.id,
            Member.id != member_id,
        )
    )
    if already_linked:
        raise HTTPException(409, "This user account is already linked to another member in this gym")

    member.user_id = user.id
    audit(db, "member.account_linked", membership.user_id, membership.gym_id)
    commit_member(db)
    return member


@router.delete("/{member_id}/link-account", response_model=MemberRead)
def unlink_member_account(member_id: int, membership: StaffOrOwnerAccess, db: Database):
    member = db.scalar(
        select(Member)
        .where(Member.id == member_id, Member.gym_id == membership.gym_id)
        .with_for_update()
    )
    if not member:
        raise HTTPException(404, "Member not found")

    member.user_id = None
    audit(db, "member.account_unlinked", membership.user_id, membership.gym_id)
    commit_member(db)
    return member
