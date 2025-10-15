# InvoiceWind Backend Roadmap

This document captures the current status of the backend skeleton and the enhancement backlog required before production deployment. It can be handed to engineers or AI tools (e.g. Cursor) to continue implementation.

---

## ✅ Current Deliverables

- **Project Scaffolding**
  - FastAPI app factory (`app/main.py`) with health check and CORS configuration.
  - Modular package layout (`api/`, `core/`, `models/`, `schemas/`, `services/`).
  - Requirements list, `.env` template, and base README.
  - High-level setup guide (`docs/backend-setup.md`).

- **Authentication & Profile**
  - Email/username + password login。
  - Phone login with数据库持久化的验证码（包含冷却、过期、尝试次数限制；短信发送待接入）。
  - Registration endpoint with hashed passwords。
  - JWT access/refresh token issuing（刷新令牌落库，可在刷新时吊销旧令牌）。
  - User profile endpoints (`GET/PATCH /users/me`)。

- **OCR & Usage**
  - `OCRService` integrates DashScope (Qwen-VL) for invoice recognition (response parsing, result persistence).
  - Usage quota creation/consumption with per-request logging.
  - Invoice history storage and query endpoints.

- **Subscriptions**
  - Stub endpoints for App Store receipt verification & status query (sets demo 30-day expiry).

- **API Surface**
  - `/auth`, `/users`, `/usage`, `/ocr`, `/history`, `/subscriptions` routes registered in a unified router.
  - Auto-generated OpenAPI docs via FastAPI.

- **Data Models & Migrations**
  - SQLModel tables for users, profiles, quotas, usage logs, invoices, subscriptions、刷新令牌、验证码。
  - Alembic baseline migration (`alembic/versions/0001_initial_schema.py`) 管理 schema 演进。

---

## 🚧 Pending Tasks (Prioritized)

### 1. Security & Authentication Hardening
- 接入 Aliyun SMS / Redis(Tair) 以发送验证码、实现限流与黑名单。
- 实现刷新令牌撤销/黑名单策略，补充密码复杂度、账号锁定。
- Enforce password policy, account lockout, basic rate limiting.
- Add request validation & sanitization (length checks, regex, etc.).

### 2. Persistence & Migrations
- Add transactional handling & error rollbacks around multi-step operations.
- Review indexes, constraints, and data retention policies.

### 3. OCR Pipeline Resilience
- Implement DashScope retry/backoff, timeout handling, circuit breaker.
- Calculate actual cost (based on token usage & pricing) and store in `UsageLog`.
- Support fallback / manual review path when recognition fails.
- Expose warning flags when monetary totals mismatch (`amount_excl_tax + tax_amount ≠ total`).

### 4. Subscriptions & Billing
- Integrate App Store Server API (App Store Server Notifications & receipt verification).
- Map products to quota plans (upgrade/downgrade logic, cycle resets).
- Implement scheduled job to downgrade expired subscriptions.

### 5. Infrastructure & Deployment
- Author Dockerfile + docker-compose for dev/test; prepare production build pipeline.
- Add IaC (Terraform or ROS) for VPC, ECS/FC, RDS, Redis, OSS, API Gateway.
- Secrets management via Aliyun KMS/Secrets Manager.
- Set up logging/metrics (Aliyun SLS, Prometheus) and alerting.

### 6. Testing & Quality Gates
- Unit tests for services (auth, usage, OCR parsing) via pytest.
- Integration tests with HTTPX & SQLite (and mocked DashScope/SMS).
- Load test scripts (Locust/Vegeta) for OCR throughput baseline.
- CI workflow (GitHub Actions/Aliyun Code) covering lint, tests, build.

### 7. Admin & Ops Tooling
- Admin endpoints (quota adjustment, user status toggle, usage exports).
- Audit logging (who did what, when).
- API versioning strategy & change log.

### 8. Documentation Enhancements
- Endpoint reference with request/response samples & error codes.
- Operational playbook (deployment steps, rollback, rotation routines).
- Security checklist & compliance notes (PIPL, data residency).

---

## Suggested Iteration Plan

1. **Sprint A – Auth & Persistence**
   - 接入 SMS/Redis，完善验证码与刷新令牌安全策略。
   - Docker compose for local dev，补充 Alembic 工作流（已建基线，可继续增量）。
   - Basic unit tests for auth + usage.

2. **Sprint B – OCR Reliability**
   - DashScope retry & cost tracking, validation improvements.
   - Usage rollback on failure, manual override endpoint (optional).
   - Expanded tests & sample dataset.

3. **Sprint C – Deployment Pipeline**
   - Dockerfile + CI/CD, Terraform scaffolding, secrets management.
   - Logging/monitoring hooks, rate limiting, API Gateway config.

4. **Sprint D – Subscriptions & Admin**
   - App Store receipt verification, scheduled downgrade job.
   - Admin APIs, audit trail, documentation & postman collection.

Each sprint should conclude with test runs, code reviews, and updated documentation before moving forward.

---

## Handoff Notes

- The current code is runnable for demos but **not production-ready**.
- All TODOs above should be addressed before deploying to Aliyun.
- Use this roadmap alongside `docs/backend-setup.md` when working with AI assistants or new engineers to ensure consistent understanding of remaining work.
