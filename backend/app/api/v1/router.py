from fastapi import APIRouter

from app.api.v1 import (
    admin,
    attendance,
    auth,
    dashboard,
    gyms,
    members,
    memberships,
    payments,
    plans,
    reports,
    staff,
    uploads,
    workouts,
)

router = APIRouter(prefix="/api/v1")
router.include_router(auth.router)
router.include_router(gyms.router)
router.include_router(admin.router)
router.include_router(plans.router)
router.include_router(members.router)
router.include_router(memberships.router)
router.include_router(payments.router)
router.include_router(attendance.router)
router.include_router(dashboard.router)
router.include_router(staff.router)
router.include_router(uploads.router)
router.include_router(reports.router)
router.include_router(workouts.router)
