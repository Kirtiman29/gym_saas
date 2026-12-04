from fastapi import APIRouter, Depends

from app.api.deps import CurrentAuth, Database, rate_limit
from app.schemas.auth import (
    EmailInput, LoginRequest, Message, RefreshRequest, RegisterRequest,
    RegistrationRead, ResetPasswordRequest, TokenPair, TokenRequest, UserRead,
)
from app.services import auth as service
from app.services.rate_limit import account_limit

router = APIRouter(prefix="/auth", tags=["Authentication"])
limited = [Depends(rate_limit)]


@router.post("/register", response_model=RegistrationRead, status_code=201, dependencies=limited)
def register(data: RegisterRequest, db: Database):
    account_limit(db, "register", data.email)
    user, gym = service.register(db, data)
    return {"user": user, "gym": gym, "message": "Account created. Verification email queued."}


@router.post("/login", response_model=TokenPair, dependencies=limited)
def login(data: LoginRequest, db: Database):
    account_limit(db, "login", data.email)
    return service.login(db, data.email, data.password.get_secret_value())


@router.post("/refresh", response_model=TokenPair, dependencies=limited)
def refresh(data: RefreshRequest, db: Database):
    return service.refresh(db, data.refresh_token.get_secret_value())


@router.post("/logout", response_model=Message)
def logout(auth: CurrentAuth, db: Database):
    service.logout(db, auth.user.id, auth.session.id)
    return {"message": "Logged out"}


@router.post("/logout-all", response_model=Message)
def logout_all(auth: CurrentAuth, db: Database):
    service.logout(db, auth.user.id, auth.session.id, all_sessions=True)
    return {"message": "All sessions revoked"}


@router.get("/me", response_model=UserRead)
def me(auth: CurrentAuth):
    return auth.user


@router.post("/verification-email", response_model=Message, dependencies=limited)
def request_verification(data: EmailInput, db: Database):
    account_limit(db, "verify", data.email)
    service.request_action(db, data.email, "verify_email")
    return {"message": "If the account is eligible, a verification email has been queued."}


@router.post("/verify-email", response_model=Message, dependencies=limited)
def verify_email(data: TokenRequest, db: Database):
    service.consume_action(db, data.token.get_secret_value(), "verify_email")
    return {"message": "Email verified"}


@router.post("/forgot-password", response_model=Message, dependencies=limited)
def forgot_password(data: EmailInput, db: Database):
    account_limit(db, "reset", data.email)
    service.request_action(db, data.email, "reset_password")
    return {"message": "If the account is eligible, a reset email has been queued."}


@router.post("/reset-password", response_model=Message, dependencies=limited)
def reset_password(data: ResetPasswordRequest, db: Database):
    service.consume_action(db, data.token.get_secret_value(), "reset_password", data.new_password.get_secret_value())
    return {"message": "Password reset. Log in again."}


@router.post("/accept-invitation", response_model=Message, dependencies=limited)
def accept_invitation(data: ResetPasswordRequest, db: Database):
    service.consume_action(db, data.token.get_secret_value(), "staff_setup", data.new_password.get_secret_value())
    return {"message": "Email verified and password set. You can now sign in."}
