from functools import lru_cache
from typing import Literal, Optional

from pydantic import BaseSettings, Field, HttpUrl


class Settings(BaseSettings):
    app_env: Literal["local", "dev", "staging", "prod"] = Field(default="local", env="APP_ENV")
    log_level: str = Field(default="INFO", env="LOG_LEVEL")

    database_url: str = Field(default="sqlite+aiosqlite:///./invoice_wind.db", env="DATABASE_URL")
    redis_url: str = Field(default="redis://localhost:6379/0", env="REDIS_URL")

    jwt_secret: str = Field(..., env="JWT_SECRET")
    jwt_expire_min: int = Field(default=30, env="JWT_EXPIRE_MIN")
    jwt_refresh_expire_min: int = Field(default=60 * 24 * 30, env="JWT_REFRESH_EXPIRE_MIN")

    dashscope_api_key: Optional[str] = Field(default=None, env="DASH_SCOPE_API_KEY")
    dashscope_endpoint: HttpUrl = Field(
        default="https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generations"
    )
    dashscope_model: str = Field(default="qwen-vl-plus", env="DASH_SCOPE_MODEL")

    sms_access_key: Optional[str] = Field(default=None, env="SMS_ACCESS_KEY")
    sms_secret_key: Optional[str] = Field(default=None, env="SMS_SECRET_KEY")
    sms_sign_name: Optional[str] = Field(default=None, env="SMS_SIGN_NAME")
    sms_template_id: Optional[str] = Field(default=None, env="SMS_TEMPLATE_ID")

    appstore_key_id: Optional[str] = Field(default=None, env="APPSTORE_KEY_ID")
    appstore_issuer_id: Optional[str] = Field(default=None, env="APPSTORE_ISSUER_ID")
    appstore_private_key_path: Optional[str] = Field(default=None, env="APPSTORE_PRIVATE_KEY_PATH")

    ocr_plan_basic_quota: int = Field(default=150, env="OCR_PLAN_BASIC_QUOTA")
    ocr_plan_pro_quota: int = Field(default=500, env="OCR_PLAN_PRO_QUOTA")
    ocr_plan_max_quota: int = Field(default=1000, env="OCR_PLAN_MAX_QUOTA")

    class Config:
        env_file = ".env"
        env_file_encoding = "utf-8"
        case_sensitive = False


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
