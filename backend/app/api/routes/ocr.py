from fastapi import APIRouter, Depends

from ...core.deps import get_current_user, get_ocr_service
from ...models import User
from ...schemas import OCRRequest, OCRResponse
from ...services.ocr import OCRService

router = APIRouter()


@router.post("/recognize", response_model=OCRResponse)
async def recognize_invoice(
    payload: OCRRequest,
    current_user: User = Depends(get_current_user),
    ocr_service: OCRService = Depends(get_ocr_service),
) -> OCRResponse:
    return await ocr_service.recognize(current_user, payload)
