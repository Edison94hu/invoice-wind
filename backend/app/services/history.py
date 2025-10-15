from __future__ import annotations

from typing import Optional, Sequence

from sqlalchemy import select
from sqlmodel.ext.asyncio.session import AsyncSession

from ..models import InvoiceRecord


class HistoryService:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def list_records(self, user_id: int, limit: int = 50) -> Sequence[InvoiceRecord]:
        stmt = (
            select(InvoiceRecord)
            .where(InvoiceRecord.user_id == user_id)
            .order_by(InvoiceRecord.created_at.desc())
            .limit(limit)
        )
        result = await self.session.execute(stmt)
        return result.scalars().all()

    async def get_record(self, user_id: int, record_id: int) -> Optional[InvoiceRecord]:
        stmt = select(InvoiceRecord).where(
            InvoiceRecord.user_id == user_id,
            InvoiceRecord.id == record_id,
        )
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()
