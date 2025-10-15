from fastapi import APIRouter, Depends
from sqlmodel.ext.asyncio.session import AsyncSession

from ...core.deps import get_auth_service, get_current_user, get_db
from ...models import User
from ...schemas import UpdateProfileRequest, UserProfileResponse, UserResponse
from ...services.auth import AuthService

router = APIRouter()


def _serialize_user(user: User) -> UserResponse:
    profile = None
    if user.profile:
        profile = UserProfileResponse(
            avatar_seed=user.profile.avatar_seed,
            plan_name=user.profile.plan_name,
            ocr_quota=user.profile.ocr_quota,
            ocr_used=user.profile.ocr_used,
        )
    return UserResponse(
        id=user.id,
        external_id=user.external_id,
        phone=user.phone,
        email=user.email,
        username=user.username,
        provider=user.provider,
        status=user.status,
        profile=profile,
    )


@router.get("/me", response_model=UserResponse)
async def get_me(current_user: User = Depends(get_current_user)) -> UserResponse:
    return _serialize_user(current_user)


@router.patch("/me", response_model=UserResponse)
async def update_profile(
    payload: UpdateProfileRequest,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_db),
    auth_service: AuthService = Depends(get_auth_service),
) -> UserResponse:
    if payload.username:
        current_user.username = payload.username
    if payload.avatar_seed and current_user.profile:
        current_user.profile.avatar_seed = payload.avatar_seed
    await session.commit()
    await session.refresh(current_user)
    if current_user.profile:
        await session.refresh(current_user.profile)
    return _serialize_user(current_user)
