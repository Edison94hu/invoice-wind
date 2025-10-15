from fastapi import APIRouter, Depends

from ...core.deps import get_current_user, get_subscription_service
from ...models import User
from ...schemas import ReceiptVerifyRequest, SubscriptionStatusResponse
from ...services.subscription import SubscriptionService

router = APIRouter()


@router.get("/status", response_model=SubscriptionStatusResponse)
async def get_subscription_status(
    current_user: User = Depends(get_current_user),
    subscription_service: SubscriptionService = Depends(get_subscription_service),
) -> SubscriptionStatusResponse:
    return await subscription_service.get_status(current_user.id)


@router.post("/verify-receipt", response_model=SubscriptionStatusResponse)
async def verify_receipt(
    payload: ReceiptVerifyRequest,
    current_user: User = Depends(get_current_user),
    subscription_service: SubscriptionService = Depends(get_subscription_service),
) -> SubscriptionStatusResponse:
    return await subscription_service.verify_app_store_receipt(current_user.id, payload)
