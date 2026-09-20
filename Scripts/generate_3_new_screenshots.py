#!/usr/bin/env python3
"""
Lokus App Store Preview Screenshots Generator - Dark & Light Theme Matched Edition
Uses the exact Light UI screenshot for Light Theme and Dark UI screenshot for Dark Theme.
"""

import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

# Paths
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_DIR = os.path.join(ROOT, "docs/AppStoreScreenshots_New3")
ARTIFACT_DIR = "/Users/sinan/.gemini/antigravity/brain/fe59f43b-6ec8-4051-b535-54460fa43865"
SCRATCH_DIR = os.path.join(ARTIFACT_DIR, "scratch")

os.makedirs(OUTPUT_DIR, exist_ok=True)
os.makedirs(SCRATCH_DIR, exist_ok=True)

USER_UPLOADED_DIR = os.path.join(ARTIFACT_DIR, ".user_uploaded")

# Screenshot Files
IMG_RISK_LIGHT = os.path.join(USER_UPLOADED_DIR, "media_1787203599195.jpg") # Bahçekapı Mh. (Light UI)
IMG_RISK_DARK  = os.path.join(USER_UPLOADED_DIR, "media_1787240922111.png") # Bahçekapı Mh. (Dark UI)
IMG_GOLGE      = os.path.join(USER_UPLOADED_DIR, "media_1787240921959.jpg") # Çatalca - Gölge & Işık
IMG_PARSEL     = os.path.join(USER_UPLOADED_DIR, "media_1787240921955.jpg") # Kamiloba - TKGM Parsel

LOGO_PATH = os.path.join(ROOT, "Lokus/Resources/Assets.xcassets/LokusLogo.imageset/LokusLogo.png")
APP_ICON_PATH = os.path.join(ROOT, "Lokus/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

WIDTH = 1290
HEIGHT = 2796

# Fonts
FONT_HELVETICA_BOLD = "/System/Library/Fonts/Helvetica.ttc"
FONT_HELVETICA = "/System/Library/Fonts/Helvetica.ttc"
FONT_ARIAL_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_ARIAL = "/System/Library/Fonts/Supplemental/Arial.ttf"

def get_font(size, bold=False):
    font_path = FONT_HELVETICA_BOLD if bold else FONT_HELVETICA
    try:
        index = 1 if bold else 0
        return ImageFont.truetype(font_path, size=size, index=index)
    except Exception:
        try:
            path = FONT_ARIAL_BOLD if bold else FONT_ARIAL
            return ImageFont.truetype(path, size=size)
        except Exception:
            return ImageFont.load_default()

def draw_soft_background(width, height, is_dark=False):
    if is_dark:
        top_color = (15, 23, 42)    # #0F172A
        bot_color = (9, 13, 22)     # #090D16
    else:
        top_color = (250, 251, 253) # #FAFBFD
        bot_color = (241, 245, 249) # #F1F5F9
        
    base = Image.new("RGBA", (width, height), top_color)
    draw = ImageDraw.Draw(base)
    
    tr, tg, tb = top_color
    br, bg, bb = bot_color
    
    for y in range(height):
        ratio = y / height
        r = int(tr + (br - tr) * ratio)
        g = int(tg + (bg - tg) * ratio)
        b = int(tb + (bb - tb) * ratio)
        draw.line([(0, y), (width, y)], fill=(r, g, b, 255))
        
    return base

def create_minimal_phone(screen_img, target_width=860, is_dark=False):
    orig_w, orig_h = screen_img.size
    aspect = orig_h / orig_w
    target_height = int(target_width * aspect)
    
    resized_screen = screen_img.resize((target_width, target_height), Image.Resampling.LANCZOS).convert("RGBA")
    
    corner_radius = 54
    border = 14
    bezel_top = 22
    bezel_bot = 22
    bezel_side = 14
    
    fw = target_width + (bezel_side * 2) + (border * 2)
    fh = target_height + bezel_top + bezel_bot + (border * 2)
    
    phone = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(phone)
    
    frame_bg = (30, 41, 59, 255) if is_dark else (255, 255, 255, 255)
    frame_outline = (51, 65, 85, 255) if is_dark else (226, 232, 240, 255)
    
    draw.rounded_rectangle([0, 0, fw, fh], radius=corner_radius + 6, fill=frame_bg, outline=frame_outline, width=border)
    draw.rounded_rectangle([border, border, fw - border, fh - border], radius=corner_radius, fill=(0, 0, 0, 255))
    
    mask = Image.new("L", (target_width, target_height), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle([0, 0, target_width, target_height], radius=corner_radius - 10, fill=255)
    
    sx = border + bezel_side
    sy = border + bezel_top
    phone.paste(resized_screen, (sx, sy), mask)
    
    # Dynamic Island
    di_w = 200
    di_h = 40
    di_x = (fw - di_w) // 2
    di_y = border + bezel_top + 12
    draw.rounded_rectangle([di_x, di_y, di_x + di_w, di_y + di_h], radius=20, fill=(0, 0, 0, 255))
    
    return phone

def add_soft_shadow(image, blur=35, offset_y=20, is_dark=False):
    w, h = image.size
    pad = blur * 3
    sw = w + pad * 2
    sh = h + pad * 2
    
    canvas = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    alpha = image.split()[3]
    
    shadow_color = (0, 0, 0, 140) if is_dark else (15, 23, 42, 45)
    shadow_mask = Image.new("RGBA", (w, h), shadow_color)
    shadow_mask.putalpha(alpha)
    
    canvas.paste(shadow_mask, (pad, pad + offset_y))
    canvas = canvas.filter(ImageFilter.GaussianBlur(blur))
    
    final = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    final.paste(canvas, (0, 0))
    final.paste(image, (pad, pad), image)
    return final, pad

def create_brand_header_badge(slogan_text="GAYRİMENKUL KONUM RADARI", is_dark=False, is_hero=False):
    font = get_font(26, bold=True)
    icon_size = 44 if is_hero else 36
    padding_x = 36
    padding_y = 16
    
    dummy = Image.new("RGBA", (1, 1))
    d_draw = ImageDraw.Draw(dummy)
    bbox = d_draw.textbbox((0, 0), slogan_text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    
    bw = icon_size + 16 + tw + padding_x * 2
    bh = max(icon_size, th) + padding_y * 2
    
    badge = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(badge)
    
    if is_dark:
        bg_color = (30, 41, 59, 230)
        border_color = (232, 72, 85, 220)
        text_color = (255, 255, 255, 255)
    else:
        bg_color = (255, 255, 255, 240)
        border_color = (232, 72, 85, 200)
        text_color = (15, 23, 42, 255)
        
    draw.rounded_rectangle([0, 0, bw, bh], radius=bh // 2, fill=bg_color, outline=border_color, width=2)
    
    if os.path.exists(APP_ICON_PATH):
        try:
            icon_img = Image.open(APP_ICON_PATH).convert("RGBA")
            icon_scaled = icon_img.resize((icon_size, icon_size), Image.Resampling.LANCZOS)
            
            icon_mask = Image.new("L", (icon_size, icon_size), 0)
            im_draw = ImageDraw.Draw(icon_mask)
            im_draw.rounded_rectangle([0, 0, icon_size, icon_size], radius=int(icon_size * 0.22), fill=255)
            
            icon_y = (bh - icon_size) // 2
            badge.paste(icon_scaled, (padding_x, icon_y), icon_mask)
        except Exception:
            pass
            
    text_x = padding_x + icon_size + 14
    text_y = (bh - th) // 2 - 2
    draw.text((text_x, text_y), slogan_text, font=font, fill=text_color)
    
    return badge

def draw_header_clean(base_img, headline, subheadline, slogan_tag="GAYRİMENKUL KONUM RADARI", show_hero_logo=False, is_dark=False):
    draw = ImageDraw.Draw(base_img)
    current_y = 110
    
    if show_hero_logo and os.path.exists(LOGO_PATH):
        try:
            logo_img = Image.open(LOGO_PATH).convert("RGBA")
            lw, lh = logo_img.size
            target_h = 120
            target_w = int(lw * (target_h / lh))
            logo_scaled = logo_img.resize((target_w, target_h), Image.Resampling.LANCZOS)
            
            lx = (WIDTH - target_w) // 2
            base_img.paste(logo_scaled, (lx, current_y), logo_scaled)
            current_y += target_h + 30
        except Exception:
            pass

    badge = create_brand_header_badge(slogan_tag, is_dark=is_dark, is_hero=show_hero_logo)
    bw, bh = badge.size
    bx = (WIDTH - bw) // 2
    base_img.paste(badge, (bx, current_y), badge)
    current_y += bh + 45
        
    head_font = get_font(64, bold=True)
    text_color = (255, 255, 255, 255) if is_dark else (15, 23, 42, 255)
    
    words = headline.split()
    lines = []
    curr = ""
    for w in words:
        test = f"{curr} {w}".strip()
        bbox = draw.textbbox((0, 0), test, font=head_font)
        if bbox[2] - bbox[0] < WIDTH - 140:
            curr = test
        else:
            lines.append(curr)
            curr = w
    if curr:
        lines.append(curr)
        
    for l in lines:
        bbox = draw.textbbox((0, 0), l, font=head_font)
        lw = bbox[2] - bbox[0]
        lx = (WIDTH - lw) // 2
        draw.text((lx, current_y), l, font=head_font, fill=text_color)
        current_y += 82
        
    current_y += 10
    
    sub_font = get_font(32, bold=False)
    sub_color = (148, 163, 184, 255) if is_dark else (100, 116, 139, 255)
    
    words_sub = subheadline.split()
    sub_lines = []
    curr_s = ""
    for w in words_sub:
        test_s = f"{curr_s} {w}".strip()
        bbox = draw.textbbox((0, 0), test_s, font=sub_font)
        if bbox[2] - bbox[0] < WIDTH - 180:
            curr_s = test_s
        else:
            sub_lines.append(curr_s)
            curr_s = w
    if curr_s:
        sub_lines.append(curr_s)
        
    for s in sub_lines:
        bbox = draw.textbbox((0, 0), s, font=sub_font)
        sw = bbox[2] - bbox[0]
        sx = (WIDTH - sw) // 2
        draw.text((sx, current_y), s, font=sub_font, fill=sub_color)
        current_y += 46
        
    return current_y

def main():
    print("Generating Light & Dark Theme Matched Screenshots...")
    
    # -------------------------------------------------------------
    # LIGHT THEME
    # -------------------------------------------------------------
    print("\n--- Generating Light Theme Set ---")
    sc1_light = draw_soft_background(WIDTH, HEIGHT, is_dark=False)
    y1_light = draw_header_clean(
        sc1_light,
        headline="Noktasal Risk & Deprem Analizi",
        subheadline="Fay hattı etkin mesafesi, imar statusu ve m² fiyat tahmini.",
        slogan_tag="LOKUS · NOKTASAL RİSK ANALİZİ",
        show_hero_logo=True,
        is_dark=False
    )
    if os.path.exists(IMG_RISK_LIGHT):
        screen1 = Image.open(IMG_RISK_LIGHT)
        phone1 = create_minimal_phone(screen1, target_width=860, is_dark=False)
        shadow1, _ = add_soft_shadow(phone1, blur=35, is_dark=False)
        sc1_light.paste(shadow1, ((WIDTH - shadow1.width) // 2, y1_light + 35), shadow1)
    out1_light = os.path.join(OUTPUT_DIR, "01_AppStore_Noktasal_Risk_Analizi_Light.png")
    sc1_light.convert("RGB").save(out1_light, quality=95)
    sc1_light.convert("RGB").save(os.path.join(SCRATCH_DIR, "01_AppStore_Noktasal_Risk_Analizi_Light.png"))
    print(f"Saved: {out1_light}")

    sc2_light = draw_soft_background(WIDTH, HEIGHT, is_dark=False)
    y2_light = draw_header_clean(
        sc2_light,
        headline="Gölge & Işık Simülasyonu",
        subheadline="Yaz/Kış güneş açısı, cephe yönü ve yer şekilleri analizi.",
        slogan_tag="LOKUS · GÖLGE & GÜNEŞ SİMÜLASYONU",
        show_hero_logo=False,
        is_dark=False
    )
    if os.path.exists(IMG_GOLGE):
        screen2 = Image.open(IMG_GOLGE)
        phone2 = create_minimal_phone(screen2, target_width=860, is_dark=False)
        shadow2, _ = add_soft_shadow(phone2, blur=35, is_dark=False)
        sc2_light.paste(shadow2, ((WIDTH - shadow2.width) // 2, y2_light + 35), shadow2)
    out2_light = os.path.join(OUTPUT_DIR, "02_AppStore_Golge_Isik_Simulasyonu_Light.png")
    sc2_light.convert("RGB").save(out2_light, quality=95)
    sc2_light.convert("RGB").save(os.path.join(SCRATCH_DIR, "02_AppStore_Golge_Isik_Simulasyonu_Light.png"))
    print(f"Saved: {out2_light}")

    sc3_light = draw_soft_background(WIDTH, HEIGHT, is_dark=False)
    y3_light = draw_header_clean(
        sc3_light,
        headline="Resmi TKGM Parsel Sorgusu",
        subheadline="Ada/Parsel konumu, imar KAKS ve güvenilir m² fiyat tahmini.",
        slogan_tag="LOKUS · TKGM PARSEL & İMAR",
        show_hero_logo=False,
        is_dark=False
    )
    if os.path.exists(IMG_PARSEL):
        screen3 = Image.open(IMG_PARSEL)
        phone3 = create_minimal_phone(screen3, target_width=860, is_dark=False)
        shadow3, _ = add_soft_shadow(phone3, blur=35, is_dark=False)
        sc3_light.paste(shadow3, ((WIDTH - shadow3.width) // 2, y3_light + 35), shadow3)
    out3_light = os.path.join(OUTPUT_DIR, "03_AppStore_Resmi_TKGM_Parsel_Light.png")
    sc3_light.convert("RGB").save(out3_light, quality=95)
    sc3_light.convert("RGB").save(os.path.join(SCRATCH_DIR, "03_AppStore_Resmi_TKGM_Parsel_Light.png"))
    print(f"Saved: {out3_light}")

    # -------------------------------------------------------------
    # DARK THEME
    # -------------------------------------------------------------
    print("\n--- Generating Dark Theme Set ---")
    sc1_dark = draw_soft_background(WIDTH, HEIGHT, is_dark=True)
    y1_dark = draw_header_clean(
        sc1_dark,
        headline="Noktasal Risk & Deprem Analizi",
        subheadline="Fay hattı etkin mesafesi, imar statusu ve m² fiyat tahmini.",
        slogan_tag="LOKUS · NOKTASAL RİSK ANALİZİ",
        show_hero_logo=True,
        is_dark=True
    )
    if os.path.exists(IMG_RISK_DARK):
        screen1d = Image.open(IMG_RISK_DARK)
        phone1d = create_minimal_phone(screen1d, target_width=860, is_dark=True)
        shadow1d, _ = add_soft_shadow(phone1d, blur=35, is_dark=True)
        sc1_dark.paste(shadow1d, ((WIDTH - shadow1d.width) // 2, y1_dark + 35), shadow1d)
    out1_dark = os.path.join(OUTPUT_DIR, "01_AppStore_Noktasal_Risk_Analizi_Dark.png")
    sc1_dark.convert("RGB").save(out1_dark, quality=95)
    sc1_dark.convert("RGB").save(os.path.join(SCRATCH_DIR, "01_AppStore_Noktasal_Risk_Analizi_Dark.png"))
    print(f"Saved: {out1_dark}")

    sc2_dark = draw_soft_background(WIDTH, HEIGHT, is_dark=True)
    y2_dark = draw_header_clean(
        sc2_dark,
        headline="Gölge & Işık Simülasyonu",
        subheadline="Yaz/Kış güneş açısı, cephe yönü ve yer şekilleri analizi.",
        slogan_tag="LOKUS · GÖLGE & GÜNEŞ SİMÜLASYONU",
        show_hero_logo=False,
        is_dark=True
    )
    if os.path.exists(IMG_GOLGE):
        screen2d = Image.open(IMG_GOLGE)
        phone2d = create_minimal_phone(screen2d, target_width=860, is_dark=True)
        shadow2d, _ = add_soft_shadow(phone2d, blur=35, is_dark=True)
        sc2_dark.paste(shadow2d, ((WIDTH - shadow2d.width) // 2, y2_dark + 35), shadow2d)
    out2_dark = os.path.join(OUTPUT_DIR, "02_AppStore_Golge_Isik_Simulasyonu_Dark.png")
    sc2_dark.convert("RGB").save(out2_dark, quality=95)
    sc2_dark.convert("RGB").save(os.path.join(SCRATCH_DIR, "02_AppStore_Golge_Isik_Simulasyonu_Dark.png"))
    print(f"Saved: {out2_dark}")

    sc3_dark = draw_soft_background(WIDTH, HEIGHT, is_dark=True)
    y3_dark = draw_header_clean(
        sc3_dark,
        headline="Resmi TKGM Parsel Sorgusu",
        subheadline="Ada/Parsel konumu, imar KAKS ve güvenilir m² fiyat tahmini.",
        slogan_tag="LOKUS · TKGM PARSEL & İMAR",
        show_hero_logo=False,
        is_dark=True
    )
    if os.path.exists(IMG_PARSEL):
        screen3d = Image.open(IMG_PARSEL)
        phone3d = create_minimal_phone(screen3d, target_width=860, is_dark=True)
        shadow3d, _ = add_soft_shadow(phone3d, blur=35, is_dark=True)
        sc3_dark.paste(shadow3d, ((WIDTH - shadow3d.width) // 2, y3_dark + 35), shadow3d)
    out3_dark = os.path.join(OUTPUT_DIR, "03_AppStore_Resmi_TKGM_Parsel_Dark.png")
    sc3_dark.convert("RGB").save(out3_dark, quality=95)
    sc3_dark.convert("RGB").save(os.path.join(SCRATCH_DIR, "03_AppStore_Resmi_TKGM_Parsel_Dark.png"))
    print(f"Saved: {out3_dark}")

    print("\nSuccessfully updated Light & Dark theme screenshots with exact UI matching!")

if __name__ == "__main__":
    main()
