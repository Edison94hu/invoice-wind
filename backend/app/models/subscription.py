from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import Optional

from sqlmodel import Field, SQLModel


class SubscriptionStatus(str, Enum):
    ACTIVE = "active"
    GRACE = "grace"
    EXPIRED = "expired"


class SubscriptionPlatform(str, Enum):
    APP_STORE = "app_store"
    UNKNOWN = "unknown"


class Subscription(SQLModel, table=True):
    __tablename__ = "subscriptions"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", unique=True)
    product_id: str = Field(default="")
    status: SubscriptionStatus = Field(default=SubscriptionStatus.EXPIRED)
    platform: SubscriptionPlatform = Field(default=SubscriptionPlatform.UNKNOWN)
    latest_receipt: Optional[str] = Field(default=None, sa_column_kwargs={"type_": "TEXT"})
    expiry_at: Optional[datetime] = Field(default=None)
    updated_at: datetime = Field(default_factory=datetime.utcnow)
