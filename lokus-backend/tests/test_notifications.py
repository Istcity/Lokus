"""Cihaz token kaydı, APNs push gönderimi ve admin panel testleri."""

from __future__ import annotations

from unittest.mock import AsyncMock, MagicMock, patch

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi.testclient import TestClient

from config import settings
from database import is_remote_postgres_url, normalize_async_database_url
from main import app
from services import push_service


def _generate_test_p8_pem() -> str:
    key = ec.generate_private_key(ec.SECP256R1())
    pem = key.private_bytes(
        encoding=serialization.Encoding.PEM,
        format=serialization.PrivateFormat.PKCS8,
        encryption_algorithm=serialization.NoEncryption(),
    )
    return pem.decode("utf-8")


def test_register_device_and_stats(tmp_path, monkeypatch):
    store_file = tmp_path / "device_tokens.json"
    monkeypatch.setattr(settings, "use_mock_data", True)
    monkeypatch.setattr(settings, "database_url", "postgresql+asyncpg://lokus:lokus@localhost:5432/lokus_geo")
    monkeypatch.setattr(settings, "push_database_url", "")
    monkeypatch.setattr(settings, "push_token_store_path", str(store_file))
    monkeypatch.setattr(settings, "admin_api_key", "secret-admin-key")

    client = TestClient(app)

    # Geçersiz token reddedilmeli
    bad_resp = client.post("/devices/register", json={"token": "not-hex-token"})
    assert bad_resp.status_code == 422

    # Geçerli token kaydı
    token_prod = "a" * 64
    token_sandbox = "b" * 64
    r1 = client.post(
        "/devices/register",
        json={"token": token_prod.upper(), "environment": "production", "app_version": "1.2.0"},
    )
    assert r1.status_code == 200
    assert r1.json()["status"] == "ok"

    r2 = client.post(
        "/devices/register",
        json={"token": token_sandbox, "environment": "sandbox", "app_version": "1.2.0"},
    )
    assert r2.status_code == 200

    # Yetkisiz stats isteği reddedilmeli
    unauth = client.get("/admin/notifications/stats")
    assert unauth.status_code == 401

    # Yetkili stats isteği
    stats = client.get("/admin/notifications/stats", headers={"X-Admin-Key": "secret-admin-key"})
    assert stats.status_code == 200
    data = stats.json()
    assert data["total"] == 2
    assert data["production"] == 1
    assert data["sandbox"] == 1
    assert data["storage"] == "json"


def test_send_push_cleans_invalid_tokens(tmp_path, monkeypatch):
    store_file = tmp_path / "device_tokens.json"
    monkeypatch.setattr(settings, "use_mock_data", True)
    monkeypatch.setattr(settings, "database_url", "postgresql+asyncpg://lokus:lokus@localhost:5432/lokus_geo")
    monkeypatch.setattr(settings, "push_database_url", "")
    monkeypatch.setattr(settings, "push_token_store_path", str(store_file))
    monkeypatch.setattr(settings, "admin_api_key", "secret-admin-key")
    monkeypatch.setattr(settings, "apns_key_id", "KEY1234567")
    monkeypatch.setattr(settings, "apns_team_id", "TEAM123456")
    monkeypatch.setattr(settings, "apns_bundle_id", "com.sinannergiz.lokus")
    monkeypatch.setattr(settings, "apns_private_key", _generate_test_p8_pem())
    monkeypatch.setattr(push_service, "_cached_jwt", None)

    client = TestClient(app)
    valid_token = "c" * 64
    stale_token = "d" * 64
    client.post("/devices/register", json={"token": valid_token, "environment": "production"})
    client.post("/devices/register", json={"token": stale_token, "environment": "sandbox"})

    ok_resp = MagicMock(status_code=200, text="")
    gone_resp = MagicMock(status_code=410, text='{"reason":"Unregistered"}')
    gone_resp.json.return_value = {"reason": "Unregistered"}

    mock_client = AsyncMock()
    mock_client.post = AsyncMock(side_effect=[ok_resp, gone_resp])
    mock_client.__aenter__ = AsyncMock(return_value=mock_client)
    mock_client.__aexit__ = AsyncMock(return_value=False)

    with patch("services.push_service.httpx.AsyncClient", return_value=mock_client):
        resp = client.post(
            "/admin/notifications/send",
            headers={"X-Admin-Key": "secret-admin-key"},
            json={"title": "Test Başlık", "body": "Test Mesaj", "environment": "all"},
        )

    assert resp.status_code == 200
    body = resp.json()
    assert body["total"] == 2
    assert body["sent"] == 1
    assert body["failed"] == 1
    assert body["removed_invalid"] == 1

    # Geçersiz token silinmiş olmalı
    stats = client.get("/admin/notifications/stats", headers={"X-Admin-Key": "secret-admin-key"})
    assert stats.json()["total"] == 1


def test_admin_push_panel_html():
    client = TestClient(app)
    resp = client.get("/admin/push")
    assert resp.status_code == 200
    assert "Lokus Bildirim Paneli" in resp.text
    assert "statStorage" in resp.text


def test_database_url_normalization_and_push_storage_mode(monkeypatch):
    neon_url = "postgresql://user:pass@ep-cool-sky-1234.eu-central-1.aws.neon.tech/neondb?sslmode=require&channel_binding=require"
    clean, connect_args = normalize_async_database_url(neon_url)
    assert clean == "postgresql+asyncpg://user:pass@ep-cool-sky-1234.eu-central-1.aws.neon.tech/neondb"
    assert connect_args == {"ssl": True}
    assert is_remote_postgres_url(neon_url) is True

    render_url = "postgres://u:p@dpg-abc-a.frankfurt-postgres.render.com/lokus"
    clean_r, args_r = normalize_async_database_url(render_url)
    assert clean_r == "postgresql+asyncpg://u:p@dpg-abc-a.frankfurt-postgres.render.com/lokus"
    assert args_r == {}
    assert is_remote_postgres_url(render_url) is True

    local_url = "postgresql+asyncpg://lokus:lokus@localhost:5432/lokus_geo"
    assert is_remote_postgres_url(local_url) is False

    monkeypatch.setattr(settings, "use_mock_data", True)
    monkeypatch.setattr(settings, "database_url", local_url)
    monkeypatch.setattr(settings, "push_database_url", "")
    assert push_service.get_push_storage_mode() == "json"

    # USE_MOCK_DATA=true iken uzak Postgres URL verilirse otomatik Postgres seçilmeli
    monkeypatch.setattr(settings, "database_url", neon_url)
    assert push_service.get_push_storage_mode() == "postgres"

    # PUSH_DATABASE_URL açıkça verilirse öncelikli olmalı
    monkeypatch.setattr(settings, "database_url", local_url)
    monkeypatch.setattr(settings, "push_database_url", render_url)
    assert push_service.get_push_storage_mode() == "postgres"
