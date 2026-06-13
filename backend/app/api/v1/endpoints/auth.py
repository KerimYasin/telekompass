from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import get_db
from app.schemas.auth import LoginRequest, OAuthTokenRequest, TokenResponse
from app.schemas.user import UserCreate, UserResponse
from app.services.auth_service import AuthService
from app.services.oauth_service import OAuthService

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/register", response_model=UserResponse)
async def register(user_data: UserCreate, session: AsyncSession = Depends(get_db)):
    """Register a new user."""
    try:
        user = await AuthService.register_user(user_data.email, user_data.password, session)
        return UserResponse.from_orm(user)
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))


@router.post("/login", response_model=TokenResponse)
async def login(login_data: LoginRequest, session: AsyncSession = Depends(get_db)):
    """Login user and return access + refresh tokens."""
    try:
        return await AuthService.login_user(login_data.email, login_data.password, session)
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )


@router.post("/google", response_model=TokenResponse)
async def login_with_google(
    payload: OAuthTokenRequest,
    session: AsyncSession = Depends(get_db),
):
    """Google ID token ile giriş veya kayıt."""
    try:
        if payload.id_token:
            identity = await OAuthService.verify_google_id_token(payload.id_token)
        else:
            identity = await OAuthService.verify_google_access_token(
                payload.access_token  # type: ignore[arg-type]
            )
        return await AuthService.oauth_login_or_register(
            provider=identity["provider"],
            email=identity["email"],
            subject=identity["subject"],
            full_name=payload.full_name or identity.get("full_name"),
            avatar_url=payload.avatar_url or identity.get("avatar_url"),
            session=session,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc


@router.post("/apple", response_model=TokenResponse)
async def login_with_apple(
    payload: OAuthTokenRequest,
    session: AsyncSession = Depends(get_db),
):
    """Apple identity token ile giriş veya kayıt."""
    try:
        if not payload.id_token:
            raise ValueError("Apple id_token gerekli")
        identity = OAuthService.verify_apple_id_token(payload.id_token)
        return await AuthService.oauth_login_or_register(
            provider=identity["provider"],
            email=identity["email"],
            subject=identity["subject"],
            full_name=payload.full_name or identity.get("full_name"),
            avatar_url=payload.avatar_url or identity.get("avatar_url"),
            session=session,
        )
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
        ) from exc
