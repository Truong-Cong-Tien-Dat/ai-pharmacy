#!/usr/bin/env python3
"""Generate clean studio-style pharmaceutical PNG illustrations for all 24 seeded medicines."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "backend" / "assets" / "medicines"
FONT_DIR = ROOT / "app" / "assets" / "fonts"

FONT_BOLD = str(FONT_DIR / "BeVietnamPro-Bold.ttf")
FONT_SEMI = str(FONT_DIR / "BeVietnamPro-SemiBold.ttf")
FONT_MED = str(FONT_DIR / "BeVietnamPro-Medium.ttf")
FONT_REG = str(FONT_DIR / "BeVietnamPro-Regular.ttf")

# (id, filename, style, primary_hex, accent_hex, label_title, label_sub, badge_text)
MEDICINES = [
    (1, "med_01_paracetamol_stella.png", "box_blister", "#2563EB", "#93C5FD", "PARACETAMOL", "Stella • 500mg", "HỘP VIÊN NÉN"),
    (2, "med_02_panadol_extra.png", "box_blister", "#DC2626", "#FCA5A5", "PANADOL EXTRA", "500mg • Hạ sốt", "HỘP VIÊN NÉN"),
    (3, "med_03_paracetamol_eff.png", "box_effervescent", "#EA580C", "#FDBA74", "OXYPARA", "650mg • Viên sủi", "HỘP VIÊN SỦI"),
    (4, "med_04_amoxicillin_abc.png", "capsule_box", "#0284C7", "#7DD3FC", "AMOXICILLIN", "ABC • 500mg", "VIÊN NANG • RX"),
    (5, "med_05_amoxicillin_xyz.png", "capsule_box", "#0369A1", "#BAE6FD", "AMOXICILLIN", "XYZ • 500mg", "VIÊN NANG • RX"),
    (6, "med_06_augmentin_625.png", "capsule_box", "#1D4ED8", "#A5B4FC", "AUGMENTIN", "GSK • 625mg", "KHÁNG SINH • RX"),
    (7, "med_07_azithromycin_500.png", "box_blister", "#0F766E", "#5EEAD4", "AZITHROMYCIN", "Zithromax • 500mg", "HỘP 3 VIÊN • RX"),
    (8, "med_08_vitamin_c_500.png", "box_blister", "#D97706", "#FDE047", "VITAMIN C", "Stella • 500mg", "VITAMIN"),
    (9, "med_09_vitamin_c_1000_eff.png", "tube_eff", "#EA580C", "#FED7AA", "VITAMIN C", "1000mg • Effervescent", "TUÝP VIÊN SỦI"),
    (10, "med_10_vitamin_b1_100.png", "box_blister", "#65A30D", "#BEF264", "VITAMIN B1", "Thiamine • 100mg", "VITAMIN"),
    (11, "med_11_canxi_vitamin_d.png", "bottle_jar", "#0D9488", "#99F6E4", "CANXI + VIT D", "Osteo • 600mg", "LỌ VIÊN NÉN"),
    (12, "med_12_siro_ho_bo_phe.png", "syrup_bottle", "#B45309", "#FCD34D", "SIRO BỔ PHẾ", "Dược liệu tự nhiên", "CHAI SIRO"),
    (13, "med_13_paracetamol_sirup.png", "syrup_bottle", "#E11D48", "#FDA4AF", "PARACETAMOL", "Sirup • 60ml", "CHAI SIRO"),
    (14, "med_14_nuoc_suc_mieng.png", "rinse_bottle", "#0891B2", "#67E8F9", "VITAS MOUTHWASH", "Sát khuẩn • 250ml", "CHAI 250ML"),
    (15, "med_15_men_tieu_hoa.png", "box_blister", "#16A34A", "#86EFAC", "IMODIUM", "Loperamide • 2mg", "TIÊU HÓA"),
    (16, "med_16_gastrolyt_m.png", "sachet_box", "#059669", "#6EE7B7", "GASTROLYT-M", "Dom Pharm • Hỗ trợ", "HỘP GÓI BỘT"),
    (17, "med_17_loratadine_10.png", "box_blister", "#7C3AED", "#C4B5FD", "LORATADINE", "Claritin • 10mg", "DỊ ỨNG"),
    (18, "med_18_cetirizine_10.png", "box_blister", "#2563EB", "#93C5FD", "CETIRIZINE", "Zyrtec • 10mg", "DỊ ỨNG"),
    (19, "med_19_amlodipine_5.png", "box_blister", "#BE123C", "#FECDD3", "AMLODIPINE", "Norvasc • 5mg", "TIM MẠCH • RX"),
    (20, "med_20_losartan_50.png", "box_blister", "#9F1239", "#FDA4AF", "LOSARTAN", "Cozaar • 50mg", "TIM MẠCH • RX"),
    (21, "med_21_nuoc_mat_nhan_tao.png", "eye_drops", "#0284C7", "#BAE6FD", "NƯỚC MẮT", "Nhân tạo • 10ml", "NHỎ MẮT 10ML"),
    (22, "med_22_xit_mui_fluticasone.png", "nasal_spray", "#4F46E5", "#A5B4FC", "FLUTICASONE", "Flonase • 50mcg", "XỊT MŨI • RX"),
    (23, "med_23_omeprazole_20.png", "capsule_box", "#7E22CE", "#D8B4FE", "OMEPRAZOLE", "Prilosec • 20mg", "DẠ DÀY • RX"),
    (24, "med_24_salbutamol_inhaler.png", "inhaler", "#0369A1", "#7DD3FC", "SALBUTAMOL", "Ventolin • 100mcg", "BÌNH XỊT • RX"),
]


def hex_rgba(h: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def tint(color: tuple[int, int, int, int], factor: float) -> tuple[int, int, int, int]:
    r, g, b, a = color
    if factor >= 0:
        return (
            min(255, int(r + (255 - r) * factor)),
            min(255, int(g + (255 - g) * factor)),
            min(255, int(b + (255 - b) * factor)),
            a,
        )
    f = 1.0 + factor
    return (max(0, int(r * f)), max(0, int(g * f)), max(0, int(b * f)), a)


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def draw_backdrop(w: int, h: int, primary: str, accent: str) -> Image.Image:
    base = Image.new("RGBA", (w, h), (248, 250, 252, 255))
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    p = hex_rgba(primary, 32)
    a = hex_rgba(accent, 55)
    od.ellipse((w * 0.14, h * 0.08, w * 0.86, h * 0.90), fill=a)
    od.ellipse((w * 0.28, h * 0.20, w * 0.94, h * 0.96), fill=p)
    overlay = overlay.filter(ImageFilter.GaussianBlur(70))
    base = Image.alpha_composite(base, overlay)

    # Subtle floor shadow
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse((w * 0.18, h * 0.77, w * 0.82, h * 0.87), fill=(15, 23, 42, 34))
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    return Image.alpha_composite(base, shadow)


def draw_medical_cross(draw: ImageDraw.ImageDraw, cx: int, cy: int, size: int, color: tuple[int, int, int, int]) -> None:
    t = max(4, size // 3)
    r = size // 2
    draw.rounded_rectangle((cx - t // 2, cy - r, cx + t // 2, cy + r), radius=4, fill=color)
    draw.rounded_rectangle((cx - r, cy - t // 2, cx + r, cy + t // 2), radius=4, fill=color)


def draw_blister_pack(canvas: Image.Image, bx: int, by: int, bw: int, bh: int, pill_color: tuple[int, int, int, int], capsule: bool = False) -> None:
    pack = Image.new("RGBA", (bw + 80, bh + 80), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pack)
    ox, oy = 40, 40
    # Silver metallic card
    pd.rounded_rectangle((ox, oy, ox + bw, oy + bh), radius=24, fill=(226, 232, 240, 255), outline=(148, 163, 184, 255), width=4)
    pd.rounded_rectangle((ox + 10, oy + 10, ox + bw - 10, oy + bh - 10), radius=18, fill=(241, 245, 249, 255))

    cols, rows = 2, 4
    px_step = (bw - 56) // cols
    py_step = (bh - 64) // rows
    for r_idx in range(rows):
        for c_idx in range(cols):
            cx = ox + 28 + px_step // 2 + c_idx * px_step
            cy = oy + 32 + py_step // 2 + r_idx * py_step
            if capsule:
                pw, ph = 52, 26
                pd.rounded_rectangle((cx - pw // 2 - 4, cy - ph // 2 - 4, cx + pw // 2 + 4, cy + ph // 2 + 4), radius=16, fill=(203, 213, 225, 255))
                pd.rounded_rectangle((cx - pw // 2, cy - ph // 2, cx + 6, cy + ph // 2), radius=13, fill=pill_color)
                pd.rounded_rectangle((cx - 4, cy - ph // 2, cx + pw // 2, cy + ph // 2), radius=13, fill=(255, 255, 255, 255), outline=(203, 213, 225, 255), width=2)
                pd.line((cx - pw // 2 + 8, cy - 6, cx + pw // 2 - 8, cy - 6), fill=(255, 255, 255, 160), width=3)
            else:
                rad = 22
                pd.ellipse((cx - rad - 4, cy - rad - 4, cx + rad + 4, cy + rad + 4), fill=(203, 213, 225, 255))
                pd.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=tint(pill_color, 0.72), outline=tint(pill_color, 0.35), width=3)
                pd.line((cx - 10, cy, cx + 10, cy), fill=tint(pill_color, 0.25), width=3)
                pd.arc((cx - rad + 5, cy - rad + 5, cx + rad - 5, cy + rad - 5), 200, 290, fill=(255, 255, 255, 210), width=3)

    rotated = pack.rotate(-10, resample=Image.Resampling.BICUBIC, expand=True)
    canvas.alpha_composite(rotated, (bx, by))


def draw_box_front(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    w: int,
    h: int,
    primary: tuple[int, int, int, int],
    accent: tuple[int, int, int, int],
    title: str,
    subtitle: str,
    badge: str,
) -> None:
    depth = 42
    # 3D right side face
    draw.polygon(
        [(x + w - 4, y + 6), (x + w + depth, y + 26), (x + w + depth, y + h - 18), (x + w - 4, y + h - 6)],
        fill=tint(primary, -0.25),
    )
    # 3D top lip
    draw.polygon(
        [(x + 12, y), (x + w - 4, y), (x + w + depth, y + 26), (x + depth + 8, y + 20)],
        fill=tint(accent, 0.35),
    )
    # Main front carton
    draw.rounded_rectangle((x, y, x + w, y + h), radius=24, fill=(255, 255, 255, 255), outline=(226, 232, 240, 255), width=4)
    # Top colored header band
    draw.rounded_rectangle((x, y, x + w, y + int(h * 0.34)), radius=24, fill=primary)
    draw.rectangle((x, y + int(h * 0.22), x + w, y + int(h * 0.34)), fill=primary)
    # Accent wave stripe
    draw.rectangle((x, y + int(h * 0.34), x + w, y + int(h * 0.38)), fill=accent)

    # Medical cross mark
    draw_medical_cross(draw, x + w - 58, y + 54, 42, (255, 255, 255, 235))

    # Texts on carton
    f_badge = font(FONT_SEMI, 22)
    f_title = font(FONT_BOLD, 34 if len(title) <= 13 else 28)
    f_sub = font(FONT_MED, 25)
    f_footer = font(FONT_REG, 20)

    draw.text((x + 30, y + 36), "AI PHARMACY CARE", font=f_badge, fill=(255, 255, 255, 225))
    draw.text((x + 30, y + int(h * 0.45)), title, font=f_title, fill=(15, 23, 42, 255))
    draw.text((x + 30, y + int(h * 0.59)), subtitle, font=f_sub, fill=(71, 85, 105, 255))

    # Bottom pill badge
    pill_y = y + h - 78
    draw.rounded_rectangle((x + 30, pill_y, x + w - 30, pill_y + 44), radius=14, fill=tint(primary, 0.88))
    draw.text((x + 48, pill_y + 9), badge, font=font(FONT_BOLD, 20), fill=primary)


def draw_bottle_body(
    draw: ImageDraw.ImageDraw,
    cx: int,
    top_y: int,
    bw: int,
    bh: int,
    body_color: tuple[int, int, int, int],
    cap_color: tuple[int, int, int, int],
    label_color: tuple[int, int, int, int],
    title: str,
    subtitle: str,
    liquid: bool = True,
) -> None:
    x0 = cx - bw // 2
    x1 = cx + bw // 2
    neck_w = int(bw * 0.44)
    cap_h = 54
    neck_h = 36

    # Cap with ribs
    draw.rounded_rectangle((cx - neck_w // 2 - 8, top_y, cx + neck_w // 2 + 8, top_y + cap_h), radius=14, fill=cap_color)
    for rx in range(cx - neck_w // 2 + 6, cx + neck_w // 2, 14):
        draw.line((rx, top_y + 8, rx, top_y + cap_h - 8), fill=tint(cap_color, -0.25), width=4)

    # Neck
    draw.rectangle((cx - neck_w // 2 + 4, top_y + cap_h - 4, cx + neck_w // 2 - 4, top_y + cap_h + neck_h), fill=tint(body_color, 0.2))

    # Shoulder + Bottle body
    body_top = top_y + cap_h + neck_h - 10
    draw.rounded_rectangle((x0, body_top, x1, body_top + bh), radius=46, fill=body_color, outline=tint(body_color, -0.2), width=4)

    # Gloss highlight
    draw.rounded_rectangle((x0 + 22, body_top + 28, x0 + 46, body_top + bh - 36), radius=12, fill=(255, 255, 255, 95))

    # Label wrap
    ly0 = body_top + int(bh * 0.24)
    ly1 = body_top + int(bh * 0.84)
    draw.rounded_rectangle((x0 + 8, ly0, x1 - 8, ly1), radius=14, fill=(255, 255, 255, 250))
    draw.rectangle((x0 + 8, ly0, x1 - 8, ly0 + 46), fill=label_color)
    draw_medical_cross(draw, x1 - 44, ly0 + 23, 24, (255, 255, 255, 240))
    draw.text((x0 + 26, ly0 + 11), "PHARMACY", font=font(FONT_SEMI, 18), fill=(255, 255, 255, 235))
    draw.text((x0 + 26, ly0 + 66), title, font=font(FONT_BOLD, 28 if len(title) <= 12 else 22), fill=(15, 23, 42, 255))
    draw.text((x0 + 26, ly0 + 108), subtitle, font=font(FONT_MED, 21), fill=(71, 85, 105, 255))
    if liquid:
        # Measuring cup next to syrup bottle
        cup_x0 = x1 + 24
        cup_y1 = body_top + bh
        draw.polygon(
            [(cup_x0, cup_y1 - 95), (cup_x0 + 82, cup_y1 - 95), (cup_x0 + 68, cup_y1), (cup_x0 + 14, cup_y1)],
            fill=(255, 255, 255, 195),
            outline=(148, 163, 184, 220),
        )
        for m in range(3):
            my = cup_y1 - 24 - m * 22
            draw.line((cup_x0 + 22, my, cup_x0 + 50, my), fill=label_color, width=3)


def render_medicine(item: tuple[int, str, str, str, str, str, str, str]) -> Path:
    med_id, fname, style, primary_h, accent_h, title, subtitle, badge = item
    w, h = 1280, 960
    canvas = draw_backdrop(w, h, primary_h, accent_h)
    draw = ImageDraw.Draw(canvas)
    primary = hex_rgba(primary_h)
    accent = hex_rgba(accent_h)

    if style == "box_blister":
        draw_box_front(draw, 190, 215, 560, 500, primary, accent, title, subtitle, badge)
        draw_blister_pack(canvas, 650, 195, 290, 490, primary, capsule=False)
    elif style == "capsule_box":
        draw_box_front(draw, 190, 215, 560, 500, primary, accent, title, subtitle, badge)
        draw_blister_pack(canvas, 650, 195, 290, 490, primary, capsule=True)
    elif style == "box_effervescent":
        draw_box_front(draw, 220, 210, 560, 500, primary, accent, title, subtitle, badge)
        # Effervescent fizz tablet + glass ring
        cx, cy = 890, 560
        draw.ellipse((cx - 105, cy - 105, cx + 105, cy + 105), fill=(255, 255, 255, 245), outline=accent, width=8)
        draw.ellipse((cx - 72, cy - 72, cx + 72, cy + 72), fill=tint(accent, 0.55))
        for bx, by, br in [(835, 360, 14), (885, 320, 18), (935, 385, 11), (860, 415, 9)]:
            draw.ellipse((bx - br, by - br, bx + br, by + br), fill=tint(primary, 0.65), outline=(255, 255, 255, 230), width=3)
    elif style == "tube_eff":
        # Vertical effervescent tube + round fizz tablet
        tx, ty, tw, th = 450, 175, 250, 560
        draw.rounded_rectangle((tx - 10, ty, tx + tw + 10, ty + 62), radius=16, fill=(255, 255, 255, 255), outline=(203, 213, 225, 255), width=4)
        draw.rounded_rectangle((tx, ty + 52, tx + tw, ty + th), radius=34, fill=primary, outline=tint(primary, -0.2), width=4)
        draw.rounded_rectangle((tx + 12, ty + 150, tx + tw - 12, ty + th - 60), radius=16, fill=(255, 255, 255, 248))
        draw.text((tx + 28, ty + 185), title, font=font(FONT_BOLD, 30), fill=(15, 23, 42, 255))
        draw.text((tx + 28, ty + 230), "1000mg", font=font(FONT_BOLD, 38), fill=primary)
        draw.text((tx + 28, ty + 286), "Viên sủi tan nhanh", font=font(FONT_MED, 21), fill=(71, 85, 105, 255))
        draw.rounded_rectangle((tx + 28, ty + th - 125, tx + tw - 28, ty + th - 82), radius=12, fill=tint(primary, 0.85))
        draw.text((tx + 44, ty + th - 115), "TUÝP 20 VIÊN", font=font(FONT_BOLD, 20), fill=primary)
        # Round tablet beside tube
        draw.ellipse((745, 575, 895, 725), fill=(255, 247, 237, 255), outline=primary, width=6)
        draw.ellipse((770, 600, 870, 700), fill=tint(accent, 0.35))
    elif style == "bottle_jar":
        draw_box_front(draw, 195, 235, 490, 480, primary, accent, title, subtitle, badge)
        draw_bottle_body(draw, 845, 225, 270, 390, (255, 255, 255, 255), primary, primary, "CANXI + D3", "60 Viên", liquid=False)
    elif style == "syrup_bottle":
        draw_bottle_body(draw, 580, 155, 320, 480, (146, 64, 14, 245), (241, 245, 249, 255), primary, title, subtitle, liquid=True)
    elif style == "rinse_bottle":
        draw_bottle_body(draw, 610, 155, 310, 490, tint(accent, 0.25), (255, 255, 255, 255), primary, title, subtitle, liquid=False)
    elif style == "sachet_box":
        draw_box_front(draw, 190, 225, 520, 490, primary, accent, title, subtitle, badge)
        # Two sachets layered behind/right
        for sx, sy, rot in [(710, 270, 4), (765, 315, -3)]:
            sachet = Image.new("RGBA", (320, 440), (0, 0, 0, 0))
            sd = ImageDraw.Draw(sachet)
            sd.rounded_rectangle((20, 20, 290, 400), radius=18, fill=(255, 255, 255, 255), outline=primary, width=4)
            sd.rectangle((20, 20, 290, 110), fill=primary)
            sd.text((40, 48), title, font=font(FONT_BOLD, 24), fill=(255, 255, 255, 250))
            sd.text((40, 160), "Gói bột pha uống", font=font(FONT_MED, 22), fill=(51, 65, 85, 255))
            sd.rounded_rectangle((40, 280, 230, 330), radius=10, fill=tint(primary, 0.85))
            sd.text((62, 294), "1 GÓI • 3G", font=font(FONT_BOLD, 20), fill=primary)
            canvas.alpha_composite(sachet.rotate(rot, resample=Image.Resampling.BICUBIC, expand=True), (sx, sy))
    elif style == "eye_drops":
        draw_box_front(draw, 205, 240, 480, 470, primary, accent, title, subtitle, badge)
        # Dropper bottle on right
        cx = 845
        draw.polygon([(cx - 16, 220), (cx + 16, 220), (cx + 34, 305), (cx - 34, 305)], fill=(255, 255, 255, 255), outline=(148, 163, 184, 255), width=3)
        draw.rounded_rectangle((cx - 95, 305, cx + 95, 710), radius=42, fill=(255, 255, 255, 255), outline=primary, width=5)
        draw.rounded_rectangle((cx - 82, 415, cx + 82, 655), radius=16, fill=tint(primary, 0.88))
        draw.text((cx - 58, 445), "10 ML", font=font(FONT_BOLD, 34), fill=primary)
        draw.text((cx - 64, 495), "Nhỏ mắt", font=font(FONT_MED, 24), fill=(15, 23, 42, 255))
        # Water drop icon above tip
        draw.polygon([(cx, 130), (cx - 26, 185), (cx + 26, 185)], fill=primary)
        draw.ellipse((cx - 26, 165, cx + 26, 208), fill=primary)
    elif style == "nasal_spray":
        draw_box_front(draw, 195, 235, 480, 475, primary, accent, title, subtitle, badge)
        cx = 855
        # Spray nozzle & collar
        draw.rounded_rectangle((cx - 18, 165, cx + 18, 285), radius=14, fill=(255, 255, 255, 255), outline=primary, width=4)
        draw.rounded_rectangle((cx - 72, 265, cx + 72, 325), radius=16, fill=accent)
        # Bottle
        draw.rounded_rectangle((cx - 105, 320, cx + 105, 715), radius=36, fill=(255, 255, 255, 255), outline=(148, 163, 184, 255), width=5)
        draw.rounded_rectangle((cx - 90, 405, cx + 90, 665), radius=14, fill=primary)
        draw.text((cx - 68, 445), "50 mcg", font=font(FONT_BOLD, 30), fill=(255, 255, 255, 255))
        draw.text((cx - 66, 495), "Xịt mũi", font=font(FONT_MED, 24), fill=(224, 231, 255, 255))
    elif style == "inhaler":
        # L-shaped metered-dose inhaler + box
        draw_box_front(draw, 185, 245, 460, 465, primary, accent, title, subtitle, badge)
        # Canister sticking out top
        draw.rounded_rectangle((745, 165, 865, 360), radius=24, fill=(203, 213, 225, 255), outline=(148, 163, 184, 255), width=4)
        # L-shaped actuator
        draw.rounded_rectangle((720, 290, 890, 710), radius=42, fill=primary)
        draw.rounded_rectangle((840, 540, 1045, 695), radius=30, fill=primary)
        # Mouthpiece cap
        draw.rounded_rectangle((995, 535, 1065, 700), radius=18, fill=tint(primary, -0.3))
        draw.rounded_rectangle((742, 370, 868, 520), radius=16, fill=(255, 255, 255, 248))
        draw.text((756, 395), "100", font=font(FONT_BOLD, 38), fill=primary)
        draw.text((756, 445), "mcg/liều", font=font(FONT_MED, 22), fill=(51, 65, 85, 255))

    # Downscale 2x -> crisp 640x480
    final_img = canvas.convert("RGB").resize((640, 480), Image.Resampling.LANCZOS)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / fname
    final_img.save(out_path, format="PNG", optimize=True)
    return out_path


def main() -> None:
    paths = [render_medicine(item) for item in MEDICINES]
    print(f"Generated {len(paths)} pharmaceutical illustrations in {OUT_DIR}")


if __name__ == "__main__":
    main()
