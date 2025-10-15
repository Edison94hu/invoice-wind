from __future__ import annotations

from enum import Enum
from typing import Optional

from sqlmodel import Field, Relationship, SQLModel


class AuthProvider(str, Enum):
    PHONE = "phone"
    EMAIL = "email"
    APPLE = "apple"


class UserStatus(str, Enum):
    ACTIVE = "active"
    SUSPENDED = "suspended"


class User(SQLModel, table=True):
    __tablename__ = "users"

    id: Optional[int] = Field(default=None, primary_key=True)
    external_id: str = Field(index=True, unique=True)
    phone: Optional[str] = Field(default=None, index=True, unique=True)
    email: Optional[str] = Field(default=None, index=True, unique=True)
    username: Optional[str] = Field(default=None, index=True, unique=True)
    password_hash: Optional[str] = Field(default=None)
    provider: AuthProvider = Field(default=AuthProvider.EMAIL, sa_column_kwargs={"nullable": False})
    status: UserStatus = Field(default=UserStatus.ACTIVE, sa_column_kwargs={"nullable": False})

    profile: Optional["UserProfile"] = Relationship(back_populates="user")


class UserProfile(SQLModel, table=True):
    __tablename__ = "user_profiles"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", unique=True)
    avatar_seed: str = Field(default="")
    plan_name: str = Field(default="体验版")
    ocr_quota: int = Field(default=150)
    ocr_used: int = Field(default=0)

    user: User = Relationship(back_populates="profile")
