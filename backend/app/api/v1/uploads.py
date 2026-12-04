from pathlib import Path

from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse
from sqlalchemy import select

from app.api.deps import Database, VerifiedUser
from app.core.config import BACKEND_DIR
from app.models import GymStatus, GymUser, Member
from app.services.access import member_scope

router = APIRouter(prefix="/uploads", tags=["Private photos"])


@router.get("/members/{filename}")
def member_photo(filename: str, user: VerifiedUser, db: Database):
    if Path(filename).name != filename:
        raise HTTPException(404, "Photo not found")
    photo_url = f"/api/v1/uploads/members/{filename}"
    member = db.scalar(select(Member).where(Member.photo_url == photo_url))
    if not member:
        raise HTTPException(404, "Photo not found")
    access = db.scalar(select(GymUser).where(GymUser.gym_id == member.gym_id, GymUser.user_id == user.id, GymUser.is_active.is_(True)))
    if not access or access.gym.status != GymStatus.ACTIVE:
        raise HTTPException(404, "Photo not found")
    if not db.scalar(select(Member.id).where(Member.id == member.id, member_scope(access))):
        raise HTTPException(404, "Photo not found")
    path = BACKEND_DIR / "var" / "uploads" / "members" / filename
    if not path.is_file():
        raise HTTPException(404, "Photo not found")
    return FileResponse(path, headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"})
