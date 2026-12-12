#!/usr/bin/env python3
"""Download real pharmaceutical product photos from Wikimedia Commons / Openverse,
validate them, normalize onto a clean 600x600 #FFFFFF square canvas, and build
visual contact sheets for quality audit."""

from __future__ import annotations

import io
import json
import sys
import urllib.parse
import urllib.request
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "backend" / "assets" / "medicines"
UA = {"User-Agent": "AIPharmacyDatasetBot/1.0 (https://github.com/Truong-Cong-Tien-Dat/ai-pharmacy)"}

# Ordered curated sources per medicine ID (checked sequentially; falls back to existing vector PNG if needed).
# Each Wikimedia Commons filename resolves dynamically via Wikimedia imageinfo API (thumb 800px or original).
CANDIDATES: list[tuple[int, str, str, list[tuple[str, str]]]] = [
    (1, "real_01_paracetamol_stella.jpg", "Paracetamol Stella 500mg", [
        ("wiki_file", "File:Парацетамол, Фармстандарт Курск (Paracetamol) 01.jpg"),
        ("wiki_file", "File:Generic paracetamol dprk.jpg"),
    ]),
    (2, "real_02_panadol_extra.jpg", "Panadol Extra 500mg", [
        ("wiki_file", "File:Panadol.JPG"),
        ("wiki_file", "File:Panadol 500 mg.jpg"),
    ]),
    (3, "real_03_paracetamol_eff.jpg", "Paracetamol 650mg Effervescent", [
        ("wiki_file", "File:Doliprane.jpg"),
        ("wiki_file", "File:Efferalgan codein.jpg"),
    ]),
    (4, "real_04_amoxicillin_abc.jpg", "Amoxicillin ABC 500mg", [
        ("wiki_file", "File:Amoksicilin 500 091208.jpg"),
        ("wiki_file", "File:Amoxicillin.JPG"),
    ]),
    (5, "real_05_amoxicillin_xyz.jpg", "Amoxicillin XYZ 500mg", [
        ("wiki_file", "File:Amoxicilline Mylan 1g.jpg"),
        ("wiki_file", "File:Amoxicillin 500mg capsules on a plate (Sandoz).jpg"),
    ]),
    (6, "real_06_augmentin_625.jpg", "Augmentin 625mg", [
        ("wiki_file", "File:Augmentin Amoxicilline-acide clavulanique 875mg-125mg.JPG"),
        ("wiki_file", "File:Augmentin 1 g tbl.jpg"),
    ]),
    (7, "real_07_azithromycin_500.jpg", "Azithromycin 500mg", [
        ("wiki_file", "File:Zithromax (Azithromycin) tablets.jpg"),
        ("wiki_file", "File:Sumamed tablete 091208.jpg"),
    ]),
    (8, "real_08_vitamin_c_500.jpg", "Vitamin C Stella 500mg", [
        ("url", "https://images.openfoodfacts.org/images/products/062/527/303/2772/front_en.10.400.jpg"),
        ("wiki_file", "File:ASCOMES Vitamin C Tablet.jpg"),
    ]),
    (9, "real_09_vitamin_c_1000_eff.jpg", "Vitamin C 1000mg Effervescent", [
        ("wiki_file", "File:Redoxon Double Action Vitamin C standard tablets .jpg"),
        ("wiki_file", "File:Berocca tablet and drink.jpg"),
    ]),
    (10, "real_10_vitamin_b1_100.jpg", "Vitamin B1 100mg", [
        ("wiki_file", "File:B vitamin supplement tablets.jpg"),
    ]),
    (11, "real_11_canxi_vitamin_d.jpg", "Canxi + Vitamin D", [
        ("wiki_file", "File:500 mg calcium supplements with vitamin D.jpg"),
    ]),
    (12, "real_12_siro_ho_bo_phe.jpg", "Siro ho bổ phế", [
        ("wiki_file", "File:Cough medicine.jpg"),
        ("wiki_file", "File:Dynatussin Syrup cough medicine4.jpg"),
    ]),
    (14, "real_14_nuoc_suc_mieng.jpg", "Nước súc miệng Vitas", [
        ("wiki_file", "File:Colgate Alcohol Free Mouthwash.jpg"),
        ("wiki_file", "File:Listerine Antiseptic 800.016.jpg"),
    ]),
    (15, "real_15_men_tieu_hoa.jpg", "Men tiêu hóa Imodium", [
        ("wiki_file", "File:Imodium.jpg"),
        ("wiki_file", "File:2023 Loperamid 2 mg.jpg"),
    ]),
    (16, "real_16_gastrolyt_m.jpg", "Gastrolyt-M", [
        ("wiki_file", "File:Oral rehydration salts (ORS) - Packet.jpg"),
        ("wiki_file", "File:Oral rehydration salts - Packet.jpg"),
    ]),
    (17, "real_17_loratadine_10.jpg", "Loratadine 10mg", [
        ("wiki_file", "File:Fortune NT-Alergi tablet (contains Loratadine 10mg).jpg"),
    ]),
    (18, "real_18_cetirizine_10.jpg", "Cetirizine 10mg", [
        ("wiki_file", "File:Cetirizine - by Danny S.jpg"),
        ("wiki_file", "File:Cetirizine10.JPG"),
    ]),
    (19, "real_19_amlodipine_5.jpg", "Amlodipine 5mg", [
        ("wiki_file", "File:Norvasc Amlodipine.jpg"),
        ("wiki_file", "File:Apo-amlo 5 mg tbl.jpg"),
    ]),
    (20, "real_20_losartan_50.jpg", "Losartan 50mg", [
        ("wiki_file", "File:Lozap 50 mg-12,5 mg tbl.jpg"),
        ("wiki_file", "File:Losartan potassium1.jpg"),
    ]),
    (21, "real_21_nuoc_mat_nhan_tao.jpg", "Nước mắt nhân tạo", [
        ("wiki_file", "File:Refresh Tears Lubricant Eye Drops.jpg"),
        ("wiki_file", "File:Eye Drops (20578589466).jpg"),
    ]),
    (22, "real_22_xit_mui_fluticasone.jpg", "Xịt mũi Fluticasone", [
        ("wiki_file", "File:Flonase.jpg"),
    ]),
    (23, "real_23_omeprazole_20.jpg", "Omeprazole 20mg", [
        ("wiki_file", "File:Omeprazol Activis bottle.jpg"),
        ("wiki_file", "File:Omeprazol 2012-10-14-0779.jpg"),
    ]),
    (24, "real_24_salbutamol_inhaler.jpg", "Salbutamol inhaler", [
        ("wiki_file", "File:Ventolin Inhaler N 100 ug inh.jpg"),
        ("wiki_file", "File:Ventolin CFC.JPG"),
    ]),
]


def resolve_wiki_url(file_title: str) -> str | None:
    url = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode({
        "action": "query",
        "titles": file_title,
        "prop": "imageinfo",
        "iiprop": "url|size|mime",
        "iiurlwidth": "960",
        "format": "json",
    })
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=15) as r:
        data = json.loads(r.read().decode())
    pages = list((data.get("query") or {}).get("pages", {}).values())
    if not pages:
        return None
    ii = (pages[0].get("imageinfo") or [{}])[0]
    return ii.get("thumburl") or ii.get("url")


def fetch_bytes(kind: str, target: str) -> bytes:
    url = resolve_wiki_url(target) if kind == "wiki_file" else target
    if not url:
        raise ValueError(f"Could not resolve {target}")
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=20) as r:
        return r.read()


def normalize_square(raw: bytes, size: int = 600, inner: int = 540) -> Image.Image:
    img = Image.open(io.BytesIO(raw))
    img = ImageOps.exif_transpose(img)
    if img.width < 200 or img.height < 200:
        raise ValueError(f"Resolution too low: {img.width}x{img.height}")
    if img.mode in ("RGBA", "LA") or ("transparency" in img.info):
        rgba = img.convert("RGBA")
        bg = Image.new("RGBA", rgba.size, (255, 255, 255, 255))
        img = Image.alpha_composite(bg, rgba).convert("RGB")
    else:
        img = img.convert("RGB")

    # Fit cleanly inside inner box while preserving aspect ratio (no cropping)
    scale = min(inner / img.width, inner / img.height)
    nw = max(1, int(round(img.width * scale)))
    nh = max(1, int(round(img.height * scale)))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGB", (size, size), (255, 255, 255))
    ox = (size - nw) // 2
    oy = (size - nh) // 2
    canvas.paste(resized, (ox, oy))
    return canvas


def build_contact_sheets(items: list[tuple[int, str, Path]]) -> None:
    cols, rows = 4, 2
    cell_w, cell_h = 300, 330
    for sheet_idx in range(0, len(items), cols * rows):
        chunk = items[sheet_idx : sheet_idx + cols * rows]
        sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (248, 250, 252))
        draw = ImageDraw.Draw(sheet)
        for i, (med_id, label, path) in enumerate(chunk):
            c = i % cols
            r = i // cols
            x0, y0 = c * cell_w, r * cell_h
            im = Image.open(path).resize((280, 280), Image.Resampling.LANCZOS)
            sheet.paste(im, (x0 + 10, y0 + 10))
            draw.rectangle((x0 + 10, y0 + 10, x0 + 290, y0 + 290), outline=(226, 232, 240), width=2)
            draw.text((x0 + 14, y0 + 298), f"#{med_id}: {label[:28]}", fill=(15, 23, 42))
        out = Path(f"/tmp/real_sheet_{sheet_idx // 8 + 1}.png")
        sheet.save(out)
        print(f"Saved contact sheet: {out}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    results: list[tuple[int, str, Path]] = []
    failures: list[tuple[int, str, str]] = []

    for med_id, out_name, label, sources in CANDIDATES:
        saved = False
        last_err = ""
        for kind, target in sources:
            try:
                raw = fetch_bytes(kind, target)
                square = normalize_square(raw)
                out_path = OUT_DIR / out_name
                square.save(out_path, format="JPEG", quality=92, optimize=True)
                print(f"OK #{med_id:02d} {label} <- {kind}:{target} ({out_path.stat().st_size} B)")
                results.append((med_id, label, out_path))
                saved = True
                break
            except Exception as exc:
                last_err = f"{target}: {exc}"
        if not saved:
            print(f"FAIL #{med_id:02d} {label}: {last_err}", file=sys.stderr)
            failures.append((med_id, label, last_err))

    if results:
        build_contact_sheets(results)
    print(f"\nDone: {len(results)}/{len(CANDIDATES)} real photos prepared, {len(failures)} failures.")
    if failures:
        sys.exit(1)


if __name__ == "__main__":
    main()
