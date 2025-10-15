from typing import Optional

from pydantic import BaseModel


class OCRRequest(BaseModel):
    image_base64: str
    request_id: Optional[str] = None
    source: str = "upload"
    return_raw: bool = False


class OCRInvoiceFields(BaseModel):
    invoice_code: str = ""
    invoice_number: str = ""
    invoice_date: str = ""
    purchaser_name: str = ""
    purchaser_tax_number: str = ""
    seller_name: str = ""
    seller_tax_number: str = ""
    amount_excl_tax: str = ""
    tax_amount: str = ""
    total_amount: str = ""
    check_code: str = ""
    notes: str = ""


class OCRResponse(BaseModel):
    fields: OCRInvoiceFields
    usage_log_id: int
    tokens_prompt: int
    tokens_completion: int
    total_cost_cents: int
    raw_response: Optional[dict] = None
