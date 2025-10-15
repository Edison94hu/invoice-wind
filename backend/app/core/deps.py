from typing import AsyncIterator

from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlmodel.ext.asyncio.session import AsyncSession

from .database import get_session
from ..services.auth import AuthService
from ..services.usage import UsageService
from ..services.ocr import OCRService
from ..services.history import HistoryService
from ..services.subscription import SubscriptionService

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login/password")


async def get_db() -> AsyncIterator[AsyncSession]:
    async for session in get_session():
        yield session


def get_auth_service(session: AsyncSession = Depends(get_db)) -> AuthService:
    return AuthService(session=session)


def get_usage_service(session: AsyncSession = Depends(get_db)) -> UsageService:
    return UsageService(session=session)


def get_ocr_service(session: AsyncSession = Depends(get_db)) -> OCRService:
    return OCRService(session=session)


def get_history_service(session: AsyncSession = Depends(get_db)) -> HistoryService:
    return HistoryService(session=session)


def get_subscription_service(session: AsyncSession = Depends(get_db)) -> SubscriptionService:
    return SubscriptionService(session=session)


async def get_current_user(
    token: str = Depends(oauth2_scheme), auth_service: AuthService = Depends(get_auth_service)
):
    try:
        from ..core.security import decode_token

        payload = decode_token(token)
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="无效的令牌") from exc
    user_id = payload.get("sub")
    if not user_id:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="无效的令牌")
    user = await auth_service.get_user_by_id(user_id)
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="用户不存在")
    return user
