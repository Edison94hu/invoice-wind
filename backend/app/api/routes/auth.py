from fastapi import APIRouter, Depends

from ...schemas import (
    LoginRequest,
    PhoneCodeRequest,
    PhoneVerifyRequest,
    RefreshTokenRequest,
    RegisterRequest,
    TokenResponse,
)
from ...services.auth import AuthService
from ...core.deps import get_auth_service

router = APIRouter()


@router.post("/login/password", response_model=TokenResponse)
async def login_with_password(
    payload: LoginRequest,
    auth_service: AuthService = Depends(get_auth_service),
) -> TokenResponse:
    return await auth_service.login(payload)


@router.post("/login/phone/send-code")
async def send_phone_code(
    payload: PhoneCodeRequest,
    auth_service: AuthService = Depends(get_auth_service),
) -> dict:
    # For demo, return the code directly. Production should remove code field.
    return await auth_service.send_phone_code(payload)


@router.post("/login/phone/verify", response_model=TokenResponse)
async def verify_phone_code(
    payload: PhoneVerifyRequest,
    auth_service: AuthService = Depends(get_auth_service),
) -> TokenResponse:
    return await auth_service.verify_phone_code(payload)


@router.post("/register", response_model=TokenResponse)
async def register_account(
    payload: RegisterRequest,
    auth_service: AuthService = Depends(get_auth_service),
) -> TokenResponse:
    return await auth_service.register(payload)


@router.post("/token/refresh", response_model=TokenResponse)
async def refresh_token(
    payload: RefreshTokenRequest,
    auth_service: AuthService = Depends(get_auth_service),
) -> TokenResponse:
    return await auth_service.refresh(payload.refresh_token)
