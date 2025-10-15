from typing import List

from fastapi import APIRouter, Depends

from ...core.deps import get_current_user, get_usage_service
from ...models import User
from ...schemas import QuotaResponse, UsageLogResponse
from ...services.usage import UsageService

router = APIRouter()


@router.get("/quota", response_model=QuotaResponse)
async def get_quota(
    current_user: User = Depends(get_current_user),
    usage_service: UsageService = Depends(get_usage_service),
) -> QuotaResponse:
    quota = await usage_service.get_quota(current_user.id)
    return QuotaResponse(
        plan_id=quota.plan_id,
        total_quota=quota.total_quota,
        consumed=quota.consumed,
        remaining=max(quota.total_quota - quota.consumed, 0),
        cycle_start=quota.cycle_start,
        cycle_end=quota.cycle_end,
    )


@router.get("/logs", response_model=List[UsageLogResponse])
async def list_usage_logs(
    current_user: User = Depends(get_current_user),
    usage_service: UsageService = Depends(get_usage_service),
) -> list[UsageLogResponse]:
    logs = await usage_service.recent_logs(current_user.id)
    return [
        UsageLogResponse(
            id=log.id,
            request_id=log.request_id,
            status=log.status,
            tokens_prompt=log.tokens_prompt,
            tokens_completion=log.tokens_completion,
            total_cost_cents=log.total_cost_cents,
            created_at=log.created_at,
            message=log.message,
        )
        for log in logs
    ]
