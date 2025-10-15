# InvoiceWind Backend Setup Guide

This guide describes the architecture, feature scope, and deployment workflow for the InvoiceWind backend service. It is designed to be used with AI pair-programming tools (Cursor/Copilot) or team members who will continue building the system.

## 1. Goals & Scope

- **User Authentication**: Phone + SMS code, email/password, and Apple login (placeholder) with JWT + refresh tokens.
- **OCR Pipeline**: Invoke DashScope (Qwen-VL) to recognise invoice fields, validate results, log token usage, and persist invoice records.
- **Usage Management**: Track per-user OCR quotas, consumption, and history logs.
- **Subscriptions**: Manage App Store receipts (stub), store subscription status, and adjust quotas based on plan.
- **History & Export**: Provide APIs for listing invoice recognition results.
- **Admin Hooks**: Placeholder for quota adjustments, audit logs.
- **Infrastructure**: Ready for SQLite (local) and MySQL/PostgreSQL (production), Redis integration points, and containerized deployment.

## 2. Architecture Overview

```
backend/
├── app/
│   ├── api/                     # FastAPI routers
│   ├── core/                    # Settings, database, security utilities
│   ├── models/                  # SQLModel ORM models
│   ├── schemas/                 # Pydantic request/response schemas
│   ├── services/                # Business logic (auth, usage, OCR, history, subscriptions)
│   └── main.py                  # App factory & entrypoint
├── docs/                        # Additional documentation (this file)
├── requirements.txt
├── README.md
└── .env.example
```

- **FastAPI** provides REST endpoints and generates OpenAPI docs automatically.
- **SQLModel + AsyncSession** abstracts the database; SQLite is the default for dev, but connection strings can point to MySQL/PolarDB.
- **DashScope (Qwen-VL)** integration is encapsulated in `OCRService`.
- **OTP codes** are now persisted到 `otp_codes` 表（含冷却与过期），短信发送和 Redis 限流仍待接入。

## 3. Key Services

| Service | Responsibility | File |
|---------|----------------|------|
| `AuthService` | Account registration, login, phone OTP, token issuing | `app/services/auth.py` |
| `UsageService` | Quota creation, consumption, usage logs | `app/services/usage.py` |
| `OCRService` | Calls DashScope API, parses invoice fields, stores history | `app/services/ocr.py` |
| `HistoryService` | Read-only invoice record queries | `app/services/history.py` |
| `SubscriptionService` | Placeholder for App Store receipt validation | `app/services/subscription.py` |

API routers under `app/api/routes/` expose the business functionality. See section 5 for endpoint summary.

## 4. Configuration & Environment

Create a `.env` file using `.env.example` as template:

```
APP_ENV=local
DATABASE_URL=sqlite+aiosqlite:///./invoice_wind.db
REDIS_URL=redis://localhost:6379/0
JWT_SECRET=change_me
DASH_SCOPE_API_KEY=your_dashscope_key
...
```

For production:
- Swap `DATABASE_URL` to MySQL/PolarDB (`mysql+asyncmy://user:pass@host:3306/invoice_wind`).
- Configure `REDIS_URL` to Tair/Redis instance.
- Inject secrets via Aliyun KMS or environment variables (do not commit `.env`).
- Set `DASH_SCOPE_MODEL` to `qwen-vl-max` if needed.

## 5. API Surface Summary

> Full documentation available at `/docs` once the server is running.

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/auth/login/password` | POST | Email/username + password login |
| `/auth/login/phone/send-code` | POST | Send SMS code (demo implementation returns the code) |
| `/auth/login/phone/verify` | POST | Verify code and sign in |
| `/auth/register` | POST | Register new account |
| `/auth/token/refresh` | POST | Refresh JWT |
| `/users/me` | GET | Fetch current user profile + quota |
| `/users/me` | PATCH | Update display name/avatar seed |
| `/usage/quota` | GET | Retrieve quota status |
| `/usage/logs` | GET | Recent OCR usage logs |
| `/ocr/recognize` | POST | Perform OCR via Qwen-VL, returns extracted fields |
| `/history/` | GET | List invoice history |
| `/history/{id}` | GET | Fetch a single invoice record |
| `/subscriptions/status` | GET | Current subscription info |
| `/subscriptions/verify-receipt` | POST | Stub for App Store receipt validation |
| `/healthz` | GET | Health check |

All protected routes require Bearer tokens (OAuth2 password flow). Tokens are obtained from the login/register endpoints.

## 6. Running Locally

```bash
python3.11 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env  # fill in JWT_SECRET, etc.
alembic upgrade head
uvicorn app.main:app --reload
```

SQLite tables will be created via Alembic迁移；如果切换到 MySQL/PostgreSQL，请更新 `DATABASE_URL` 并运行相同的迁移命令。

Swagger UI: http://localhost:8000/docs  
OpenAPI JSON: http://localhost:8000/openapi.json

## 7. Deployment Notes

1. **Containerize** with the sample `Dockerfile` (TODO) and push to ACR.  
2. **Provision** Aliyun resources: VPC, ECS/FC, RDS/PolarDB, Redis (Tair), OSS bucket, API Gateway/SLB, DashScope key.  
3. **Secrets**: inject via environment variables or Aliyun Secrets Manager.  
4. **Migrations**: Alembic 已就绪；部署前运行 `alembic upgrade head`，并在模型变更后使用 `alembic revision --autogenerate` 生成脚本。  
5. **Observability**: forward logs to SLS; add metrics/alerts as needed.  
6. **Scaling**: for high OCR throughput, consider queueing tasks and scaling workers.  

## 8. TODO & Extensions

- Integrate Aliyun SMS + Redis/Tair 为 OTP 分发与限流（目前为数据库存储 + 明文返回，用于演示）。
- Replace DashScope stub cost with actual pricing formula.
- Implement App Store Server API verification.
- Add admin endpoints (quota adjustments, user suspension).
- Create Alembic migration scripts.
- Integrate PaddleOCR as fallback for offline mode.
- Add automated tests (`pytest`) and CI workflow.
- Harden security: rate limiting, IP filtering, WAF, input validation.

Keep this document updated as the backend evolves. Cursor or other AI agents can reference it to generate additional modules, migrations, or integration code.
