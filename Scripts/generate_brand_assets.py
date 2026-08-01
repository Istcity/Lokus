#!/usr/bin/env python3
"""Lokus marka görselleri — App Store (beyaz zemin) + uygulama içi (şeffaf).

Kaynak: Scripts/brand_source_lokus_logo.png (şeffaf, kelime + slogan).
"""

from __future__ import annotations

import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Lokus/Resources/Assets.xcassets")
SOURCE_PATH = os.path.join(ROOT, "Scripts/brand_source_lokus_logo.png")
LOGO_PATH = os.path.join(ASSETS, "LokusLogo.imageset/LokusLogo.png")
ICON_PATH = os.path.join(ASSETS, "AppIcon.appiconset/AppIcon-1024.png")
WIDGET_LOGO = os.path.join(ROOT, "LokusWidget/LokusLogo.png")

WHITE_BG = (255, 255, 255)


def compose_app_icon(logo: Image.Image, size: int = 1024) -> Image.Image:
    """1024² beyaz zemin — App Store / ana ekran."""
    canvas = Image.new("RGBA", (size, size), (*WHITE_BG, 255))
    target_w = int(size * 0.78)
    scale = target_w / logo.width
    target_h = int(logo.height * scale)
    scaled = logo.resize((target_w, target_h), Image.Resampling.LANCZOS)
    x = (size - target_w) // 2
    y = (size - target_h) // 2 - int(size * 0.01)
    canvas.paste(scaled, (x, y), scaled)
    return canvas.convert("RGB")


def main() -> None:
    source_path = SOURCE_PATH if os.path.exists(SOURCE_PATH) else LOGO_PATH
    if not os.path.exists(source_path):
        raise SystemExit(f"Logo bulunamadı: {source_path}")

    logo = Image.open(source_path).convert("RGBA")
    logo.save(LOGO_PATH, optimize=True)
    print(f"Güncellendi (şeffaf uygulama logosu): {LOGO_PATH}")

    if os.path.isdir(os.path.dirname(WIDGET_LOGO)):
        logo.save(WIDGET_LOGO, optimize=True)
        print(f"Güncellendi (widget): {WIDGET_LOGO}")

    app_icon = compose_app_icon(logo)
    app_icon.save(ICON_PATH, optimize=True)
    print(f"Güncellendi (beyaz zemin 1024²): {ICON_PATH}")


if __name__ == "__main__":
    main()
