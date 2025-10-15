from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel


class InvoiceRecordResponse(BaseModel):
    id: int
    record_uuid: str
    invoice_code: str
    invoice_number: str
    invoice_date: str
    purchaser_name: str
    purchaser_tax_number: str
    seller_name: str
    seller_tax_number: str
    amount_excl_tax: str
    tax_amount: str
    total_amount: str
    check_code: str
    notes: str
    image_url: Optional[str]
    created_at: datetime


class InvoiceListResponse(BaseModel):
    items: List[InvoiceRecordResponse]
    total: int
