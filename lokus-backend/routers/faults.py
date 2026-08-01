"""MTA/AFAD fay hatları — JSON sync."""

import json
from pathlib import Path
from typing import Optional

from fastapi import APIRouter, Query

router = APIRouter(prefix="/api/faults", tags=["faults"])

_SEED = Path(__file__).resolve().parents[1] / "data" / "seeds" / "fault_lines.json"


@router.get("")
async def list_faults(bbox: Optional[str] = Query(None, description="minLon,minLat,maxLon,maxLat")) -> dict:
    """Türkiye fay hatları — bundle/seed JSON."""
    if _SEED.exists():
        data = json.loads(_SEED.read_text(encoding="utf-8"))
        return {"source": "MTA/AFAD açık veri (seed)", "count": len(data.get("features", data if isinstance(data, list) else [])), "data": data}
    return {"source": "MTA/AFAD", "count": 0, "data": [], "note": "Seed dosyası yüklenmedi."}
