from __future__ import annotations

import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import HTTPException, status
from sqlalchemy.exc import IntegrityError
from sqlalchemy import select, delete
from sqlmodel.ext.asyncio.session import AsyncSession

from ..core.security import create_access_token, create_refresh_token, get_password_hash, verify_password
from ..core.config import get_settings
from ..models import AuthProvider, User, UserProfile, UserStatus, RefreshToken, OTPCode
from ..schemas import (
    LoginRequest,
    PhoneCodeRequest,
    PhoneVerifyRequest,
    RegisterRequest,
    TokenResponse,
)

_OTP_TTL_SECONDS = 5 * 60
_OTP_COOLDOWN_SECONDS = 60
_OTP_MAX_ATTEMPTS = 5


class AuthService:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def send_phone_code(self, payload: PhoneCodeRequest) -> dict[str, str]:
        phone = payload.phone
        now = datetime.now(timezone.utc)
        otp = await self._get_otp_record(phone)
        if otp and (now - otp.created_at).total_seconds() < _OTP_COOLDOWN_SECONDS:
            raise HTTPException(status_code=429, detail="验证码发送过于频繁，请稍后再试。")

        code = f"{secrets.randbelow(1_000_000):06d}"
        expires_at = now + timedelta(seconds=_OTP_TTL_SECONDS)

        if otp:
            otp.code = code
            otp.created_at = now
            otp.expires_at = expires_at
            otp.attempts = 0
        else:
            otp = OTPCode(phone=phone, code=code, created_at=now, expires_at=expires_at)
            self.session.add(otp)

        await self.session.commit()
        # TODO: integrate SMS provider here.
        return {"phone": phone, "code": code}

    async def verify_phone_code(self, payload: PhoneVerifyRequest) -> TokenResponse:
        phone = payload.phone
        otp = await self._get_otp_record(phone)
        now = datetime.now(timezone.utc)

        if not otp:
            raise HTTPException(status_code=400, detail="验证码无效或已过期。")
        if otp.is_expired(now=now):
            await self._delete_otp_record(phone)
            raise HTTPException(status_code=400, detail="验证码已过期，请重新获取。")
        if otp.code != payload.code:
            otp.attempts += 1
            await self.session.commit()
            if otp.attempts >= _OTP_MAX_ATTEMPTS:
                await self._delete_otp_record(phone)
            raise HTTPException(status_code=400, detail="验证码不正确，请重试。")

        await self._delete_otp_record(phone)

        user = await self._get_user_by_phone(phone)
        if not user:
            user = await self._create_user(
                external_id=phone,
                phone=phone,
                provider=AuthProvider.PHONE,
                username=self._mask_phone(phone),
            )
        return await self._issue_tokens(user)

    async def register(self, payload: RegisterRequest) -> TokenResponse:
        existing_email = await self._get_user_by_email(payload.email)
        if existing_email:
            raise HTTPException(status_code=400, detail="邮箱已被注册。")
        if len(payload.password) < 6:
            raise HTTPException(status_code=400, detail="密码至少 6 位字符。")
        password_hash = get_password_hash(payload.password)
        user = await self._create_user(
            external_id=secrets.token_hex(8),
            email=payload.email.lower(),
            username=payload.username.lower(),
            provider=AuthProvider.EMAIL,
            password_hash=password_hash,
        )
        return await self._issue_tokens(user)

    async def login(self, payload: LoginRequest) -> TokenResponse:
        identifier = payload.identifier.lower().strip()
        user = await self._get_user_by_email(identifier)
        if not user:
            user = await self._get_user_by_username(identifier)
        if not user or not user.password_hash or not verify_password(payload.password, user.password_hash):
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="账号或密码错误。")
        if user.status != UserStatus.ACTIVE:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="账号已被禁用。")
        return await self._issue_tokens(user)

    async def refresh(self, refresh_token: str) -> TokenResponse:
        from ..core.security import decode_token

        try:
            payload = decode_token(refresh_token)
        except Exception as exc:  # noqa: BLE001
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="刷新令牌无效") from exc
        if payload.get("type") != "refresh":
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="刷新令牌无效")

        stmt = select(RefreshToken).where(RefreshToken.token == refresh_token)
        result = await self.session.execute(stmt)
        stored_token = result.scalar_one_or_none()
        if not stored_token:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="刷新令牌不存在或已过期")

        now = datetime.now(timezone.utc)
        if stored_token.revoked_at is not None:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="刷新令牌已失效")
        if stored_token.expires_at <= now:
            await self.session.delete(stored_token)
            await self.session.commit()
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="刷新令牌已过期")

        user = await self.get_user_by_id(stored_token.user_id)
        if not user:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="用户不存在")

        stored_token.revoked_at = now
        await self.session.commit()
        return await self._issue_tokens(user)

    async def get_user_by_id(self, user_id: str | int) -> Optional[User]:
        stmt = select(User).where(User.id == int(user_id))
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def _get_user_by_phone(self, phone: str) -> Optional[User]:
        stmt = select(User).where(User.phone == phone)
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def _get_user_by_email(self, email: str) -> Optional[User]:
        stmt = select(User).where(User.email == email)
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def _get_user_by_username(self, username: str) -> Optional[User]:
        stmt = select(User).where(User.username == username)
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def _create_user(
        self,
        *,
        external_id: str,
        provider: AuthProvider,
        phone: Optional[str] = None,
        email: Optional[str] = None,
        username: Optional[str] = None,
        password_hash: Optional[str] = None,
    ) -> User:
        user = User(
            external_id=external_id,
            phone=phone,
            email=email,
            username=username,
            password_hash=password_hash,
            provider=provider,
        )
        profile = UserProfile(
            user=user,
            avatar_seed=username or external_id,
            plan_name="体验版",
            ocr_quota=150,
            ocr_used=0,
        )
        self.session.add(user)
        self.session.add(profile)
        try:
            await self.session.commit()
        except IntegrityError as exc:
            await self.session.rollback()
            raise HTTPException(status_code=400, detail="账号已存在。") from exc
        await self.session.refresh(user)
        if user.profile:
            await self.session.refresh(user.profile)
        return user

    async def _issue_tokens(self, user: User) -> TokenResponse:
        access_token = create_access_token(str(user.id), {"provider": user.provider.value})
        refresh_token = create_refresh_token(str(user.id))
        settings = get_settings()
        expire_delta = timedelta(minutes=settings.jwt_refresh_expire_min)
        expires_at = datetime.now(timezone.utc) + expire_delta

        refresh_row = RefreshToken(
            user_id=user.id,
            token=refresh_token,
            expires_at=expires_at,
        )
        self.session.add(refresh_row)
        await self.session.commit()

        return TokenResponse(
            access_token=access_token,
            refresh_token=refresh_token,
            expires_in=settings.jwt_expire_min * 60,
        )

    async def _get_otp_record(self, phone: str) -> Optional[OTPCode]:
        stmt = select(OTPCode).where(OTPCode.phone == phone)
        result = await self.session.execute(stmt)
        return result.scalar_one_or_none()

    async def _delete_otp_record(self, phone: str) -> None:
        stmt = delete(OTPCode).where(OTPCode.phone == phone)
        await self.session.execute(stmt)
        await self.session.commit()

    @staticmethod
    def _mask_phone(phone: str) -> str:
        if len(phone) == 11:
            return f"{phone[:3]}****{phone[-2:]}"
        return phone
