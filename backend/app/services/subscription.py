from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlmodel.ext.asyncio.session import AsyncSession

from ..models import Subscription, SubscriptionPlatform, SubscriptionStatus
from ..schemas import ReceiptVerifyRequest, SubscriptionStatusResponse


class SubscriptionService:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def get_status(self, user_id: int) -> SubscriptionStatusResponse:
        sub = await self._get_subscription(user_id)
        if not sub:
            return SubscriptionStatusResponse()
        return SubscriptionStatusResponse(
            product_id=sub.product_id,
            status=sub.status,
            platform=sub.platform,
            expiry_at=sub.expiry_at,
        )

    async def verify_app_store_receipt(self, user_id: int, payload: ReceiptVerifyRequest) -> SubscriptionStatusResponse:
        # TODO: integrate App Store Server API.
        # For now, mark as active for 30 days if receipt string is provided.
        if not payload.transaction_receipt:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="收据不能为空。")
        expiry = datetime.now(timezone.utc) + timedelta(days=30)
        subscription = await self._get_subscription(user_id)
        if not subscription:
            subscription = Subscription(
                user_id=user_id,
                product_id="appstore.demo",
                status=SubscriptionStatus.ACTIVE,
                platform=SubscriptionPlatform.APP_STORE,
                expiry_at=expiry,
                latest_receipt=payload.transaction_receipt,
            )
            self.session.add(subscription)
        else:
            subscription.product_id = subscription.product_id or "appstore.demo"
            subscription.status = SubscriptionStatus.ACTIVE
            subscription.platform = SubscriptionPlatform.APP_STORE
            subscription.expiry_at = expiry
            subscription.latest_receipt = payload.transaction_receipt
        await self.session.commit()
        await self.session.refresh(subscription)
        return SubscriptionStatusResponse(
            product_id=subscription.product_id,
            status=subscription.status,
            platform=subscription.platform,
            expiry_at=subscription.expiry_at,
        )

    async def _get_subscription(self, user_id: int) -> Optional[Subscription]:
        stmt = select(Subscription).where(Subscription.user_id == user_id)
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()
