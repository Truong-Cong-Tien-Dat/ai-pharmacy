"""Sinh dữ liệu đơn thuốc giả (mục 42-44).

Mục đích:
1. Test end-to-end luồng upload -> AI -> matching -> draft order.
2. Chuẩn bị dataset train YOLO/OCR mà không phải gán nhãn thủ công
   (mục 42: Synthetic Data giảm công sức gán nhãn).

Generator tự sinh cả ảnh lẫn label (mục 44), nên không cần ngồi gán tay.

Chạy:
    python -m app.synthetic --count 50 --out ../data/synthetic
"""

from __future__ import annotations

import argparse
import json
import random
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# Danh sách thuốc mẫu, bám theo seed data trong db/seed.sql.
# Nhờ vậy ảnh sinh ra khớp được với kho thuốc thật -> matching hoạt động
# đúng như trên đơn thật.
SAMPLE_MEDICINES = [
    ("Paracetamol Stella 500mg", "Stella", 40000),
    ("Panadol Extra 500mg", "Panadol", 35000),
    ("Amoxicillin ABC 500mg", "ABC", 62000),
    ("Amoxicillin XYZ 500mg", "XYZ", 58000),
    ("Augmentin 625mg", "GSK", 145000),
    ("Azithromycin 500mg", "Zithromax", 98000),
    ("Vitamin C Stella 500mg", "Stella", 35000),
    ("Vitamin C 1000mg Effervescent", "C Eff", 48000),
    ("Loratadine 10mg", "Claritin", 33000),
    ("Cetirizine 10mg", "Zyrtec", 27000),
    ("Amlodipine 5mg", "Norvasc", 56000),
    ("Losartan 50mg", "Cozaar", 72000),
    ("Omeprazole 20mg", "Prilosec", 45000),
    ("Salbutamol inhaler", "Ventolin", 89000),
]

DOCTOR_NAMES = [
    "Nguyễn Văn An",
    "Trần Thị Bình",
    "Lê Quốc Cường",
    "Phạm Thu Dung",
    "Hoàng Minh Đức",
]

UNITS = ["hộp", "viên", "vỉ", "tuýp", "chai"]


@dataclass
class PrescriptionRow:
    """Một dòng thuốc trong đơn giả."""

    text: str
    quantity: int
    bbox: tuple[int, int, int, int]  # bbox cho label YOLO
    medicine_name: str


@dataclass
class SyntheticPrescription:
    """Một ảnh đơn thuốc giả kèm label."""

    image: Image.Image
    rows: list[PrescriptionRow] = field(default_factory=list)

    def yolo_labels(self) -> list[str]:
        """Label YOLO: class_id center_x center_y width height (đã chuẩn hoá).

        Chỉ dùng 1 class `medicine_row` — theo Hướng B của mục 40:
        detect theo từng dòng rồi OCR cả dòng, giảm lỗi ghép nhầm
        số lượng giữa dòng.
        """
        width, height = self.image.size
        lines = []
        for row in self.rows:
            x1, y1, x2, y2 = row.bbox
            cx = ((x1 + x2) / 2) / width
            cy = ((y1 + y2) / 2) / height
            w = (x2 - x1) / width
            h = (y2 - y1) / height
            lines.append(f"0 {cx:.6f} {cy:.6f} {w:.6f} {h:.6f}")
        return lines

    def ocr_annotations(self) -> list[dict]:
        """Label OCR: text + bbox tương ứng."""
        return [
            {"text": row.text, "bbox": list(row.bbox), "medicine": row.medicine_name}
            for row in self.rows
        ]


def _load_fonts() -> list[ImageFont.FreeTypeFont]:
    """Nạp nhiều font để ảnh sinh ra đa dạng (mục 43)."""
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "C:/Windows/Fonts/arial.ttf",
    ]

    fonts = []
    for path in candidates:
        try:
            fonts.append(ImageFont.truetype(path, 22))
        except OSError:
            continue

    if not fonts:
        # Không có font nào -> dùng font mặc định của Pillow.
        fonts.append(ImageFont.load_default())
    return fonts


def generate_prescription(
    rng: random.Random,
    fonts: list[ImageFont.FreeTypeFont],
    num_rows: int | None = None,
) -> SyntheticPrescription:
    """Sinh một ảnh đơn thuốc giả kèm label dòng."""
    num_rows = num_rows or rng.randint(2, 5)
    picked = rng.sample(SAMPLE_MEDICINES, k=min(num_rows, len(SAMPLE_MEDICINES)))

    font = rng.choice(fonts)
    title_font = rng.choice(fonts)

    width = rng.choice([700, 800, 900])
    margin = 40
    line_height = rng.randint(38, 52)

    # Chiều cao tính trước để cấp phông canvas vừa đủ.
    header_height = 170
    height = header_height + line_height * num_rows + margin * 2

    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)

    # --- Phần đầu đơn -------------------------------------------------------
    y = margin
    draw.text((margin, y), "ĐƠN THUỐC", fill="black", font=title_font)
    y += 40

    doctor = rng.choice(DOCTOR_NAMES)
    draw.text((margin, y), f"Bác sĩ: {doctor}", fill="black", font=font)
    y += 26

    draw.text(
        (margin, y),
        f"Ngày: {rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{rng.randint(2024, 2026)}",
        fill="black",
        font=font,
    )
    y += 26

    draw.text(
        (margin, y),
        f"Chẩn đoán: {rng.choice(['Viêm đường hô hấp', 'Đau đầu', 'Sốt', 'Cảm cúm'])}",
        fill="black",
        font=font,
    )
    y = header_height

    # --- Bảng thuốc --------------------------------------------------------
    rows: list[PrescriptionRow] = []

    for index, (name, _brand, _price) in enumerate(picked, start=1):
        quantity = rng.randint(1, 30)
        unit = rng.choice(UNITS)

        # Cách viết số lượng đa dạng để parser phải xử lý nhiều kiểu.
        style = rng.random()
        if style < 0.45:
            line_text = f"{index}. {name}"
            quantity_text = f"SL: {quantity}"
        elif style < 0.75:
            line_text = f"{index}. {name}"
            quantity_text = f"{quantity} {unit}"
        else:
            line_text = f"{index}. {name}"
            quantity_text = f"Số lượng: {quantity}"

        # Vẽ tên thuốc (trái) và số lượng (phải).
        draw.text((margin, y), line_text, fill="black", font=font)
        qty_bbox = draw.textbbox((0, 0), quantity_text, font=font)
        qty_width = qty_bbox[2] - qty_bbox[0]
        draw.text(
            (width - margin - qty_width, y),
            quantity_text,
            fill="black",
            font=font,
        )

        name_bbox = draw.textbbox((margin, y), line_text, font=font)
        rows.append(
            PrescriptionRow(
                text=f"{line_text} {quantity_text}",
                quantity=quantity,
                bbox=(
                    margin - 4,
                    name_bbox[1] - 4,
                    width - margin + 4,
                    name_bbox[3] + 4,
                ),
                medicine_name=name,
            )
        )

        y += line_height

        # Kẻ đường phân cách giữa các dòng, giống đơn thuốc thật.
        if index < num_rows:
            draw.line([(margin, y - 8), (width - margin, y - 8)], fill="gray", width=1)

    return SyntheticPrescription(image=image, rows=rows)


def apply_augmentation(
    image: Image.Image, rng: random.Random
) -> Image.Image:
    """Augmentation giống mục 43: blur, rotation, brightness, noise."""
    from PIL import ImageEnhance, ImageFilter

    result = image

    # Nghiêng nhẹ để mô phỏng ảnh chụp tay.
    angle = rng.uniform(-3, 3)
    if abs(angle) > 0.3:
        result = result.rotate(
            angle, resample=Image.BICUBIC, expand=False, fillcolor="white"
        )

    # Đổi độ sáng/tương phản.
    if rng.random() < 0.5:
        result = ImageEnhance.Brightness(result).enhance(rng.uniform(0.8, 1.2))
    if rng.random() < 0.3:
        result = ImageEnhance.Contrast(result).enhance(rng.uniform(0.85, 1.15))

    # Làm mờ nhẹ.
    if rng.random() < 0.3:
        result = result.filter(ImageFilter.GaussianBlur(radius=rng.uniform(0.3, 1.0)))

    return result


def generate_dataset(count: int, output_dir: Path, seed: int = 42) -> None:
    rng = random.Random(seed)
    fonts = _load_fonts()

    images_dir = output_dir / "images"
    labels_dir = output_dir / "labels"
    images_dir.mkdir(parents=True, exist_ok=True)
    labels_dir.mkdir(parents=True, exist_ok=True)

    annotations = []

    for index in range(count):
        prescription = generate_prescription(rng, fonts)
        image = apply_augmentation(prescription.image, rng)

        name = f"rx_{index:05d}"
        image_path = images_dir / f"{name}.jpg"
        image.save(image_path, "JPEG", quality=88)

        # Label YOLO (mục 44).
        label_path = labels_dir / f"{name}.txt"
        label_path.write_text(
            "\n".join(prescription.yolo_labels()) + "\n", encoding="utf-8"
        )

        annotations.append(
            {
                "image": image_path.name,
                "rows": prescription.ocr_annotations(),
            }
        )

        if (index + 1) % 10 == 0:
            print(f"  Đã sinh {index + 1}/{count} ảnh...")

    # File label tổng hợp cho OCR.
    ocr_file = output_dir / "ocr_annotations.json"
    ocr_file.write_text(
        json.dumps(annotations, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    # File data.yaml cho ultralytics train.
    yaml_file = output_dir / "data.yaml"
    yaml_file.write_text(
        "# Dataset sinh tự động cho YOLO detect dòng thuốc (mục 44)\n"
        "path: .\n"
        "train: images\n"
        "val: images\n"
        "\n"
        "names:\n"
        "  0: medicine_row\n",
        encoding="utf-8",
    )

    print(f"\nHoàn tất {count} ảnh trong {output_dir}")
    print(f"  Ảnh     : {images_dir}")
    print(f"  YOLO lbl: {labels_dir}")
    print(f"  OCR lbl : {ocr_file}")
    print(f"  Cấu hình: {yaml_file}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Sinh dữ liệu đơn thuốc giả")
    parser.add_argument("--count", type=int, default=50, help="Số ảnh cần sinh")
    parser.add_argument(
        "--out", type=Path, default=Path("data/synthetic"), help="Thư mục output"
    )
    parser.add_argument("--seed", type=int, default=42, help="Random seed để tái lập")
    args = parser.parse_args()

    generate_dataset(args.count, args.out, args.seed)


if __name__ == "__main__":
    main()
