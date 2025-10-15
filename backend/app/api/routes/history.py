from typing import List

from fastapi import APIRouter, Depends, HTTPException, status

from ...core.deps import get_current_user, get_history_service
from ...models import User
from ...schemas import InvoiceListResponse, InvoiceRecordResponse
from ...services.history import HistoryService

router = APIRouter()


def _serialize(record) -> InvoiceRecordResponse:
    return InvoiceRecordResponse(
        id=record.id,
        record_uuid=record.record_uuid,
        invoice_code=record.invoice_code,
        invoice_number=record.invoice_number,
        invoice_date=record.invoice_date,
        purchaser_name=record.purchaser_name,
        purchaser_tax_number=record.purchaser_tax_number,
        seller_name=record.seller_name,
        seller_tax_number=record.seller_tax_number,
        amount_excl_tax=record.amount_excl_tax,
        tax_amount=record.tax_amount,
        total_amount=record.total_amount,
        check_code=record.check_code,
        notes=record.notes,
        image_url=record.image_url,
        created_at=record.created_at,
    )


@router.get("/", response_model=InvoiceListResponse)
async def list_history(
    current_user: User = Depends(get_current_user),
    history_service: HistoryService = Depends(get_history_service),
) -> InvoiceListResponse:
    records = await history_service.list_records(current_user.id)
    return InvoiceListResponse(items=[_serialize(r) for r in records], total=len(records))


@router.get("/{record_id}", response_model=InvoiceRecordResponse)
async def get_history_record(
    record_id: int,
    current_user: User = Depends(get_current_user),
    history_service: HistoryService = Depends(get_history_service),
) -> InvoiceRecordResponse:
    record = await history_service.get_record(current_user.id, record_id)
    if not record:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="记录不存在")
    return _serialize(record)
