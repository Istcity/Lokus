"""İklim aggregate — MGM stub + Open-Meteo."""

from fastapi import APIRouter, Query

router = APIRouter(prefix="/api/climate", tags=["climate"])


@router.get("")
async def climate_aggregate(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
) -> dict:
    """MGM istasyon aggregate hedefi — şimdilik Open-Meteo referans stub."""
    return {
        "lat": lat,
        "lng": lng,
        "source": "open_meteo_stub",
        "mgm_status": "pending_aggregate",
        "note": "MGM istasyon verisi backend aggregate ile eklenecek.",
    }
