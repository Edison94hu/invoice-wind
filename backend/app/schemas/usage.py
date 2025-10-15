from datetime import datetime
from typing import Optional

from pydantic import BaseModel

from ..models.usage import UsageStatus


class QuotaResponse(BaseModel):
    plan_id: str
    total_quota: int
    consumed: int
    remaining: int
    cycle_start: datetime
    cycle_end: datetime


class UsageLogResponse(BaseModel):
    id: int
    request_id: str
    status: UsageStatus
    tokens_prompt: int
    tokens_completion: int
    total_cost_cents: int
    created_at: datetime
    message: Optional[str] = None
