#!/usr/bin/env python3
"""
Lokus App Store Preview Screenshots Generator - 5 Slide Complete Edition
Generates 5 pixel-perfect 1290x2796 (6.7" iPhone) App Store Preview Screenshots.
Includes all 5 uploaded screenshots with matching distinct headlines.
"""

import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

# Paths
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_DIR = os.path.join(ROOT, "docs/AppStoreScreenshots")
ARTIFACT_DIR = "/Users/sinan/.gemini/antigravity/brain/fe59f43b-6ec8-4051-b535-54460fa43865"
SCRATCH_DIR = os.path.join(ARTIFACT_DIR, "scratch")

os.makedirs(OUTPUT_DIR, exist_ok=True)
os.makedirs(SCRATCH_DIR, exist_ok=True)

USER_UPLOADED_DIR = os.path.join(ARTIFACT_DIR, ".user_uploaded")

# The 5 Distinct Screenshot Sources
IMG_1_MAP_TURKEY  = os.path.join(USER_UPLOADED_DIR, "media_1787203610311.jpg") # Harita Keşfet & Fay Hattı
IMG_2_MAP_DETAIL  = os.path.join(USER_UPLOADED_DIR, "media_1787203599195.jpg") # Bahçekapı Mh. Detayı & Risk
IMG_3_PIYASA      = os.path.join(USER_UPLOADED_DIR, "media_1787204812816.jpg") # Piyasa Verileri & Sözlük
IMG_4_FAVORI      = os.path.join(USER_UPLOADED_DIR, "media_1787203576471.jpg") # Favori Bölgeler & Hızlı Seçim
IMG_5_KARSILASTIR = os.path.join(USER_UPLOADED_DIR, "media_1787204934335.jpg") # Bölge Karşılaştırma (Yeni)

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
    
    # 1. Hero Brand Logo (on Screen 1)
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

    # 2. Integrated Logo Brand Badge
    badge = create_brand_header_badge(slogan_tag, is_dark=is_dark, is_hero=show_hero_logo)
    bw, bh = badge.size
    bx = (WIDTH - bw) // 2
    base_img.paste(badge, (bx, current_y), badge)
    current_y += bh + 45
        
    # 3. Main Headline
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
    
    # 4. Subtitle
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
    print("Generating 5 App Store Preview Screenshots (All 5 Unique Screens)...")
    
    # Remove all old files first
    for f in os.listdir(OUTPUT_DIR):
        file_path = os.path.join(OUTPUT_DIR, f)
        if os.path.isfile(file_path):
            os.remove(file_path)

    configs = [
        {"name": "Light", "is_dark": False},
        {"name": "Dark", "is_dark": True}
    ]
    
    slides = [
        {
            "num": "01",
            "img": IMG_1_MAP_TURKEY,
            "headline": "Haritada Keşfet. Anında Analiz Et.",
            "subheadline": "81 il, 973 ilçe ve canlı fay hattı radarı.",
            "tag": "GAYRİMENKUL KONUM RADARI",
            "hero_logo": True,
            "filename": "01_AppStore_Harita_Radar"
        },
        {
            "num": "02",
            "img": IMG_2_MAP_DETAIL,
            "headline": "Noktasal Risk & İmar Analizi",
            "subheadline": "Fay hattı mesafesi, imar durumu ve m² fiyat tahmini.",
            "tag": "LOKUS · NOKTASAL BÖLGE DETAYI",
            "hero_logo": False,
            "filename": "02_AppStore_Noktasal_Risk"
        },
        {
            "num": "03",
            "img": IMG_3_PIYASA,
            "headline": "Piyasa Verileri & Karar Labı",
            "subheadline": "81 il m² referansı, Tapu & Hukuk sözlüğü ve bölge özeti.",
            "tag": "LOKUS · PİYASA & AKILLI REHBER",
            "hero_logo": False,
            "filename": "03_AppStore_Piyasa_Verileri"
        },
        {
            "num": "04",
            "img": IMG_4_FAVORI,
            "headline": "Favori Bölgelerini Listele",
            "subheadline": "Öne çıkan lokasyonları kaydet ve incelemeye al.",
            "tag": "LOKUS · FAVORİ & HIZLI SEÇİM",
            "hero_logo": False,
            "filename": "04_AppStore_Favori_Listesi"
        },
        {
            "num": "05",
            "img": IMG_5_KARSILASTIR,
            "headline": "3 Bölgeyi Yan Yana Karşılaştır",
            "subheadline": "Skor, fiyat ve imar verilerini saniyeler içinde kıyasla.",
            "tag": "LOKUS · AKILLI BÖLGE KIYASLAMA",
            "hero_logo": False,
            "filename": "05_AppStore_Bolge_Karsilastirma"
        }
    ]
    
    for cfg in configs:
        is_dark = cfg["is_dark"]
        theme_tag = cfg["name"]
        print(f"\n--- Generating {theme_tag} Theme Set (5 Slides) ---")
        
        for slide in slides:
            sc = draw_soft_background(WIDTH, HEIGHT, is_dark=is_dark)
            y = draw_header_clean(
                sc,
                headline=slide["headline"],
                subheadline=slide["subheadline"],
                slogan_tag=slide["tag"],
                show_hero_logo=slide["hero_logo"],
                is_dark=is_dark
            )
            
            if os.path.exists(slide["img"]):
                screen = Image.open(slide["img"])
                phone = create_minimal_phone(screen, target_width=860, is_dark=is_dark)
                shadow, _ = add_soft_shadow(phone, blur=35, is_dark=is_dark)
                sc.paste(shadow, ((WIDTH - shadow.width) // 2, y + 35), shadow)
                
            out_file = os.path.join(OUTPUT_DIR, f"{slide['filename']}_{theme_tag}.png")
            sc.convert("RGB").save(out_file, quality=95)
            sc.convert("RGB").save(os.path.join(SCRATCH_DIR, f"{slide['filename']}_{theme_tag}.png"))
            print(f"Saved [{slide['num']}]: {out_file}")

    print("\nSuccessfully generated 5 App Store Preview Screenshots with 100% Unique Screens & Matching Headlines!")

if __name__ == "__main__":
    main()
