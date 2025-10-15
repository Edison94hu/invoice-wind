from __future__ import annotations

import json
import secrets
from dataclasses import dataclass
from typing import Any, Dict, Optional, Tuple

import httpx
from fastapi import HTTPException, status
from sqlmodel.ext.asyncio.session import AsyncSession

from ..core.config import get_settings
from ..models import InvoiceRecord, UsageStatus, User
from ..schemas import OCRInvoiceFields, OCRRequest, OCRResponse
from .usage import UsageService


@dataclass
class DashScopeUsage:
    prompt_tokens: int = 0
    completion_tokens: int = 0
    total_tokens: int = 0
    total_cost_cents: int = 0


class OCRService:
    def __init__(self, session: AsyncSession):
        self.session = session
        self.usage_service = UsageService(session=session)

    async def recognize(self, user: User, request: OCRRequest) -> OCRResponse:
        await self.usage_service.consume(user.id)
        request_id = request.request_id or secrets.token_hex(8)

        try:
            dashscope_payload = self._build_dashscope_payload(request.image_base64)
            response_json = await self._call_dashscope(dashscope_payload)
            fields, usage_metrics = self._extract_fields(response_json)
        except HTTPException:
            raise
        except Exception as exc:  # noqa: BLE001
            raise HTTPException(status_code=500, detail="发票识别失败，请稍后再试。") from exc

        log = await self.usage_service.log_usage(
            user_id=user.id,
            request_id=request_id,
            status=UsageStatus.SUCCESS,
            tokens_prompt=usage_metrics.prompt_tokens,
            tokens_completion=usage_metrics.completion_tokens,
            total_cost_cents=usage_metrics.total_cost_cents,
            raw_response=json.dumps(response_json, ensure_ascii=False) if request.return_raw else None,
        )

        invoice = InvoiceRecord(
            user_id=user.id,
            record_uuid=request_id,
            invoice_code=fields.invoice_code,
            invoice_number=fields.invoice_number,
            invoice_date=fields.invoice_date,
            purchaser_name=fields.purchaser_name,
            purchaser_tax_number=fields.purchaser_tax_number,
            seller_name=fields.seller_name,
            seller_tax_number=fields.seller_tax_number,
            amount_excl_tax=fields.amount_excl_tax,
            tax_amount=fields.tax_amount,
            total_amount=fields.total_amount,
            check_code=fields.check_code,
            notes=fields.notes,
        )
        self.session.add(invoice)
        await self.session.commit()
        await self.session.refresh(invoice)

        return OCRResponse(
            fields=fields,
            usage_log_id=log.id,
            tokens_prompt=usage_metrics.prompt_tokens,
            tokens_completion=usage_metrics.completion_tokens,
            total_cost_cents=usage_metrics.total_cost_cents,
            raw_response=response_json if request.return_raw else None,
        )

    def _build_dashscope_payload(self, image_base64: str) -> Dict[str, Any]:
        settings = get_settings()
        prompt = (
            "请从发票图片中提取以下字段并以 JSON 返回："
            "invoice_code, invoice_number, invoice_date(YYYY-MM-DD), "
            "purchaser_name, purchaser_tax_number, seller_name, seller_tax_number, "
            "amount_excl_tax, tax_amount, total_amount, check_code, notes。"
            "若字段缺失，请返回空字符串。直接返回 JSON，不要附加解释。"
        )
        return {
            "model": settings.dashscope_model,
            "input": {
                "messages": [
                    {
                        "role": "system",
                        "content": [
                            {"type": "text", "text": "你是发票识别助手。"},
                        ],
                    },
                    {
                        "role": "user",
                        "content": [
                            {"type": "text", "text": prompt},
                            {"type": "image", "image_base64": image_base64},
                        ],
                    },
                ]
            },
        }

    async def _call_dashscope(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        settings = get_settings()
        if not settings.dashscope_api_key:
            raise HTTPException(status_code=500, detail="DashScope API key 未配置。")
        headers = {
            "Authorization": f"Bearer {settings.dashscope_api_key}",
            "Content-Type": "application/json",
        }
        async with httpx.AsyncClient(timeout=60) as client:
            response = await client.post(str(settings.dashscope_endpoint), headers=headers, json=payload)
        if response.status_code >= 400:
            detail = response.text
            raise HTTPException(status_code=502, detail=f"DashScope 调用失败：{detail}")
        return response.json()

    def _extract_fields(self, data: Dict[str, Any]) -> Tuple[OCRInvoiceFields, DashScopeUsage]:
        usage = data.get("usage", {})
        usage_metrics = DashScopeUsage(
            prompt_tokens=usage.get("input_tokens", 0),
            completion_tokens=usage.get("output_tokens", 0),
            total_tokens=usage.get("total_tokens", 0),
        )
        # DashScope 暂未提供费用，稍后可结合定价计算。
        message_items = (
            data.get("output", {})
            .get("choices", [{}])[0]
            .get("message", {})
            .get("content", [])
        )
        text_chunks = [item.get("text", "") for item in message_items if item.get("type") == "text"]
        combined_text = "\n".join(text_chunks).strip()
        if not combined_text:
            raise HTTPException(status_code=500, detail="未能获取识别结果。")
        try:
            parsed = json.loads(combined_text)
        except json.JSONDecodeError:
            # 尝试从文本中提取 JSON
            json_start = combined_text.find("{")
            json_end = combined_text.rfind("}")
            if json_start != -1 and json_end != -1:
                parsed = json.loads(combined_text[json_start : json_end + 1])
            else:
                raise HTTPException(status_code=500, detail="识别结果格式不正确。")
        fields = OCRInvoiceFields(**{k: str(v) if v is not None else "" for k, v in parsed.items()})
        return fields, usage_metrics
