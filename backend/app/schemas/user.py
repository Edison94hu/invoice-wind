from typing import Optional

from pydantic import BaseModel, EmailStr, computed_field

from ..models import AuthProvider, UserStatus


class UserProfileResponse(BaseModel):
    avatar_seed: str
    plan_name: str
    ocr_quota: int
    ocr_used: int

    @computed_field
    def ocr_remaining(self) -> int:
        return max(self.ocr_quota - self.ocr_used, 0)


class UserResponse(BaseModel):
    id: int
    external_id: str
    phone: Optional[str]
    email: Optional[EmailStr]
    username: Optional[str]
    provider: AuthProvider
    status: UserStatus
    profile: Optional[UserProfileResponse]


class UpdateProfileRequest(BaseModel):
    username: Optional[str] = None
    avatar_seed: Optional[str] = None
