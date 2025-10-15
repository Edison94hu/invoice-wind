from datetime import datetime
from typing import Optional

from pydantic import BaseModel, EmailStr


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int


class LoginRequest(BaseModel):
    identifier: str
    password: str


class PhoneCodeRequest(BaseModel):
    phone: str


class PhoneVerifyRequest(BaseModel):
    phone: str
    code: str


class RegisterRequest(BaseModel):
    username: str
    email: EmailStr
    password: str


class RefreshTokenRequest(BaseModel):
    refresh_token: str
