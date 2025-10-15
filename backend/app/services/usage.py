from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Optional, Sequence

from fastapi import HTTPException, status
from sqlalchemy import select, update
from sqlalchemy.exc import NoResultFound
from sqlmodel.ext.asyncio.session import AsyncSession

from ..core.config import get_settings
from ..models import UsageLog, UsageQuota, UsageStatus


DEFAULT_CYCLE_DAYS = 30


class UsageService:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def ensure_quota(self, user_id: int) -> UsageQuota:
        stmt = select(UsageQuota).where(UsageQuota.user_id == user_id)
        result = await self.session.execute(stmt)
        quota = result.scalar_one_or_none()
        if quota:
            return quota
        settings = get_settings()
        now = datetime.now(timezone.utc)
        quota = UsageQuota(
            user_id=user_id,
            plan_id="basic",
            total_quota=settings.ocr_plan_basic_quota,
            consumed=0,
            cycle_start=now,
            cycle_end=now + timedelta(days=DEFAULT_CYCLE_DAYS),
        )
        self.session.add(quota)
        await self.session.commit()
        await self.session.refresh(quota)
        return quota

    async def get_quota(self, user_id: int) -> UsageQuota:
        quota = await self.ensure_quota(user_id)
        return quota

    async def consume(self, user_id: int, cost: int = 1) -> UsageQuota:
        quota = await self.ensure_quota(user_id)
        if quota.consumed + cost > quota.total_quota:
            raise HTTPException(status_code=status.HTTP_402_PAYMENT_REQUIRED, detail="OCR 配额不足。")
        quota.consumed += cost
        await self.session.commit()
        await self.session.refresh(quota)
        return quota

    async def log_usage(
        self,
        *,
        user_id: int,
        request_id: str,
        status: UsageStatus,
        tokens_prompt: int,
        tokens_completion: int,
        total_cost_cents: int,
        message: Optional[str] = None,
        raw_response: Optional[str] = None,
    ) -> UsageLog:
        log = UsageLog(
            user_id=user_id,
            request_id=request_id,
            status=status,
            tokens_prompt=tokens_prompt,
            tokens_completion=tokens_completion,
            total_cost_cents=total_cost_cents,
            message=message,
            raw_response=raw_response,
        )
        self.session.add(log)
        await self.session.commit()
        await self.session.refresh(log)
        return log

    async def recent_logs(self, user_id: int, limit: int = 50) -> Sequence[UsageLog]:
        stmt = select(UsageLog).where(UsageLog.user_id == user_id).order_by(UsageLog.created_at.desc()).limit(limit)
        result = await self.session.execute(stmt)
        return result.scalars().all()
