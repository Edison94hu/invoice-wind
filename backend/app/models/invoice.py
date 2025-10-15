from __future__ import annotations

from datetime import datetime
from typing import Optional

from sqlmodel import Field, SQLModel


class InvoiceRecord(SQLModel, table=True):
    __tablename__ = "invoice_records"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", index=True)
    record_uuid: str = Field(index=True, unique=True)
    invoice_code: str = Field(default="")
    invoice_number: str = Field(default="")
    invoice_date: str = Field(default="")
    purchaser_name: str = Field(default="")
    purchaser_tax_number: str = Field(default="")
    seller_name: str = Field(default="")
    seller_tax_number: str = Field(default="")
    amount_excl_tax: str = Field(default="")
    tax_amount: str = Field(default="")
    total_amount: str = Field(default="")
    check_code: str = Field(default="")
    notes: str = Field(default="")
    image_url: Optional[str] = Field(default=None)
    raw_payload: Optional[str] = Field(default=None, sa_column_kwargs={"type_": "TEXT"})
    created_at: datetime = Field(default_factory=datetime.utcnow)
