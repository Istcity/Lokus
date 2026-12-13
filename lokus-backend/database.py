"""PostGIS / PostgreSQL veritabanı bağlantısı."""

from __future__ import annotations

from collections.abc import AsyncGenerator
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.orm import DeclarativeBase

from config import settings


class Base(DeclarativeBase):
    pass


def normalize_async_database_url(raw_url: str) -> tuple[str, dict]:
    """Neon/Supabase/Render Postgres URL'lerini SQLAlchemy asyncpg formatına çevirir.

    - ``postgres://`` ve ``postgresql://`` öneklerini ``postgresql+asyncpg://`` yapar.
    - ``asyncpg``'nin kabul etmediği ``sslmode`` ve ``channel_binding`` sorgu
      parametrelerini temizleyip ``connect_args={"ssl": True}`` olarak döner.
    """
    url = raw_url.strip()
    if url.startswith("postgres://"):
        url = "postgresql+asyncpg://" + url[len("postgres://") :]
    elif url.startswith("postgresql://"):
        url = "postgresql+asyncpg://" + url[len("postgresql://") :]

    parts = urlsplit(url)
    query_items = parse_qsl(parts.query, keep_blank_values=True)
    connect_args: dict = {}
    filtered_query: list[tuple[str, str]] = []

    for key, value in query_items:
        lower_key = key.lower()
        if lower_key == "sslmode":
            if value.lower() != "disable":
                connect_args["ssl"] = True
            continue
        if lower_key == "channel_binding":
            continue
        filtered_query.append((key, value))

    clean_url = urlunsplit(
        (parts.scheme, parts.netloc, parts.path, urlencode(filtered_query), parts.fragment)
    )
    return clean_url, connect_args


def is_remote_postgres_url(raw_url: str) -> bool:
    """URL'nin yerel geliştirme varsayılanı dışında gerçek bir Postgres adresi olup olmadığını kontrol eder."""
    url = raw_url.strip()
    if not url:
        return False
    parts = urlsplit(url)
    if parts.scheme not in ("postgres", "postgresql", "postgresql+asyncpg"):
        return False
    host = (parts.hostname or "").lower()
    return bool(host) and host not in ("localhost", "127.0.0.1", "::1")


def build_async_engine(raw_url: str) -> AsyncEngine:
    clean_url, connect_args = normalize_async_database_url(raw_url)
    return create_async_engine(
        clean_url,
        echo=False,
        pool_pre_ping=True,
        connect_args=connect_args,
    )


engine = build_async_engine(settings.database_url)
SessionLocal = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    async with SessionLocal() as session:
        yield session
