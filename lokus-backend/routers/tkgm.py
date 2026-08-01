"""TKGM parsel proxy — resmi sorguya yönlendirme."""

from fastapi import APIRouter, Query

router = APIRouter(prefix="/api/tkgm", tags=["tkgm"])


@router.get("/parcel")
async def parcel_lookup(
    lat: float = Query(..., ge=-90, le=90),
    lng: float = Query(..., ge=-180, le=180),
) -> dict:
    """TKGM parsel sorgusu — production'da WMS/WFS proxy ile doldurulur."""
    return {
        "status": "stub",
        "lat": lat,
        "lng": lng,
        "message": "TKGM proxy — pilot aşamasında mock yanıt.",
        "official_url": "https://parselsorgu.tkgm.gov.tr/",
    }
