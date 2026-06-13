import secrets

import structlog
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select
from passlib.context import CryptContext
from datetime import timedelta

from app.db.models.user import User
from app.core.security import create_access_token, create_refresh_token
from app.schemas.auth import TokenResponse

logger = structlog.get_logger(__name__)

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


class AuthService:
    @staticmethod
    def hash_password(password: str) -> str:
        return pwd_context.hash(password)

    @staticmethod
    def verify_password(plain_password: str, hashed_password: str) -> bool:
        return pwd_context.verify(plain_password, hashed_password)

    @staticmethod
    async def register_user(email: str, password: str, session: AsyncSession) -> User:
        """Register a new user."""
        # Check if user already exists
        stmt = select(User).where(User.email == email)
        result = await session.execute(stmt)
        if result.scalar_one_or_none():
            raise ValueError(f"User with email {email} already exists")

        hashed_pwd = AuthService.hash_password(password)
        user = User(email=email, hashed_password=hashed_pwd)
        session.add(user)
        await session.commit()
        await session.refresh(user)
        logger.info("user_registered", email=email, user_id=str(user.id))
        return user

    @staticmethod
    async def login_user(email: str, password: str, session: AsyncSession) -> TokenResponse:
        """Authenticate user and return tokens."""
        stmt = select(User).where(User.email == email)
        result = await session.execute(stmt)
        user = result.scalar_one_or_none()

        if not user or not user.hashed_password:
            logger.warning("login_failed", email=email, reason="invalid_credentials")
            raise ValueError("Invalid email or password")

        if not AuthService.verify_password(password, user.hashed_password):
            logger.warning("login_failed", email=email, reason="invalid_credentials")
            raise ValueError("Invalid email or password")

        access_token = create_access_token(subject=str(user.id))
        refresh_token = create_refresh_token(subject=str(user.id))

        logger.info("user_login_success", email=email, user_id=str(user.id))
        return TokenResponse(access_token=access_token, refresh_token=refresh_token)

    @staticmethod
    async def oauth_login_or_register(
        *,
        provider: str,
        email: str,
        subject: str,
        full_name: str | None,
        avatar_url: str | None = None,
        session: AsyncSession,
    ) -> TokenResponse:
        stmt = select(User).where(User.provider_subject == subject)
        result = await session.execute(stmt)
        user = result.scalar_one_or_none()
        is_new_user = False

        if user is None:
            stmt = select(User).where(User.email == email)
            result = await session.execute(stmt)
            user = result.scalar_one_or_none()

        if user is None:
            user = User(
                email=email,
                hashed_password=None,
                full_name=full_name,
                avatar_url=avatar_url,
                auth_provider=provider,
                provider_subject=subject,
            )
            session.add(user)
            await session.commit()
            await session.refresh(user)
            is_new_user = True
            logger.info("oauth_user_registered", provider=provider, email=email, user_id=str(user.id))
        else:
            user.auth_provider = provider
            user.provider_subject = subject
            if full_name and not user.full_name:
                user.full_name = full_name
            if avatar_url and not user.avatar_url:
                user.avatar_url = avatar_url
            await session.commit()
            await session.refresh(user)
            logger.info(
                "oauth_user_login",
                provider=provider,
                email=email,
                user_id=str(user.id),
                is_new_user=is_new_user,
            )

        access_token = create_access_token(subject=str(user.id))
        refresh_token = create_refresh_token(subject=str(user.id))
        return TokenResponse(access_token=access_token, refresh_token=refresh_token)

    @staticmethod
    def _random_password() -> str:
        return secrets.token_urlsafe(32)
