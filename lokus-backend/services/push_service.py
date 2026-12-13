"""Apple Push Notification service (APNs) gönderim ve cihaz token yönetim servisi."""

from __future__ import annotations

import asyncio
import json
import logging
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal, Optional

import httpx
import jwt
from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncEngine, AsyncSession, async_sessionmaker

from config import settings
from database import SessionLocal, build_async_engine, engine, is_remote_postgres_url
from models.device_token import DeviceToken

logger = logging.getLogger(__name__)

PushEnvironment = Literal["production", "sandbox"]
APNS_PRODUCTION_HOST = "https://api.push.apple.com"
APNS_SANDBOX_HOST = "https://api.sandbox.push.apple.com"
JWT_TTL_SECONDS = 50 * 60  # Apple 60 dakikaya kadar izin verir; 50 dk'da yenile.

_file_lock = asyncio.Lock()
_db_init_lock = asyncio.Lock()
_push_engine: Optional[AsyncEngine] = None
_push_engine_url: str = ""
_push_session_factory: Optional[async_sessionmaker[AsyncSession]] = None
_initialized_table_url: str = ""
_cached_jwt: Optional[str] = None
_cached_jwt_at: float = 0.0


@dataclass
class StoredDevice:
    token: str
    environment: PushEnvironment
    app_version: Optional[str] = None
    updated_at: Optional[str] = None


def _normalize_private_key(raw_key: str) -> str:
    """Env değişkenindeki \\n kaçış karakterlerini gerçek satır sonuna çevirir."""
    return raw_key.strip().replace("\\n", "\n")


def is_apns_configured() -> bool:
    return bool(
        settings.apns_key_id.strip()
        and settings.apns_team_id.strip()
        and settings.apns_bundle_id.strip()
        and settings.apns_private_key.strip()
    )


def _get_apns_jwt() -> str:
    global _cached_jwt, _cached_jwt_at
    now = time.time()
    if _cached_jwt and (now - _cached_jwt_at) < JWT_TTL_SECONDS:
        return _cached_jwt

    private_key = _normalize_private_key(settings.apns_private_key)
    token = jwt.encode(
        {"iss": settings.apns_team_id.strip(), "iat": int(now)},
        private_key,
        algorithm="ES256",
        headers={"kid": settings.apns_key_id.strip()},
    )
    if isinstance(token, bytes):
        token = token.decode("utf-8")
    _cached_jwt = token
    _cached_jwt_at = now
    return token


# MARK: - Token Store (PostgreSQL veya JSON dosya yedeği)


def _resolve_push_database_url() -> str:
    """Push token'ları için kullanılacak Postgres URL'sini belirler (yoksa boş string)."""
    if settings.push_database_url.strip():
        return settings.push_database_url.strip()
    if not settings.use_mock_data and settings.database_url.strip():
        return settings.database_url.strip()
    if is_remote_postgres_url(settings.database_url):
        return settings.database_url.strip()
    return ""


def get_push_storage_mode() -> Literal["postgres", "json"]:
    """Aktif push token depolama motorunu döner."""
    return "postgres" if _resolve_push_database_url() else "json"


async def _get_push_session_maker() -> async_sessionmaker[AsyncSession]:
    """Push token tablosunu (yoksa otomatik oluşturarak) hazırlar ve session maker döner."""
    global _push_engine, _push_engine_url, _push_session_factory, _initialized_table_url

    target_url = _resolve_push_database_url()
    if not target_url:
        raise RuntimeError("PostgreSQL push deposu yapılandırılmamış.")

    if target_url == settings.database_url.strip():
        active_engine = engine
        active_session_factory = SessionLocal
    else:
        if _push_engine is None or _push_engine_url != target_url:
            _push_engine = build_async_engine(target_url)
            _push_engine_url = target_url
            _push_session_factory = async_sessionmaker(
                _push_engine, class_=AsyncSession, expire_on_commit=False
            )
            _initialized_table_url = ""
        active_engine = _push_engine
        assert _push_session_factory is not None
        active_session_factory = _push_session_factory

    if _initialized_table_url != target_url:
        async with _db_init_lock:
            if _initialized_table_url != target_url:
                async with active_engine.begin() as conn:
                    await conn.run_sync(
                        lambda sync_conn: DeviceToken.__table__.create(
                            bind=sync_conn, checkfirst=True
                        )
                    )
                _initialized_table_url = target_url

    return active_session_factory


def _json_store_path() -> Path:
    return Path(settings.push_token_store_path)


def _read_json_store() -> dict[str, dict]:
    path = _json_store_path()
    if not path.exists():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except Exception:
        logger.warning("Failed to read push token JSON store, starting empty")
        return {}


def _write_json_store(data: dict[str, dict]) -> None:
    path = _json_store_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


async def register_device_token(
    token: str,
    environment: PushEnvironment = "production",
    app_version: Optional[str] = None,
) -> StoredDevice:
    clean_token = token.strip().lower()
    now_dt = datetime.now(timezone.utc)
    now_iso = now_dt.isoformat()

    if get_push_storage_mode() == "json":
        async with _file_lock:
            store = _read_json_store()
            store[clean_token] = {
                "token": clean_token,
                "environment": environment,
                "app_version": app_version,
                "updated_at": now_iso,
            }
            _write_json_store(store)
        return StoredDevice(
            token=clean_token,
            environment=environment,
            app_version=app_version,
            updated_at=now_iso,
        )

    session_factory = await _get_push_session_maker()
    async with session_factory() as session:
        stmt = (
            pg_insert(DeviceToken)
            .values(
                token=clean_token,
                environment=environment,
                app_version=app_version,
                updated_at=now_dt,
            )
            .on_conflict_do_update(
                index_elements=[DeviceToken.token],
                set_={
                    "environment": environment,
                    "app_version": app_version,
                    "updated_at": now_dt,
                },
            )
        )
        await session.execute(stmt)
        await session.commit()

    return StoredDevice(
        token=clean_token,
        environment=environment,
        app_version=app_version,
        updated_at=now_iso,
    )


async def list_device_tokens(environment_filter: Optional[str] = None) -> list[StoredDevice]:
    if get_push_storage_mode() == "json":
        async with _file_lock:
            store = _read_json_store()
        devices = [
            StoredDevice(
                token=item["token"],
                environment=item.get("environment", "production"),
                app_version=item.get("app_version"),
                updated_at=item.get("updated_at"),
            )
            for item in store.values()
        ]
        if environment_filter in ("production", "sandbox"):
            devices = [d for d in devices if d.environment == environment_filter]
        return devices

    session_factory = await _get_push_session_maker()
    async with session_factory() as session:
        stmt = select(DeviceToken)
        if environment_filter in ("production", "sandbox"):
            stmt = stmt.where(DeviceToken.environment == environment_filter)
        rows = (await session.execute(stmt)).scalars().all()
        return [
            StoredDevice(
                token=row.token,
                environment=row.environment,  # type: ignore[arg-type]
                app_version=row.app_version,
                updated_at=row.updated_at.isoformat() if row.updated_at else None,
            )
            for row in rows
        ]


async def remove_device_tokens(tokens: list[str]) -> int:
    if not tokens:
        return 0
    clean_tokens = [t.strip().lower() for t in tokens]

    if get_push_storage_mode() == "json":
        async with _file_lock:
            store = _read_json_store()
            removed = 0
            for t in clean_tokens:
                if t in store:
                    del store[t]
                    removed += 1
            if removed:
                _write_json_store(store)
        return removed

    session_factory = await _get_push_session_maker()
    async with session_factory() as session:
        result = await session.execute(
            delete(DeviceToken).where(DeviceToken.token.in_(clean_tokens))
        )
        await session.commit()
        return result.rowcount or 0


# MARK: - APNs Gönderim


async def send_push_notifications(
    title: str,
    body: str,
    subtitle: Optional[str] = None,
    badge: Optional[int] = None,
    deep_link: Optional[str] = None,
    environment_filter: Optional[str] = None,
) -> dict:
    if not is_apns_configured():
        raise RuntimeError(
            "APNs yapılandırılmamış (APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID, APNS_PRIVATE_KEY gerekli)."
        )

    devices = await list_device_tokens(environment_filter=environment_filter)
    if not devices:
        return {
            "total": 0,
            "sent": 0,
            "failed": 0,
            "removed_invalid": 0,
            "errors": [],
        }

    auth_token = _get_apns_jwt()
    alert: dict[str, str] = {"title": title, "body": body}
    if subtitle:
        alert["subtitle"] = subtitle

    aps: dict = {"alert": alert, "sound": "default"}
    if badge is not None:
        aps["badge"] = badge

    payload: dict = {"aps": aps}
    if deep_link:
        payload["deep_link"] = deep_link

    headers = {
        "authorization": f"bearer {auth_token}",
        "apns-topic": settings.apns_bundle_id.strip(),
        "apns-push-type": "alert",
        "apns-priority": "10",
    }

    sent = 0
    failed = 0
    invalid_tokens: list[str] = []
    errors: list[dict[str, str]] = []

    async with httpx.AsyncClient(http2=True, timeout=15.0) as client:
        for device in devices:
            host = APNS_SANDBOX_HOST if device.environment == "sandbox" else APNS_PRODUCTION_HOST
            url = f"{host}/3/device/{device.token}"
            try:
                resp = await client.post(url, json=payload, headers=headers)
                if resp.status_code == 200:
                    sent += 1
                    continue

                failed += 1
                reason = ""
                try:
                    reason = resp.json().get("reason", "")
                except Exception:
                    reason = resp.text

                if resp.status_code == 410 or reason in ("BadDeviceToken", "Unregistered"):
                    invalid_tokens.append(device.token)
                errors.append(
                    {
                        "token_prefix": device.token[:10] + "...",
                        "status": str(resp.status_code),
                        "reason": reason,
                    }
                )
            except Exception as exc:
                failed += 1
                errors.append(
                    {
                        "token_prefix": device.token[:10] + "...",
                        "status": "exception",
                        "reason": str(exc),
                    }
                )

    removed_invalid = await remove_device_tokens(invalid_tokens)
    return {
        "total": len(devices),
        "sent": sent,
        "failed": failed,
        "removed_invalid": removed_invalid,
        "errors": errors[:10],
    }
