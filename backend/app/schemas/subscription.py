from datetime import datetime
from typing import Optional

from pydantic import BaseModel

from ..models.subscription import SubscriptionPlatform, SubscriptionStatus


class SubscriptionStatusResponse(BaseModel):
    product_id: Optional[str] = None
    status: SubscriptionStatus = SubscriptionStatus.EXPIRED
    platform: SubscriptionPlatform = SubscriptionPlatform.UNKNOWN
    expiry_at: Optional[datetime] = None


class ReceiptVerifyRequest(BaseModel):
    transaction_receipt: str
