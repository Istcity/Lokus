"""Admin — ETL ve bakım endpoint'leri."""

from __future__ import annotations

import logging
import secrets
from typing import Optional

from fastapi import APIRouter, Depends, Header, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from config import settings
from database import SessionLocal
from etl.wfs_fetcher import run_full_etl, run_seed_bootstrap

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/admin", tags=["admin"])


def require_admin_key(x_admin_key: Optional[str] = Header(default=None, alias="X-Admin-Key")) -> None:
    expected = settings.admin_api_key.strip()
    if not expected:
        raise HTTPException(
            status_code=503,
            detail="Admin endpoint devre dışı (ADMIN_API_KEY yapılandırılmamış).",
        )
    if not x_admin_key or not secrets.compare_digest(x_admin_key, expected):
        raise HTTPException(status_code=401, detail="Yetkisiz erişim.")


async def get_db_session() -> AsyncSession:
    async with SessionLocal() as session:
        yield session


@router.post("/etl/run", summary="ETL pipeline'ını manuel çalıştır", dependencies=[Depends(require_admin_key)])
async def run_etl(session: AsyncSession = Depends(get_db_session)):
    if settings.use_mock_data:
        raise HTTPException(
            status_code=400,
            detail="USE_MOCK_DATA=true iken ETL çalıştırılamaz. .env içinde false yapın.",
        )
    try:
        results = await run_full_etl(session)
        return {"status": "ok", "results": results}
    except Exception:
        logger.exception("ETL run failed")
        raise HTTPException(status_code=500, detail="ETL çalıştırılırken dahili hata oluştu.")


@router.post("/etl/bootstrap", summary="Pilot seed verisini PostGIS'e yükle", dependencies=[Depends(require_admin_key)])
async def bootstrap_seeds(session: AsyncSession = Depends(get_db_session)):
    if settings.use_mock_data:
        raise HTTPException(
            status_code=400,
            detail="USE_MOCK_DATA=true iken PostGIS bootstrap çalıştırılamaz.",
        )
    try:
        results = await run_seed_bootstrap(session)
        return {"status": "ok", "loaded": results}
    except Exception:
        logger.exception("Seed bootstrap failed")
        raise HTTPException(status_code=500, detail="Seed yüklenirken dahili hata oluştu.")
