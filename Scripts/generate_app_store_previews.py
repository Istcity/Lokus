#!/usr/bin/env python3
"""
Lokus App Store Preview Screenshots Generator
Generates pixel-perfect 1290x2796 (6.7" iPhone) App Store Preview Screenshots.
"""

import os
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

# Paths
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTPUT_DIR = os.path.join(ROOT, "docs/AppStoreScreenshots")
ARTIFACT_DIR = "/Users/sinan/.gemini/antigravity/brain/fe59f43b-6ec8-4051-b535-54460fa43865"
SCRATCH_DIR = os.path.join(ARTIFACT_DIR, "scratch")

os.makedirs(OUTPUT_DIR, exist_ok=True)
os.makedirs(SCRATCH_DIR, exist_ok=True)

USER_UPLOADED_DIR = os.path.join(ARTIFACT_DIR, ".user_uploaded")

# Screenshot Source Files
IMG_MAP_TURKEY = os.path.join(USER_UPLOADED_DIR, "media_1787203610311.jpg")
IMG_MAP_DETAIL = os.path.join(USER_UPLOADED_DIR, "media_1787203599195.jpg")
IMG_COMPARE = os.path.join(USER_UPLOADED_DIR, "media_1787203576471.jpg")
LOGO_PATH = os.path.join(ROOT, "Lokus/Resources/Assets.xcassets/LokusLogo.imageset/LokusLogo.png")
APP_ICON_PATH = os.path.join(ROOT, "Lokus/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")

# App Store Dimensions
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
        # Index 1 in Helvetica.ttc is usually Helvetica-Bold, 0 is Regular
        index = 1 if bold else 0
        return ImageFont.truetype(font_path, size=size, index=index)
    except Exception:
        try:
            path = FONT_ARIAL_BOLD if bold else FONT_ARIAL
            return ImageFont.truetype(path, size=size)
        except Exception:
            return ImageFont.load_default()

def draw_gradient_background(width, height, color_top, color_bottom):
    base = Image.new("RGBA", (width, height), color_top)
    top_r, top_g, top_b = color_top[:3]
    bot_r, bot_g, bot_b = color_bottom[:3]
    
    gradient = Image.new("RGBA", (width, height))
    draw = ImageDraw.Draw(gradient)
    
    for y in range(height):
        ratio = y / height
        r = int(top_r + (bot_r - top_r) * ratio)
        g = int(top_g + (bot_g - top_g) * ratio)
        b = int(top_b + (bot_b - top_b) * ratio)
        draw.line([(0, y), (width, y)], fill=(r, g, b, 255))
        
    return gradient

def add_radial_glow(image, center_x, center_y, radius, color):
    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(glow)
    
    r, g, b = color[:3]
    for step in range(radius, 0, -4):
        alpha = int(180 * ((1.0 - (step / radius)) ** 2.2))
        draw.ellipse(
            [center_x - step, center_y - step, center_x + step, center_y + step],
            fill=(r, g, b, alpha)
        )
    
    glow = glow.filter(ImageFilter.GaussianBlur(radius // 3))
    return Image.alpha_composite(image, glow)

def draw_radar_rings(image, center_x, center_y, max_radius=400):
    overlay = Image.new("RGBA", image.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    
    color_red = (232, 72, 85) # #E84855 Lokus Coral Red
    
    # Concentric rings
    for r in [120, 220, 340, 460]:
        alpha = int(160 * (1 - r / 500))
        draw.ellipse(
            [center_x - r, center_y - r, center_x + r, center_y + r],
            outline=(*color_red, alpha),
            width=3
        )
        
    # Radar sweep line angle
    angle = math.radians(-35)
    end_x = center_x + int(460 * math.cos(angle))
    end_y = center_y + int(460 * math.sin(angle))
    draw.line([(center_x, center_y), (end_x, end_y)], fill=(*color_red, 200), width=4)
    
    # Pulse dots
    for dot_r, dot_angle in [(180, 45), (280, -120), (380, 160)]:
        rad = math.radians(dot_angle)
        px = center_x + int(dot_r * math.cos(rad))
        py = center_y + int(dot_r * math.sin(rad))
        draw.ellipse([px - 10, py - 10, px + 10, py + 10], fill=(255, 255, 255, 240))
        draw.ellipse([px - 20, py - 20, px + 20, py + 20], outline=(*color_red, 180), width=2)
        
    overlay = overlay.filter(ImageFilter.GaussianBlur(1))
    return Image.alpha_composite(image, overlay)

def create_phone_mockup(screen_img, target_width=880):
    """Creates a sleek modern iPhone frame with screen screenshot inside."""
    orig_w, orig_h = screen_img.size
    aspect = orig_h / orig_w
    target_height = int(target_width * aspect)
    
    resized_screen = screen_img.resize((target_width, target_height), Image.Resampling.LANCZOS).convert("RGBA")
    
    # Phone frame container
    corner_radius = 56
    border_thickness = 16
    top_bezel = 24
    bottom_bezel = 24
    side_bezel = 16
    
    frame_w = target_width + (side_bezel * 2) + (border_thickness * 2)
    frame_h = target_height + top_bezel + bottom_bezel + (border_thickness * 2)
    
    phone = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(phone)
    
    # Outer titanium shadow & border
    draw.rounded_rectangle(
        [0, 0, frame_w, frame_h],
        radius=corner_radius + 8,
        fill=(20, 25, 35, 255),
        outline=(55, 65, 85, 255),
        width= border_thickness
    )
    
    # Inner black screen bezel
    inner_x1 = border_thickness
    inner_y1 = border_thickness
    inner_x2 = frame_w - border_thickness
    inner_y2 = frame_h - border_thickness
    
    draw.rounded_rectangle(
        [inner_x1, inner_y1, inner_x2, inner_y2],
        radius=corner_radius,
        fill=(0, 0, 0, 255)
    )
    
    # Clip screen with rounded corners
    screen_mask = Image.new("L", (target_width, target_height), 0)
    mask_draw = ImageDraw.Draw(screen_mask)
    mask_draw.rounded_rectangle([0, 0, target_width, target_height], radius=corner_radius - 12, fill=255)
    
    screen_x = border_thickness + side_bezel
    screen_y = border_thickness + top_bezel
    
    phone.paste(resized_screen, (screen_x, screen_y), screen_mask)
    
    # Dynamic Island notch at top
    di_w = 210
    di_h = 44
    di_x1 = (frame_w - di_w) // 2
    di_y1 = border_thickness + top_bezel + 14
    draw.rounded_rectangle([di_x1, di_y1, di_x1 + di_w, di_y1 + di_h], radius=22, fill=(0, 0, 0, 255))
    
    # Glass shine overlay on phone screen
    shine = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    shine_draw = ImageDraw.Draw(shine)
    shine_draw.polygon([
        (inner_x1, inner_y1),
        (inner_x1 + 350, inner_y1),
        (inner_x1 + 100, inner_y2),
        (inner_x1, inner_y2)
    ], fill=(255, 255, 255, 12))
    
    phone = Image.alpha_composite(phone, shine)
    return phone

def add_drop_shadow(image, blur_radius=40, offset=(0, 25), color=(0, 0, 0, 180)):
    w, h = image.size
    shadow_w = w + (blur_radius * 4)
    shadow_h = h + (blur_radius * 4)
    
    shadow = Image.new("RGBA", (shadow_w, shadow_h), (0, 0, 0, 0))
    
    # Extract alpha from image as shadow mask
    alpha_mask = image.split()[3]
    
    shadow_mask = Image.new("RGBA", (w, h), color)
    shadow_mask.putalpha(alpha_mask)
    
    ox, oy = offset
    paste_x = blur_radius * 2 + ox
    paste_y = blur_radius * 2 + oy
    
    shadow.paste(shadow_mask, (paste_x, paste_y))
    shadow = shadow.filter(ImageFilter.GaussianBlur(blur_radius))
    
    # Paste actual image over shadow
    final = Image.new("RGBA", (shadow_w, shadow_h), (0, 0, 0, 0))
    final.paste(shadow, (0, 0))
    final.paste(image, (blur_radius * 2, blur_radius * 2), image)
    return final, (blur_radius * 2, blur_radius * 2)

def create_glass_badge(text, icon="📍", bg_color=(232, 72, 85, 220), text_color=(255, 255, 255, 255), font_size=34):
    font = get_font(font_size, bold=True)
    
    # Measure text
    dummy_img = Image.new("RGBA", (1, 1))
    dummy_draw = ImageDraw.Draw(dummy_img)
    text_full = f"{icon}  {text}" if icon else text
    bbox = dummy_draw.textbbox((0, 0), text_full, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    
    pad_x = 36
    pad_y = 20
    bw = tw + pad_x * 2
    bh = th + pad_y * 2
    
    badge = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(badge)
    
    # Glass rounded rect
    draw.rounded_rectangle([0, 0, bw, bh], radius=bh // 2, fill=bg_color, outline=(255, 255, 255, 90), width=2)
    draw.text((pad_x, pad_y - 2), text_full, font=font, fill=text_color)
    
    return badge

def create_info_card(title, value, subtitle="", icon="📊", bg_color=(15, 23, 42, 230), border_color=(232, 72, 85, 180)):
    title_font = get_font(28, bold=True)
    val_font = get_font(42, bold=True)
    sub_font = get_font(24, bold=False)
    
    w = 460
    h = 160
    card = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(card)
    
    draw.rounded_rectangle([0, 0, w, h], radius=24, fill=bg_color, outline=border_color, width=2)
    
    draw.text((24, 20), f"{icon} {title}", font=title_font, fill=(203, 213, 225, 255))
    draw.text((24, 60), value, font=val_font, fill=(255, 255, 255, 255))
    if subtitle:
        draw.text((24, 115), subtitle, font=sub_font, fill=(232, 72, 85, 255))
        
    return card

def draw_header_section(base_img, headline, subheadline, slogan_badge="GAYRİMENKUL KONUM RADARI", show_logo=False):
    draw = ImageDraw.Draw(base_img)
    current_y = 100
    
    color_coral = (232, 72, 85)
    
    # 1. Logo & App Branding if requested
    if show_logo and os.path.exists(LOGO_PATH):
        try:
            logo_img = Image.open(LOGO_PATH).convert("RGBA")
            # Scale logo
            lw, lh = logo_img.size
            target_h = 110
            target_w = int(lw * (target_h / lh))
            logo_scaled = logo_img.resize((target_w, target_h), Image.Resampling.LANCZOS)
            
            logo_x = (WIDTH - target_w) // 2
            base_img.paste(logo_scaled, (logo_x, current_y), logo_scaled)
            current_y += target_h + 30
        except Exception as e:
            print("Error loading logo:", e)
            
    # 2. Slogan Pill Badge
    if slogan_badge:
        pill = create_glass_badge(slogan_badge, icon="🛰️", bg_color=(232, 72, 85, 230), font_size=30)
        pw, ph = pill.size
        px = (WIDTH - pw) // 2
        base_img.paste(pill, (px, current_y), pill)
        current_y += ph + 45

    # 3. Primary Headline (Bold & Large)
    head_font = get_font(68, bold=True)
    
    # Multiline wrap for headline if needed
    words = headline.split()
    lines = []
    curr_line = ""
    for w in words:
        test_line = f"{curr_line} {w}".strip()
        bbox = draw.textbbox((0, 0), test_line, font=head_font)
        if bbox[2] - bbox[0] < WIDTH - 120:
            curr_line = test_line
        else:
            lines.append(curr_line)
            curr_line = w
    if curr_line:
        lines.append(curr_line)
        
    for line in lines:
        bbox = draw.textbbox((0, 0), line, font=head_font)
        line_w = bbox[2] - bbox[0]
        lx = (WIDTH - line_w) // 2
        
        # Subtle glowing text drop shadow
        draw.text((lx + 2, current_y + 3), line, font=head_font, fill=(0, 0, 0, 180))
        draw.text((lx, current_y), line, font=head_font, fill=(255, 255, 255, 255))
        current_y += 85
        
    current_y += 15
    
    # 4. Secondary Subtitle
    sub_font = get_font(34, bold=False)
    words_sub = subheadline.split()
    sub_lines = []
    curr_s = ""
    for w in words_sub:
        test_s = f"{curr_s} {w}".strip()
        bbox = draw.textbbox((0, 0), test_s, font=sub_font)
        if bbox[2] - bbox[0] < WIDTH - 160:
            curr_s = test_s
        else:
            sub_lines.append(curr_s)
            curr_s = w
    if curr_s:
        sub_lines.append(curr_s)
        
    for s_line in sub_lines:
        bbox = draw.textbbox((0, 0), s_line, font=sub_font)
        sw = bbox[2] - bbox[0]
        sx = (WIDTH - sw) // 2
        draw.text((sx, current_y), s_line, font=sub_font, fill=(148, 163, 184, 255)) # #94A3B8
        current_y += 48
        
    return current_y

def main():
    print("Generating App Store Preview Screenshots (1290x2796)...")
    
    color_top = (11, 15, 25, 255) # Deep slate navy #0B0F19
    color_bot = (22, 31, 51, 255) # Slate blue-navy #161F33
    color_red_glow = (232, 72, 85) # #E84855
    
    # -------------------------------------------------------------
    # SCREENSHOT 1: HARİTA EN BAŞTA (Turkey Fault Line & Search Radar)
    # -------------------------------------------------------------
    print("Building Screenshot 1 (Harita Keşfet & Logo)...")
    sc1 = draw_gradient_background(WIDTH, HEIGHT, color_top, color_bot)
    sc1 = add_radial_glow(sc1, WIDTH // 2, 1200, radius=550, color=color_red_glow)
    sc1 = draw_radar_rings(sc1, WIDTH // 2, 1250, max_radius=420)
    
    header_bottom_y = draw_header_section(
        sc1,
        headline="Haritada Keşfet. Anında Analiz Et.",
        subheadline="Türkiye geneli 81 il, 973 ilçe, mahalleler ve fay hatları radarı.",
        slogan_badge="GAYRİMENKUL KONUM RADARI",
        show_logo=True
    )
    
    # Phone Mockup for Screen 1
    if os.path.exists(IMG_MAP_TURKEY):
        screen1_img = Image.open(IMG_MAP_TURKEY)
        phone1 = create_phone_mockup(screen1_img, target_width=880)
        phone1_shadow, shadow_offset = add_drop_shadow(phone1, blur_radius=45, offset=(0, 30))
        
        pw, ph = phone1_shadow.size
        px = (WIDTH - pw) // 2
        py = header_bottom_y + 40
        sc1.paste(phone1_shadow, (px, py), phone1_shadow)
        
        # Floating Glass Badges over Screenshot 1
        badge1 = create_glass_badge("81 İl & 973 İlçe İndeksi", icon="🗺️", bg_color=(15, 23, 42, 230), font_size=30)
        sc1.paste(badge1, (90, py + 380), badge1)
        
        badge2 = create_glass_badge("Canlı Fay Hattı Mesafesi", icon="⚡", bg_color=(232, 72, 85, 230), font_size=30)
        sc1.paste(badge2, (WIDTH - badge2.width - 90, py + 850), badge2)
        
    out1_path = os.path.join(OUTPUT_DIR, "01_AppStore_Harita_Radar.png")
    sc1.convert("RGB").save(out1_path, quality=95)
    sc1.convert("RGB").save(os.path.join(SCRATCH_DIR, "01_AppStore_Harita_Radar.png"))
    print(f"Saved: {out1_path}")

    # -------------------------------------------------------------
    # SCREENSHOT 2: NOKTASAL RISK VE İMAR ANALİZİ (Bahçekapı Detail)
    # -------------------------------------------------------------
    print("Building Screenshot 2 (Noktasal Risk & İmar Analizi)...")
    sc2 = draw_gradient_background(WIDTH, HEIGHT, color_top, color_bot)
    sc2 = add_radial_glow(sc2, WIDTH // 2 + 100, 1100, radius=500, color=(30, 58, 138)) # Deep blue glow
    sc2 = add_radial_glow(sc2, 200, 1600, radius=450, color=color_red_glow)
    
    header_bottom_y2 = draw_header_section(
        sc2,
        headline="Noktasal Risk & İmar Analizi",
        subheadline="Deprem fay hattı mesafesi, imar durumu ve gerçek m² fiyat tahmini.",
        slogan_badge="DETAYLI BÖLGE RAPORU",
        show_logo=False
    )
    
    if os.path.exists(IMG_MAP_DETAIL):
        screen2_img = Image.open(IMG_MAP_DETAIL)
        phone2 = create_phone_mockup(screen2_img, target_width=880)
        phone2_shadow, _ = add_drop_shadow(phone2, blur_radius=45, offset=(0, 30))
        
        pw, ph = phone2_shadow.size
        px = (WIDTH - pw) // 2
        py = header_bottom_y2 + 40
        sc2.paste(phone2_shadow, (px, py), phone2_shadow)
        
        # Floating Feature Cards
        card1 = create_info_card("Yatırım Risk Özeti", "Orta Risk", "Fay hattı: ~4 km mesafede", icon="🛡️", bg_color=(15, 23, 42, 240))
        sc2.paste(card1, (70, py + 300), card1)
        
        card2 = create_info_card("Ortalama Fiyat", "57.000 ₺/m²", "Yüksek Güvenilirlik", icon="💰", bg_color=(15, 23, 42, 240), border_color=(34, 197, 94, 200))
        sc2.paste(card2, (WIDTH - card2.width - 70, py + 800), card2)

    out2_path = os.path.join(OUTPUT_DIR, "02_AppStore_Noktasal_Risk.png")
    sc2.convert("RGB").save(out2_path, quality=95)
    sc2.convert("RGB").save(os.path.join(SCRATCH_DIR, "02_AppStore_Noktasal_Risk.png"))
    print(f"Saved: {out2_path}")

    # -------------------------------------------------------------
    # SCREENSHOT 3: BÖLGE KARŞILAŞTIRMA (Compare Screen)
    # -------------------------------------------------------------
    print("Building Screenshot 3 (Bölge Karşılaştırma)...")
    sc3 = draw_gradient_background(WIDTH, HEIGHT, color_top, color_bot)
    sc3 = add_radial_glow(sc3, WIDTH // 2, 1300, radius=550, color=color_red_glow)
    
    header_bottom_y3 = draw_header_section(
        sc3,
        headline="3 Bölgeyi Yan Yana Karşılaştır",
        subheadline="Skor, fiyat ve imar verilerini saniyeler içinde kıyasla, doğru yatırımı seç.",
        slogan_badge="AKILLI KARŞILAŞTIRMA",
        show_logo=False
    )
    
    if os.path.exists(IMG_COMPARE):
        screen3_img = Image.open(IMG_COMPARE)
        phone3 = create_phone_mockup(screen3_img, target_width=880)
        phone3_shadow, _ = add_drop_shadow(phone3, blur_radius=45, offset=(0, 30))
        
        pw, ph = phone3_shadow.size
        px = (WIDTH - pw) // 2
        py = header_bottom_y3 + 40
        sc3.paste(phone3_shadow, (px, py), phone3_shadow)
        
        # Floating pills for comparison
        cmp_badge = create_glass_badge("Halkalı  vs  Başakşehir  vs  İncirli", icon="⚖️", bg_color=(232, 72, 85, 230), font_size=32)
        sc3.paste(cmp_badge, ((WIDTH - cmp_badge.width) // 2, py + 420), cmp_badge)
        
        sc_badge = create_glass_badge("Tek Tıkla Fizibilite Kıyaslaması", icon="📈", bg_color=(15, 23, 42, 230), font_size=30)
        sc3.paste(sc_badge, ((WIDTH - sc_badge.width) // 2, py + 1050), sc_badge)

    out3_path = os.path.join(OUTPUT_DIR, "03_AppStore_Bolge_Karsilastirma.png")
    sc3.convert("RGB").save(out3_path, quality=95)
    sc3.convert("RGB").save(os.path.join(SCRATCH_DIR, "03_AppStore_Bolge_Karsilastirma.png"))
    print(f"Saved: {out3_path}")

    # -------------------------------------------------------------
    # SCREENSHOT 4: FİZİBİLİTE VE PİYASA REFERANSLARI
    # -------------------------------------------------------------
    print("Building Screenshot 4 (Piyasa Referansları & Fizibilite)...")
    sc4 = draw_gradient_background(WIDTH, HEIGHT, color_top, color_bot)
    sc4 = add_radial_glow(sc4, 300, 1100, radius=500, color=(16, 185, 129)) # Emerald green glow
    sc4 = add_radial_glow(sc4, WIDTH - 300, 1600, radius=450, color=color_red_glow)
    
    header_bottom_y4 = draw_header_section(
        sc4,
        headline="Resmi Referanslar & Fizibilite",
        subheadline="TCMB EVDS il ortanca verisi, belediye rayiç cetveli ve PDF rapor çıktısı.",
        slogan_badge="PİYASA & VERİ GÜVENİ",
        show_logo=False
    )
    
    # We can use Detail map or Detail screen with custom feature overlay
    if os.path.exists(IMG_MAP_DETAIL):
        screen4_img = Image.open(IMG_MAP_DETAIL)
        phone4 = create_phone_mockup(screen4_img, target_width=880)
        phone4_shadow, _ = add_drop_shadow(phone4, blur_radius=45, offset=(0, 30))
        
        pw, ph = phone4_shadow.size
        px = (WIDTH - pw) // 2
        py = header_bottom_y4 + 40
        sc4.paste(phone4_shadow, (px, py), phone4_shadow)
        
        card_tcmb = create_info_card("TCMB EVDS Referansı", "47.263 ₺/m²", "Resmi İl Ortancası (2026-Q2)", icon="🏛️", bg_color=(15, 23, 42, 240))
        sc4.paste(card_tcmb, (70, py + 260), card_tcmb)
        
        card_pdf = create_info_card("Fizibilite Raporu", "PDF İndir", "Tek tıkla resmi sunum hazırla", icon="📄", bg_color=(15, 23, 42, 240), border_color=(232, 72, 85, 200))
        sc4.paste(card_pdf, (WIDTH - card_pdf.width - 70, py + 780), card_pdf)

    out4_path = os.path.join(OUTPUT_DIR, "04_AppStore_Piyasa_Fizibilite.png")
    sc4.convert("RGB").save(out4_path, quality=95)
    sc4.convert("RGB").save(os.path.join(SCRATCH_DIR, "04_AppStore_Piyasa_Fizibilite.png"))
    print(f"Saved: {out4_path}")

    print("All 4 App Store Preview Screenshots generated successfully!")

if __name__ == "__main__":
    main()
