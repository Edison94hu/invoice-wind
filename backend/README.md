# Backend Service for InvoiceWind

This directory contains a FastAPI-based backend that provides user authentication, OCR usage tracking, and invoice recognition endpoints for the InvoiceWind iOS app.

## Quick Start (Local Development)

1. Create and activate a virtual environment:
   ```bash
   python3.11 -m venv .venv
   source .venv/bin/activate
   ```

2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```

3. Copy `.env.example` to `.env` and fill in required secrets (DashScope API key, JWT secret, etc).

4. Run database migrations (SQLite by default):
   ```bash
   alembic upgrade head
   ```

5. Start the development server:
   ```bash
   uvicorn app.main:app --reload
   ```

6. Open Swagger docs at [http://localhost:8000/docs](http://localhost:8000/docs).

## Project Layout

```
backend/
├── alembic/                 # Database migrations
├── app/
│   ├── api/                 # Route definitions
│   ├── core/                # Configuration, logging, security utilities
│   ├── models/              # SQLModel ORM models
│   ├── schemas/             # Pydantic request/response models
│   ├── services/            # Business logic layers
│   ├── tasks/               # Background jobs & schedulers
│   └── main.py              # FastAPI application factory
├── requirements.txt
├── README.md
└── .env.example
```

## Key Features

- Phone/Email based authentication with JWT & refresh tokens.
- OTP codes stored in the database (cooldown + expiry enforcement); SMS sending still TODO.
- Persisted refresh tokens that can be revoked during refresh.
- OCR quota tracking, usage logs, and invoice history endpoints.
- Integration hook for DashScope (Qwen-VL) invoice recognition.
- Modular architecture with clear separation of API, services, and persistence.
- Ready for Postgres/MySQL in production (SQLite by default for dev).

## Migrations

Alembic is configured under the `alembic/` directory. Common commands:

```bash
# apply the latest migrations
alembic upgrade head

# create a new revision after editing models
alembic revision --autogenerate -m "describe changes"
```

When targeting MySQL/PostgreSQL, update `DATABASE_URL` in `.env` and ensure the corresponding drivers (e.g. `pymysql`, `psycopg`) are installed.

## Next Steps

- Configure production-grade database and Redis instances.
- Hook up DashScope Qwen-VL API key and test OCR pipeline.
- Implement App Store receipt validation inside `SubscriptionService`.
- Integrate with OSS for storing invoice images if required.
