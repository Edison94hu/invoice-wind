from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import Optional

from sqlmodel import Field, SQLModel


class UsageStatus(str, Enum):
    SUCCESS = "success"
    FAIL = "fail"


class UsageQuota(SQLModel, table=True):
    __tablename__ = "usage_quota"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", unique=True, index=True)
    plan_id: str = Field(default="basic")
    total_quota: int = Field(default=150)
    consumed: int = Field(default=0)
    cycle_start: datetime = Field(default_factory=datetime.utcnow)
    cycle_end: datetime = Field(default_factory=datetime.utcnow)


class UsageLog(SQLModel, table=True):
    __tablename__ = "usage_logs"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", index=True)
    request_id: str = Field(index=True)
    status: UsageStatus = Field(default=UsageStatus.SUCCESS)
    tokens_prompt: int = Field(default=0)
    tokens_completion: int = Field(default=0)
    total_cost_cents: int = Field(default=0)
    created_at: datetime = Field(default_factory=datetime.utcnow)
    message: Optional[str] = Field(default=None)
    raw_response: Optional[str] = Field(default=None, sa_column_kwargs={"type_": "TEXT"})
