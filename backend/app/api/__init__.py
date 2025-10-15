from fastapi import APIRouter

from .routes import auth, ocr, usage, history, subscription, users

api_router = APIRouter()
api_router.include_router(auth.router, prefix="/auth", tags=["auth"])
api_router.include_router(users.router, prefix="/users", tags=["users"])
api_router.include_router(usage.router, prefix="/usage", tags=["usage"])
api_router.include_router(ocr.router, prefix="/ocr", tags=["ocr"])
api_router.include_router(history.router, prefix="/history", tags=["history"])
api_router.include_router(subscription.router, prefix="/subscriptions", tags=["subscriptions"])
