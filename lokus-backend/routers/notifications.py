"""Cihaz push token kaydı, APNs bildirim gönderimi ve basit admin web paneli."""

from __future__ import annotations

import logging
import re
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import HTMLResponse
from pydantic import BaseModel, Field, field_validator

from routers.admin import require_admin_key
from services.push_service import (
    get_push_storage_mode,
    is_apns_configured,
    list_device_tokens,
    register_device_token,
    send_push_notifications,
)

logger = logging.getLogger(__name__)
router = APIRouter(tags=["notifications"])

_HEX_TOKEN_RE = re.compile(r"^[0-9a-fA-F]{32,200}$")


class DeviceRegisterRequest(BaseModel):
    token: str = Field(..., min_length=32, max_length=200)
    environment: Literal["production", "sandbox"] = "production"
    app_version: Optional[str] = Field(default=None, max_length=32)

    @field_validator("token")
    @classmethod
    def validate_hex_token(cls, value: str) -> str:
        clean = value.strip()
        if not _HEX_TOKEN_RE.match(clean):
            raise ValueError("Geçersiz APNs cihaz token formatı (hex bekleniyor).")
        return clean.lower()


class PushSendRequest(BaseModel):
    title: str = Field(..., min_length=1, max_length=120)
    body: str = Field(..., min_length=1, max_length=500)
    subtitle: Optional[str] = Field(default=None, max_length=120)
    badge: Optional[int] = Field(default=None, ge=0, le=9999)
    deep_link: Optional[str] = Field(default=None, max_length=300)
    environment: Literal["all", "production", "sandbox"] = "all"


@router.post("/devices/register", summary="iOS cihaz APNs token'ını kaydet")
async def register_device(payload: DeviceRegisterRequest) -> dict:
    device = await register_device_token(
        token=payload.token,
        environment=payload.environment,
        app_version=payload.app_version,
    )
    return {
        "status": "ok",
        "environment": device.environment,
        "updated_at": device.updated_at,
    }


@router.get(
    "/admin/notifications/stats",
    summary="Kayıtlı cihaz istatistikleri",
    dependencies=[Depends(require_admin_key)],
)
async def notification_stats() -> dict:
    devices = await list_device_tokens()
    prod = sum(1 for d in devices if d.environment == "production")
    sandbox = sum(1 for d in devices if d.environment == "sandbox")
    return {
        "total": len(devices),
        "production": prod,
        "sandbox": sandbox,
        "apns_configured": is_apns_configured(),
        "storage": get_push_storage_mode(),
    }


@router.post(
    "/admin/notifications/send",
    summary="Kayıtlı cihazlara anlık APNs bildirimi gönder",
    dependencies=[Depends(require_admin_key)],
)
async def send_notification(payload: PushSendRequest) -> dict:
    if not is_apns_configured():
        raise HTTPException(
            status_code=503,
            detail="APNs yapılandırılmamış. APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID ve APNS_PRIVATE_KEY ayarlayın.",
        )
    env_filter = None if payload.environment == "all" else payload.environment
    try:
        result = await send_push_notifications(
            title=payload.title.strip(),
            body=payload.body.strip(),
            subtitle=payload.subtitle.strip() if payload.subtitle else None,
            badge=payload.badge,
            deep_link=payload.deep_link.strip() if payload.deep_link else None,
            environment_filter=env_filter,
        )
        return {"status": "ok", **result}
    except Exception:
        logger.exception("Push notification send failed")
        raise HTTPException(status_code=500, detail="Bildirim gönderilirken hata oluştu.")


_PANEL_HTML = """<!doctype html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Lokus — Bildirim Gönderim Paneli</title>
  <style>
    :root { color-scheme: light dark; --bg: #0f172a; --card: #1e293b; --text: #f8fafc; --muted: #94a3b8; --border: #334155; --accent: #3b82f6; --accent-hover: #2563eb; --ok: #10b981; --err: #ef4444; }
    @media (prefers-color-scheme: light) {
      :root { --bg: #f1f5f9; --card: #ffffff; --text: #0f172a; --muted: #64748b; --border: #cbd5e1; }
    }
    * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
    body { margin: 0; background: var(--bg); color: var(--text); padding: 24px 16px; display: flex; justify-content: center; }
    .wrap { width: 100%; max-width: 560px; }
    .card { background: var(--card); border: 1px solid var(--border); border-radius: 14px; padding: 24px; box-shadow: 0 10px 30px rgba(0,0,0,0.12); }
    h1 { margin: 0 0 6px; font-size: 20px; }
    .sub { margin: 0 0 20px; color: var(--muted); font-size: 13px; }
    .stats { display: flex; gap: 10px; margin-bottom: 18px; flex-wrap: wrap; }
    .pill { background: rgba(59,130,246,0.12); border: 1px solid rgba(59,130,246,0.3); padding: 6px 10px; border-radius: 999px; font-size: 12px; }
    label { display: block; font-size: 13px; font-weight: 600; margin: 12px 0 6px; }
    input, textarea, select { width: 100%; padding: 10px 12px; border-radius: 8px; border: 1px solid var(--border); background: transparent; color: var(--text); font-size: 14px; }
    textarea { min-height: 92px; resize: vertical; }
    .row { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
    button { margin-top: 18px; width: 100%; padding: 12px; border: 0; border-radius: 10px; background: var(--accent); color: #fff; font-size: 15px; font-weight: 600; cursor: pointer; }
    button:hover { background: var(--accent-hover); }
    button:disabled { opacity: 0.6; cursor: not-allowed; }
    .secondary { margin-top: 8px; background: transparent; border: 1px solid var(--border); color: var(--text); font-size: 13px; padding: 8px; }
    .secondary:hover { background: rgba(148,163,184,0.12); }
    .status { margin-top: 16px; padding: 12px; border-radius: 8px; font-size: 13px; display: none; white-space: pre-wrap; }
    .status.ok { display: block; background: rgba(16,185,129,0.12); border: 1px solid rgba(16,185,129,0.4); }
    .status.err { display: block; background: rgba(239,68,68,0.12); border: 1px solid rgba(239,68,68,0.4); }
  </style>
</head>
<body>
  <div class="wrap">
    <div class="card">
      <h1>Lokus Bildirim Paneli</h1>
      <p class="sub">Kayıtlı iOS cihazlara APNs üzerinden anlık bildirim gönderin.</p>

      <div class="stats" id="statsBar">
        <span class="pill" id="statTotal">Cihaz: —</span>
        <span class="pill" id="statProd">Prod: —</span>
        <span class="pill" id="statSandbox">Sandbox: —</span>
        <span class="pill" id="statApns">APNs: —</span>
        <span class="pill" id="statStorage">Depo: —</span>
      </div>

      <label for="adminKey">Admin Anahtarı (X-Admin-Key)</label>
      <input id="adminKey" type="password" placeholder="ADMIN_API_KEY" autocomplete="current-password" />
      <div class="row">
        <button type="button" class="secondary" id="refreshBtn">Cihaz Sayısını Yenile</button>
        <button type="button" class="secondary" id="forgetKeyBtn">Anahtarı Unut</button>
      </div>

      <form id="pushForm">
        <label for="title">Başlık *</label>
        <input id="title" type="text" maxlength="120" required placeholder="Örn: Kadıköy fiyat verileri güncellendi" />

        <label for="subtitle">Alt Başlık (Opsiyonel)</label>
        <input id="subtitle" type="text" maxlength="120" placeholder="Örn: Lokus Emlak Radarı" />

        <label for="body">Mesaj *</label>
        <textarea id="body" maxlength="500" required placeholder="Bildirim metnini yazın..."></textarea>

        <div class="row">
          <div>
            <label for="env">Hedef Ortam</label>
            <select id="env">
              <option value="all">Tümü</option>
              <option value="production">Production (App Store / TestFlight)</option>
              <option value="sandbox">Sandbox (Xcode Debug)</option>
            </select>
          </div>
          <div>
            <label for="deepLink">Deep Link (Opsiyonel)</label>
            <input id="deepLink" type="text" maxlength="300" placeholder="lokus://explore" />
          </div>
        </div>

        <button type="submit" id="sendBtn">Bildirim Gönder</button>
      </form>

      <div id="statusBox" class="status"></div>
    </div>
  </div>

  <script>
    const keyInput = document.getElementById("adminKey");
    const statusBox = document.getElementById("statusBox");
    const sendBtn = document.getElementById("sendBtn");
    const STORAGE_KEY = "lokus_admin_key";
    const savedKey = localStorage.getItem(STORAGE_KEY) || sessionStorage.getItem(STORAGE_KEY) || "";
    if (savedKey) {
      keyInput.value = savedKey;
      localStorage.setItem(STORAGE_KEY, savedKey);
    }

    function showStatus(msg, ok) {
      statusBox.textContent = msg;
      statusBox.className = "status " + (ok ? "ok" : "err");
    }

    async function loadStats() {
      const key = keyInput.value.trim();
      if (!key) return;
      localStorage.setItem(STORAGE_KEY, key);
      try {
        const res = await fetch("/admin/notifications/stats", { headers: { "X-Admin-Key": key } });
        const data = await res.json();
        if (!res.ok) {
          showStatus("İstatistik alınamadı: " + (data.detail || res.status), false);
          return;
        }
        document.getElementById("statTotal").textContent = "Cihaz: " + data.total;
        document.getElementById("statProd").textContent = "Prod: " + data.production;
        document.getElementById("statSandbox").textContent = "Sandbox: " + data.sandbox;
        document.getElementById("statApns").textContent = "APNs: " + (data.apns_configured ? "Hazır" : "Eksik");
        document.getElementById("statStorage").textContent = "Depo: " + (data.storage === "postgres" ? "PostgreSQL" : "JSON (geçici)");
      } catch (e) {
        showStatus("Bağlantı hatası: " + e.message, false);
      }
    }

    document.getElementById("refreshBtn").addEventListener("click", loadStats);
    document.getElementById("forgetKeyBtn").addEventListener("click", () => {
      localStorage.removeItem(STORAGE_KEY);
      sessionStorage.removeItem(STORAGE_KEY);
      keyInput.value = "";
      showStatus("Kayıtlı anahtar bu tarayıcıdan temizlendi.", true);
    });
    if (savedKey) loadStats();

    document.getElementById("pushForm").addEventListener("submit", async (e) => {
      e.preventDefault();
      const key = keyInput.value.trim();
      if (!key) { showStatus("Lütfen Admin Anahtarını girin.", false); return; }
      localStorage.setItem(STORAGE_KEY, key);

      sendBtn.disabled = true;
      sendBtn.textContent = "Gönderiliyor...";
      try {
        const payload = {
          title: document.getElementById("title").value.trim(),
          subtitle: document.getElementById("subtitle").value.trim() || null,
          body: document.getElementById("body").value.trim(),
          environment: document.getElementById("env").value,
          deep_link: document.getElementById("deepLink").value.trim() || null
        };
        const res = await fetch("/admin/notifications/send", {
          method: "POST",
          headers: { "Content-Type": "application/json", "X-Admin-Key": key },
          body: JSON.stringify(payload)
        });
        const data = await res.json();
        if (!res.ok) {
          showStatus("Hata (" + res.status + "): " + (data.detail || JSON.stringify(data)), false);
        } else {
          showStatus(
            "Gönderim tamamlandı — Toplam: " + data.total +
            ", Başarılı: " + data.sent +
            ", Hatalı: " + data.failed +
            ", Temizlenen geçersiz token: " + data.removed_invalid +
            (data.errors && data.errors.length ? "\\nDetay: " + JSON.stringify(data.errors) : ""),
            data.failed === 0
          );
          loadStats();
        }
      } catch (err) {
        showStatus("İstek hatası: " + err.message, false);
      } finally {
        sendBtn.disabled = false;
        sendBtn.textContent = "Bildirim Gönder";
      }
    });
  </script>
</body>
</html>
"""


@router.get("/admin/push", response_class=HTMLResponse, include_in_schema=False)
async def push_admin_panel() -> HTMLResponse:
    return HTMLResponse(content=_PANEL_HTML)
