"""Sinh, tách tập không rò rỉ và kiểm tra dataset đơn thuốc in máy (Phase 4.2–4.4).

Mục tiêu:
1. Sinh đơn thuốc in máy Việt Nam sát thực tế với 5 bố cục đa dạng (gồm
   `single_line_table` ngang 1 dòng, bảng kẻ ô, bảng không kẻ ô, danh sách
   phòng khám, mẫu tách dòng số lượng), tên thuốc/biệt dược Việt Nam (bao gồm
   đủ 24 thuốc trong `db/seed.sql`) và số lượng hợp lệ theo đơn vị tính.
2. Phân tách chặt chẽ nhóm tên thuốc, phòng khám, bác sĩ, bệnh nhân, chẩn đoán
   và mẫu câu cách dùng giữa `train` / `val` / `test` để chống rò rỉ dữ liệu.
3. Tạo hiệu ứng camera chân thực (~65% mẫu) kèm tính lại chính xác tọa độ
   bounding box và kiểm tra toàn vẹn (0 ảnh hỏng, 0 bbox lệch/rỗng, 0 trùng lặp).

Chạy sinh dataset v1:
    python3 -m app.synthetic --dataset-v1 --out data/dataset_v1
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import random
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

# Giữ nguyên cấu trúc 3-tuple và tên trong `db/seed.sql` cho `test_integration.py`.
SAMPLE_MEDICINES: list[tuple[str, str, int]] = [
    ("Paracetamol Stella 500mg", "Stella", 40000),
    ("Panadol Extra 500mg", "Panadol", 35000),
    ("Paracetamol 650mg Effervescent", "Oxypara", 45000),
    ("Amoxicillin ABC 500mg", "ABC", 62000),
    ("Amoxicillin XYZ 500mg", "XYZ", 58000),
    ("Augmentin 625mg", "GSK", 145000),
    ("Azithromycin 500mg", "Zithromax", 98000),
    ("Vitamin C Stella 500mg", "Stella", 35000),
    ("Vitamin C 1000mg Effervescent", "C Eff", 48000),
    ("Vitamin B1 100mg", "B1", 25000),
    ("Canxi + Vitamin D", "Osteo", 79000),
    ("Paracetamol Sirup 60ml", "Stella", 38000),
    ("Men tiêu hóa Imodium", "Imodium", 42000),
    ("Gastrolyt-M", "Dom pharm", 29000),
    ("Loratadine 10mg", "Claritin", 33000),
    ("Cetirizine 10mg", "Zyrtec", 27000),
    ("Amlodipine 5mg", "Norvasc", 56000),
    ("Losartan 50mg", "Cozaar", 72000),
    ("Nước mắt nhân tạo", "Refresh", 45000),
    ("Xịt mũi Fluticasone", "Flonase", 89000),
    ("Omeprazole 20mg", "Prilosec", 45000),
    ("Salbutamol inhaler", "Ventolin", 89000),
]

# Giới hạn số lượng cấp phát hợp lý theo đúng đơn vị bán.
UNIT_QUANTITY_RANGES: dict[str, tuple[int, int]] = {
    "Viên": (4, 60),
    "Vỉ": (1, 6),
    "Hộp": (1, 3),
    "Ống": (5, 30),
    "Chai": (1, 3),
    "Lọ": (1, 3),
    "Bình": (1, 3),
    "Tuýp": (1, 3),
    "Gói": (5, 30),
}


@dataclass(frozen=True)
class MedicineCatalogSpec:
    """Thông tin chuẩn hóa cho một mục thuốc trên đơn thuốc thực tế."""

    name: str
    strength: str | None
    units: tuple[str, ...]
    usages: tuple[str, ...]
    seed_id: int | None = None


# 44 thuốc thực tế Việt Nam (bao gồm đủ 24 thuốc seed DB, thay tên giả ABC/XYZ
# bằng Amoxicillin Domesco 500mg và Amoxicillin Imexpharm 500mg), tách rời hoàn toàn
# thành 3 nhóm riêng biệt cho train (24), val (10) và test (10) -> zero leakage.
TRAIN_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    MedicineCatalogSpec(
        "Paracetamol Stella 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        (
            "Ngày uống 2 lần, mỗi lần 1 viên sau ăn",
            "Uống 1v/lần khi sốt >= 38.5°C, cách 4-6h",
            "Sáng 1v tối 1v",
        ),
        seed_id=1,
    ),
    MedicineCatalogSpec(
        "Paracetamol 650mg Effervescent",
        "650mg",
        ("Viên", "Hộp"),
        (
            "Hòa tan 1 viên vào 200ml nước, uống khi sốt",
            "Ngày 2 lần, mỗi lần 1v sủi",
        ),
        seed_id=3,
    ),
    MedicineCatalogSpec(
        "Amoxicillin Domesco 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        (
            "Ngày uống 3 lần, mỗi lần 1 viên cách 8 giờ",
            "Uống 1v/lần x 3 lần/ngày sau ăn",
        ),
        seed_id=4,
    ),
    MedicineCatalogSpec(
        "Azithromycin 500mg",
        "500mg",
        ("Viên", "Hộp"),
        (
            "Uống 1v/lần/ngày trước ăn 1 giờ",
            "Ngày uống 1 lần, mỗi lần 1 viên",
        ),
        seed_id=7,
    ),
    MedicineCatalogSpec(
        "Vitamin C Stella 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v buổi sáng sau ăn", "Ngày 1 lần 1 viên"),
        seed_id=8,
    ),
    MedicineCatalogSpec(
        "Vitamin B1 100mg",
        "100mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Ngày uống 2 lần, mỗi lần 1 viên", "Sáng 1v tối 1v"),
        seed_id=10,
    ),
    MedicineCatalogSpec(
        "Siro ho bổ phế",
        None,
        ("Chai", "Lọ"),
        ("Uống 10ml/lần x 3 lần/ngày sau ăn", "Ngày uống 3 lần mỗi lần 10ml"),
        seed_id=12,
    ),
    MedicineCatalogSpec(
        "Nước súc miệng Vitas",
        None,
        ("Chai", "Lọ"),
        ("Súc miệng 15ml sau đánh răng sáng và tối", "Ngày súc 2-3 lần"),
        seed_id=14,
    ),
    MedicineCatalogSpec(
        "Men tiêu hóa Imodium",
        None,
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v sau mỗi lần đi lỏng, tối đa 4v/ngày", "1v/lần khi tiêu chảy"),
        seed_id=15,
    ),
    MedicineCatalogSpec(
        "Loratadine 10mg",
        "10mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v/ngày vào buổi tối", "Tối 1 viên trước ngủ"),
        seed_id=17,
    ),
    MedicineCatalogSpec(
        "Amlodipine 5mg",
        "5mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v buổi sáng hằng ngày", "Sáng 1v cố định giờ"),
        seed_id=19,
    ),
    MedicineCatalogSpec(
        "Omeprazole 20mg",
        "20mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v trước ăn sáng 30 phút", "Sáng 1v lúc bụng đói"),
        seed_id=23,
    ),
    MedicineCatalogSpec(
        "Efferalgan 500mg",
        "500mg",
        ("Viên", "Tuýp", "Hộp"),
        ("Pha 1v sủi với nước lọc khi sốt cao", "Uống 1v/lần khi đau hoặc sốt"),
    ),
    MedicineCatalogSpec(
        "Hapacol Extra 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Ngày uống 2 lần, mỗi lần 1v sau ăn", "Sáng 1v tối 1v"),
    ),
    MedicineCatalogSpec(
        "Klamentin 875/125mg",
        "875mg",
        ("Viên", "Hộp"),
        ("Uống 1v/lần x 2 lần/ngày ngay đầu bữa ăn", "Sáng 1v chiều 1v"),
    ),
    MedicineCatalogSpec(
        "Cefuroxim 500mg Stada",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Ngày uống 2 lần, mỗi lần 1 viên sau ăn", "Sáng 1v tối 1v trong 7 ngày"),
    ),
    MedicineCatalogSpec(
        "Telfast HD 180mg",
        "180mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v/ngày buổi sáng", "Ngày 1 lần 1 viên"),
    ),
    MedicineCatalogSpec(
        "Nexium Mups 40mg",
        "40mg",
        ("Viên", "Hộp"),
        ("Uống 1v trước ăn sáng 30 phút", "Sáng 1v"),
    ),
    MedicineCatalogSpec(
        "Smecta 3g",
        "3g",
        ("Gói", "Hộp"),
        ("Pha 1 gói với 50ml nước, ngày 3 lần", "Uống 1 gói/lần x 3 lần/ngày"),
    ),
    MedicineCatalogSpec(
        "Enterogermina 2 tỷ/5ml",
        None,
        ("Hộp", "Lọ"),
        ("Uống 1 ống/lần x 2 lần/ngày", "Sáng 1 ống chiều 1 ống"),
    ),
    MedicineCatalogSpec(
        "Berberin 100mg",
        "100mg",
        ("Viên", "Lọ", "Hộp"),
        ("Ngày uống 2 lần, mỗi lần 2 viên sau ăn", "Sáng 2v tối 2v"),
    ),
    MedicineCatalogSpec(
        "Clorpheniramin 4mg",
        "4mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v buổi tối trước ngủ", "Tối 1 viên"),
    ),
    MedicineCatalogSpec(
        "Concor 5mg",
        "5mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v mỗi sáng sau ăn", "Sáng 1v"),
    ),
    MedicineCatalogSpec(
        "Glucophage 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v sau ăn tối", "Ngày 1 lần 1 viên cùng bữa ăn"),
    ),
)

VAL_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    MedicineCatalogSpec(
        "Panadol Extra 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v khi đau đầu hoặc sốt", "Ngày uống 2 lần, mỗi lần 1 viên"),
        seed_id=2,
    ),
    MedicineCatalogSpec(
        "Amoxicillin Imexpharm 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Sáng 1v trưa 1v chiều 1v sau ăn", "Uống 1v/lần x 3 lần/ngày"),
        seed_id=5,
    ),
    MedicineCatalogSpec(
        "Vitamin C 1000mg Effervescent",
        "1000mg",
        ("Tuýp", "Viên", "Hộp"),
        ("Pha 1v với 200ml nước uống buổi sáng", "Sáng 1v sủi"),
        seed_id=9,
    ),
    MedicineCatalogSpec(
        "Paracetamol Sirup 60ml",
        "60ml",
        ("Chai", "Lọ"),
        ("Uống 5ml/lần khi sốt trên 38.5°C", "Cách 4-6 giờ uống 1 lần khi sốt"),
        seed_id=13,
    ),
    MedicineCatalogSpec(
        "Gastrolyt-M",
        None,
        ("Gói", "Hộp"),
        ("Hòa 1 gói với 200ml nước đun sôi để nguội", "Uống từng ngụm sau mỗi lần đi lỏng"),
        seed_id=16,
    ),
    MedicineCatalogSpec(
        "Xịt mũi Fluticasone",
        None,
        ("Chai", "Lọ", "Hộp"),
        ("Xịt mỗi bên mũi 1-2 nhát buổi sáng", "Ngày xịt 1 lần vào buổi sáng"),
        seed_id=22,
    ),
    MedicineCatalogSpec(
        "Zinnat 500mg",
        "500mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Sáng 1v tối 1v ngay sau ăn", "Ngày uống 2 lần, mỗi lần 1 viên"),
    ),
    MedicineCatalogSpec(
        "Aerius 5mg",
        "5mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v/ngày không phụ thuộc bữa ăn", "Tối 1v"),
    ),
    MedicineCatalogSpec(
        "Oresol 245",
        None,
        ("Gói", "Hộp"),
        ("Pha 1 gói trong 200ml nước sôi để nguội, uống bù nước", "Uống theo nhu cầu bù điện giải"),
    ),
    MedicineCatalogSpec(
        "Crestor 10mg",
        "10mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v buổi tối hằng ngày", "Tối 1v"),
    ),
)

TEST_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    MedicineCatalogSpec(
        "Augmentin 625mg",
        "625mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Sáng 1v tối 1v ngay đầu bữa ăn", "Ngày uống 2 lần, mỗi lần 1 viên"),
        seed_id=6,
    ),
    MedicineCatalogSpec(
        "Canxi + Vitamin D",
        None,
        ("Viên", "Lọ", "Hộp"),
        ("Uống 1v buổi sáng với nhiều nước", "Sáng 1 viên sau ăn"),
        seed_id=11,
    ),
    MedicineCatalogSpec(
        "Cetirizine 10mg",
        "10mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v/lần trước ngủ", "Tối 1 viên"),
        seed_id=18,
    ),
    MedicineCatalogSpec(
        "Losartan 50mg",
        "50mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v buổi sáng hằng ngày", "Sáng 1v cố định giờ"),
        seed_id=20,
    ),
    MedicineCatalogSpec(
        "Nước mắt nhân tạo",
        None,
        ("Chai", "Lọ"),
        ("Nhỏ mỗi bên mắt 1-2 giọt, ngày 3-4 lần", "Nhỏ mắt 3 lần/ngày"),
        seed_id=21,
    ),
    MedicineCatalogSpec(
        "Salbutamol inhaler",
        None,
        ("Bình", "Hộp"),
        ("Xịt 1-2 nhát khi khó thở, cách tối thiểu 4 giờ", "Xịt 1 nhát khi lên cơn hen"),
        seed_id=24,
    ),
    MedicineCatalogSpec(
        "Hapacol 650mg",
        "650mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Uống 1v/lần khi sốt, cách 6 giờ", "Ngày uống 2-3 lần mỗi lần 1v"),
    ),
    MedicineCatalogSpec(
        "Cefixim 200mg",
        "200mg",
        ("Viên", "Vỉ", "Hộp"),
        ("Sáng 1v tối 1v sau ăn", "Ngày 2 lần, mỗi lần 1 viên"),
    ),
    MedicineCatalogSpec(
        "Gaviscon",
        None,
        ("Gói", "Hộp"),
        ("Uống 1 gói sau ăn và trước ngủ", "Ngày uống 2-3 gói sau bữa ăn"),
    ),
    MedicineCatalogSpec(
        "Coversyl 5mg",
        "5mg",
        ("Viên", "Lọ", "Hộp"),
        ("Uống 1v vào buổi sáng trước ăn", "Sáng 1v"),
    ),
)

ALL_REALISTIC_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    TRAIN_MEDICINES + VAL_MEDICINES + TEST_MEDICINES
)


@dataclass(frozen=True)
class SplitTemplatePool:
    """Nhóm metadata và template tách biệt hoàn toàn cho mỗi split."""

    split_name: str
    medicines: tuple[MedicineCatalogSpec, ...]
    clinics: tuple[str, ...]
    doctors: tuple[str, ...]
    patients: tuple[str, ...]
    diagnoses: tuple[str, ...]
    usage_prefixes: tuple[str, ...]
    footer_notes: tuple[str, ...]


SPLIT_POOLS: dict[str, SplitTemplatePool] = {
    "train": SplitTemplatePool(
        split_name="train",
        medicines=TRAIN_MEDICINES,
        clinics=(
            "PHÒNG KHÁM ĐA KHOA AN TÂM",
            "TRẠM Y TẾ PHƯỜNG BẾN NGHÉ",
            "PHÒNG KHÁM NỘI TỔNG HỢP MINH KHAI",
            "BỆNH VIỆN ĐA KHOA KHU VỰC TÂN BÌNH",
        ),
        doctors=(
            "BS. Nguyễn Văn An",
            "BS.CKI Trần Thị Bình",
            "ThS.BS Lê Quốc Cường",
            "BS. Phạm Thu Dung",
        ),
        patients=(
            "Nguyễn Minh Tuấn",
            "Trần Ngọc Hà",
            "Lê Hoàng Nam",
            "Phạm Thị Lan Anh",
            "Vũ Đình Khôi",
            "Đỗ Thùy Trang",
        ),
        diagnoses=(
            "Viêm đường hô hấp trên cấp",
            "Cảm cúm thông thường",
            "Viêm dạ dày tá tràng",
            "Tăng huyết áp độ 1",
        ),
        usage_prefixes=("Cách dùng: ", "HDSD: ", ""),
        footer_notes=("Lời dặn: Tái khám sau 7 ngày hoặc khi có dấu hiệu bất thường.",),
    ),
    "val": SplitTemplatePool(
        split_name="val",
        medicines=VAL_MEDICINES,
        clinics=(
            "PHÒNG KHÁM CHUYÊN KHOA HÔ HẤP HỒNG HÀ",
            "TRUNG TÂM Y KHOA GIA ĐỊNH",
        ),
        doctors=(
            "BS.CKII Hoàng Minh Đức",
            "BS. Võ Thanh Phong",
        ),
        patients=(
            "Bùi Quang Huy",
            "Đặng Mai Phương",
            "Ngô Xuân Trường",
            "Phan Thanh Thảo",
        ),
        diagnoses=(
            "Viêm mũi dị ứng quanh năm",
            "Sốt siêu vi / Đau đầu",
            "Rối loạn tiêu hóa cấp",
        ),
        usage_prefixes=("Liều dùng: ", ""),
        footer_notes=("Ghi chú: Dùng đúng liều bác sĩ kê, tái khám sau 5 ngày.",),
    ),
    "test": SplitTemplatePool(
        split_name="test",
        medicines=TEST_MEDICINES,
        clinics=(
            "PHÒNG KHÁM ĐA KHOA THÀNH CÔNG",
            "BỆNH VIỆN QUẬN PHÚ NHUẬN",
        ),
        doctors=(
            "ThS.BS Đinh Thị Thu Hà",
            "BS.CKI Trương Hoài Nam",
        ),
        patients=(
            "Huỳnh Bảo Ngọc",
            "Tô Đức Thắng",
            "Dương Gia Hân",
            "Lý Hoàng Phúc",
        ),
        diagnoses=(
            "Hen phế quản nhẹ / Khó thở",
            "Viêm xoang cấp / Dị ứng thời tiết",
            "Tăng huyết áp / Thiếu hụt canxi",
        ),
        usage_prefixes=("HD sử dụng: ", ""),
        footer_notes=("Lưu ý: Không tự ý ngưng thuốc khi chưa hỏi ý kiến bác sĩ.",),
    ),
}

DOCTOR_NAMES = list(SPLIT_POOLS["train"].doctors)
DIAGNOSES = list(SPLIT_POOLS["train"].diagnoses)
LEGACY_UNITS = ["hộp", "viên", "vỉ", "tuýp", "chai"]


# Nhóm thuốc đơn bệnh viện công Việt Nam (hoạt chất + biệt dược + hàm lượng dài),
# tách rời hoàn toàn giữa train (14 thuốc) và val (8 thuốc).
HOSPITAL_TRAIN_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    MedicineCatalogSpec(
        "Esomeprazole (Nexium Mups 40mg) 40mg",
        "40mg",
        ("Viên",),
        ("Ngày uống 01 viên (sáng) trước ăn 30 phút", "Sáng 01 viên trước ăn"),
    ),
    MedicineCatalogSpec(
        "Cefuroxim axetil (Zinnat 500mg Film-Coated) 500mg",
        "500mg",
        ("Viên",),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) sau ăn", "Uống 1v/lần x 2 lần/ngày sau ăn"),
    ),
    MedicineCatalogSpec(
        "Amoxicillin + Acid Clavulanic (Augmentin 1g) 1g",
        "1g",
        ("Viên", "Gói"),
        ("Ngày uống 02 lần, mỗi lần 01 gói (sáng - chiều) sau ăn", "Sáng 01 viên, chiều 01 viên ngay đầu bữa ăn"),
    ),
    MedicineCatalogSpec(
        "Bacillus clausii (Enterogermina 2 tỷ/5ml Oral) 5ml",
        "5ml",
        ("Ống",),
        ("Ngày uống 02 ống chia 2 (sáng - chiều) sau ăn", "Uống 01 ống/lần x 2 lần/ngày"),
    ),
    MedicineCatalogSpec(
        "Betahistine dihydrochloride (Betaserc 16mg) 16mg",
        "16mg",
        ("Viên",),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) sau ăn", "Sáng 01 viên, tối 01 viên"),
    ),
    MedicineCatalogSpec(
        "Trimebutine maleate (Debridat 100mg) 100mg",
        "100mg",
        ("Viên", "Gói"),
        ("Ngày uống 03 viên chia 3 lần trước ăn 15 phút", "Uống 01 gói x 2 lần/ngày trước ăn"),
    ),
    MedicineCatalogSpec(
        "Diosmectite (Smecta hương cam 3g) 3g",
        "3g",
        ("Gói",),
        ("Ngày uống 02 gói chia 2 (sáng - chiều) xa bữa ăn", "Pha 01 gói với 50ml nước uống sau tiêu chảy"),
    ),
    MedicineCatalogSpec(
        "Acetylcysteine (Acemuc 200mg) 200mg",
        "200mg",
        ("Gói", "Viên"),
        ("Ngày uống 02 gói chia 2 (sáng - chiều) sau ăn", "Hòa tan 01 gói với nước lọc ngày 2 lần"),
    ),
    MedicineCatalogSpec(
        "Rabeprazole sodium (Rabezol 20mg Enteric) 20mg",
        "20mg",
        ("Viên",),
        ("Ngày uống 01 viên vào buổi sáng trước ăn 30 phút", "Sáng 01 viên lúc bụng đói"),
    ),
    MedicineCatalogSpec(
        "Magnesi B6 + Calci gluconat (Mg-B6 Plus 10ml) 10ml",
        "10ml",
        ("Ống",),
        ("Ngày uống 02 ống chia 2 (sáng - chiều) sau ăn", "Uống 01 ống buổi sáng, 01 ống buổi chiều"),
    ),
    MedicineCatalogSpec(
        "Atorvastatin calcium (Lipitor 20mg) 20mg",
        "20mg",
        ("Viên",),
        ("Ngày uống 01 viên vào buổi tối sau ăn", "Tối 01 viên trước khi ngủ"),
    ),
    MedicineCatalogSpec(
        "Lisinopril dihydrate (Zestril 10mg) 10mg",
        "10mg",
        ("Viên",),
        ("Ngày uống 01 viên buổi sáng cùng thời điểm", "Sáng 01 viên"),
    ),
    MedicineCatalogSpec(
        "Ginkgo Biloba Extract (Tanakan 40mg) 40mg",
        "40mg",
        ("Viên", "Ống"),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) sau ăn", "Uống 01 ống/lần x 2 lần/ngày trong bữa ăn"),
    ),
    MedicineCatalogSpec(
        "Paracetamol + Tramadol (Ultracet 325/37.5mg) 325mg",
        "325mg",
        ("Viên",),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) khi đau", "Uống 01 viên sau ăn khi có cơn đau"),
    ),
)

HOSPITAL_VAL_MEDICINES: tuple[MedicineCatalogSpec, ...] = (
    MedicineCatalogSpec(
        "Cefpodoxime proxetil (Orelox 100mg) 100mg",
        "100mg",
        ("Viên", "Gói"),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) sau ăn", "Sáng 01 gói, chiều 01 gói sau ăn"),
    ),
    MedicineCatalogSpec(
        "Pantoprazole sodium (Controloc 40mg Gastro) 40mg",
        "40mg",
        ("Viên",),
        ("Ngày uống 01 viên buổi sáng trước ăn 30 phút", "Sáng 01 viên trước bữa ăn"),
    ),
    MedicineCatalogSpec(
        "Domperidone maleate (Motilium-M 10mg) 10mg",
        "10mg",
        ("Viên",),
        ("Ngày uống 02 viên chia 2 (sáng - chiều) trước ăn", "Uống 01 viên trước ăn 15 phút"),
    ),
    MedicineCatalogSpec(
        "Levocetirizine dihydrochloride (Xyzal 5mg) 5mg",
        "5mg",
        ("Viên",),
        ("Ngày uống 01 viên buổi tối trước khi ngủ", "Tối 01 viên"),
    ),
    MedicineCatalogSpec(
        "Racecadotril (Hidrasec 100mg Capsules) 100mg",
        "100mg",
        ("Viên", "Gói"),
        ("Ngày uống 03 viên chia 3 lần trước các bữa ăn", "Uống 01 gói x 2 lần/ngày sau ăn"),
    ),
    MedicineCatalogSpec(
        "L-Ornithin L-Aspartat (Hepa-Merz 3g Granules) 3g",
        "3g",
        ("Gói",),
        ("Ngày uống 02 gói chia 2 (sáng - chiều) sau ăn", "Pha 01 gói vào nước uống sau bữa ăn"),
    ),
    MedicineCatalogSpec(
        "Kẽm gluconat + Vitamin C (ZinC Plus Oral 10ml) 10ml",
        "10ml",
        ("Ống",),
        ("Ngày uống 01 ống buổi sáng sau ăn", "Sáng 01 ống, chiều 01 ống sau ăn"),
    ),
    MedicineCatalogSpec(
        "Valsartan + Hydrochlorothiazide (Co-Diovan 80mg) 80mg",
        "80mg",
        ("Viên",),
        ("Ngày uống 01 viên vào buổi sáng", "Sáng 01 viên sau ăn nhẹ"),
    ),
)

HOSPITAL_POOLS: dict[str, SplitTemplatePool] = {
    "train": SplitTemplatePool(
        split_name="hospital_train",
        medicines=HOSPITAL_TRAIN_MEDICINES,
        clinics=(
            "SỞ Y TẾ TP. ĐÀ NẴNG — BỆNH VIỆN ĐÀ NẴNG",
            "BỆNH VIỆN TRUNG ƯƠNG HUẾ — KHOA KHÁM BỆNH",
            "BỆNH VIỆN ĐA KHOA TỈNH KHÁNH HÒA",
            "BỆNH VIỆN ĐA KHOA KHU VỰC QUẢNG NAM",
        ),
        doctors=(
            "BS.CKII Lê Quang Minh",
            "ThS.BS Võ Thị Thu Trang",
            "BS.CKI Phan Đình Quân",
        ),
        patients=(
            "Nguyễn Thị Bích Ngọc",
            "Trần Văn Hùng",
            "Lê Hữu Phước",
            "Phạm Thị Mỹ Lệ",
        ),
        diagnoses=(
            "Bệnh trào ngược dạ dày - thực quản / Rối loạn tiêu hóa",
            "Viêm phế quản cấp / Tăng huyết áp vô căn",
            "Đau thần kinh ngoại biên / Thiếu hụt khoáng chất",
        ),
        usage_prefixes=("", "Cách dùng: "),
        footer_notes=("Lời dặn: Tái khám theo hẹn, mang theo toa thuốc này khi đến khám.",),
    ),
    "val": SplitTemplatePool(
        split_name="hospital_val",
        medicines=HOSPITAL_VAL_MEDICINES,
        clinics=(
            "BỆNH VIỆN NHÂN DÂN GIA ĐỊNH — KHOA NỘI",
            "BỆNH VIỆN BÌNH DÂN — ĐƠN THUỐC NGOẠI TRÚ",
        ),
        doctors=(
            "BS.CKII Đặng Ngọc Sơn",
            "ThS.BS Tạ Minh Hiếu",
        ),
        patients=(
            "Huỳnh Văn Tấn",
            "Ngô Thị Kim Liên",
            "Đỗ Thanh Phong",
        ),
        diagnoses=(
            "Viêm dạ dày cấp / Dị ứng thời tiết",
            "Rối loạn lipid máu / Tăng huyết áp độ 2",
        ),
        usage_prefixes=("", "HDSD: "),
        footer_notes=("Ghi chú: Đọc kỹ hướng dẫn trước khi dùng, liên hệ bác sĩ nếu có tác dụng phụ.",),
    ),
}


@dataclass
class FontFamilySet:
    """Bộ font cùng family hỗ trợ đầy đủ tiếng Việt."""

    name: str
    regular: ImageFont.FreeTypeFont
    bold: ImageFont.FreeTypeFont
    title: ImageFont.FreeTypeFont
    small: ImageFont.FreeTypeFont


@dataclass
class PrescriptionRow:
    """Một mục thuốc (`medicine_row`) trên đơn kèm nhãn ground truth."""

    text: str
    quantity: int | None
    bbox: tuple[int, int, int, int]
    medicine_name: str
    strength: str | None = None
    unit: str | None = None
    lines: list[str] = field(default_factory=list)
    raw_text: str = ""
    row_id: str = ""

    def to_ocr_annotation(
        self,
        index: int,
        *,
        layout: str | None = None,
        font_name: str | None = None,
    ) -> dict:
        resolved_id = self.row_id or f"row_{index:03d}"
        resolved_lines = self.lines if self.lines else [self.text]
        resolved_raw = self.raw_text or "\n".join(resolved_lines)
        resolved_unit = self.unit if self.quantity is not None else None
        out = {
            "row_id": resolved_id,
            "bbox": list(self.bbox),
            "lines": resolved_lines,
            "name": self.medicine_name,
            "strength": self.strength,
            "quantity": self.quantity,
            "unit": resolved_unit,
            "raw_text": resolved_raw,
            "ground_truth": {
                "name": self.medicine_name,
                "strength": self.strength,
                "quantity": self.quantity,
                "unit": resolved_unit,
            },
            "text": self.text,
            "medicine": self.medicine_name,
        }
        if layout is not None:
            out["layout"] = layout
        if font_name is not None:
            out["font"] = font_name
        return out


@dataclass
class SyntheticPrescription:
    """Một ảnh đơn thuốc tổng hợp kèm toàn bộ nhãn YOLO và OCR/Parser."""

    image: Image.Image
    rows: list[PrescriptionRow] = field(default_factory=list)
    layout: str = "legacy"
    meta: dict = field(default_factory=dict)

    def yolo_labels(self) -> list[str]:
        width, height = self.image.size
        lines = []
        for row in self.rows:
            x1, y1, x2, y2 = row.bbox
            cx = ((x1 + x2) / 2.0) / width
            cy = ((y1 + y2) / 2.0) / height
            w = (x2 - x1) / width
            h = (y2 - y1) / height
            lines.append(f"0 {cx:.6f} {cy:.6f} {w:.6f} {h:.6f}")
        return lines

    def ocr_annotations(self) -> list[dict]:
        font_name = self.meta.get("font")
        return [
            row.to_ocr_annotation(idx, layout=self.layout, font_name=font_name)
            for idx, row in enumerate(self.rows, start=1)
        ]


def _load_font_families() -> list[FontFamilySet]:
    """Tải các bộ font tiếng Việt trên hệ thống và trong `app/assets/fonts/`."""
    repo_fonts = Path(__file__).resolve().parent.parent.parent / "app" / "assets" / "fonts"
    candidates = [
        (
            "BeVietnamPro",
            str(repo_fonts / "BeVietnamPro-Regular.ttf"),
            str(repo_fonts / "BeVietnamPro-Bold.ttf"),
        ),
        (
            "DejaVuSans",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        ),
        (
            "LiberationSans",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        ),
        (
            "LiberationSerif",
            "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf",
        ),
        (
            "NotoSans",
            "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
            "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
        ),
        (
            "NotoSerif",
            "/usr/share/fonts/truetype/noto/NotoSerif-Regular.ttf",
            "/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf",
        ),
        (
            "FreeSans",
            "/usr/share/fonts/truetype/freefont/FreeSans.ttf",
            "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
        ),
    ]

    families: list[FontFamilySet] = []
    for label, reg_path, bold_path in candidates:
        try:
            families.append(
                FontFamilySet(
                    name=label,
                    regular=ImageFont.truetype(reg_path, 20),
                    bold=ImageFont.truetype(bold_path, 20),
                    title=ImageFont.truetype(bold_path, 25),
                    small=ImageFont.truetype(reg_path, 16),
                )
            )
        except OSError:
            continue

    if not families:
        default = ImageFont.load_default()
        families.append(
            FontFamilySet(
                name="Default",
                regular=default,
                bold=default,
                title=default,
                small=default,
            )
        )
    return families


def _load_fonts() -> list[ImageFont.FreeTypeFont]:
    """Giữ API cũ cho test_integration.py."""
    return [family.regular for family in _load_font_families()]


def _wrap_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    max_width: int,
) -> list[str]:
    words = text.split()
    if not words:
        return []
    lines: list[str] = []
    current = words[0]
    for word in words[1:]:
        candidate = f"{current} {word}"
        box = draw.textbbox((0, 0), candidate, font=font)
        if (box[2] - box[0]) <= max_width:
            current = candidate
        else:
            lines.append(current)
            current = word
    lines.append(current)
    return lines


def _generate_legacy_prescription(
    rng: random.Random,
    fonts: list[ImageFont.FreeTypeFont],
    num_rows: int | None = None,
) -> SyntheticPrescription:
    """Layout đơn giản tương thích ngược cho `test_integration.py`."""
    num_rows = num_rows or rng.randint(2, 5)
    picked = rng.sample(SAMPLE_MEDICINES, k=min(num_rows, len(SAMPLE_MEDICINES)))

    font = rng.choice(fonts)
    title_font = rng.choice(fonts)

    width = rng.choice([700, 800, 900])
    margin = 40
    line_height = rng.randint(38, 52)
    header_height = 170
    height = header_height + line_height * num_rows + margin * 2

    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)

    y = margin
    draw.text((margin, y), "ĐƠN THUỐC", fill="black", font=title_font)
    y += 40
    draw.text((margin, y), f"Bác sĩ: {rng.choice(DOCTOR_NAMES)}", fill="black", font=font)
    y += 26
    draw.text(
        (margin, y),
        f"Ngày: {rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{rng.randint(2024, 2026)}",
        fill="black",
        font=font,
    )
    y += 26
    draw.text((margin, y), f"Chẩn đoán: {rng.choice(DIAGNOSES)}", fill="black", font=font)
    y = header_height

    rows: list[PrescriptionRow] = []
    for index, (name, _brand, _price) in enumerate(picked, start=1):
        quantity = rng.randint(1, 30)
        unit = rng.choice(LEGACY_UNITS)

        style = rng.random()
        if style < 0.45:
            line_text = f"{index}. {name}"
            quantity_text = f"SL: {quantity}"
            resolved_unit = None
        elif style < 0.75:
            line_text = f"{index}. {name}"
            quantity_text = f"{quantity} {unit}"
            resolved_unit = unit
        else:
            line_text = f"{index}. {name}"
            quantity_text = f"Số lượng: {quantity}"
            resolved_unit = None

        draw.text((margin, y), line_text, fill="black", font=font)
        qty_bbox = draw.textbbox((0, 0), quantity_text, font=font)
        qty_width = qty_bbox[2] - qty_bbox[0]
        qty_x = width - margin - qty_width
        draw.text((qty_x, y), quantity_text, fill="black", font=font)

        name_bbox = draw.textbbox((margin, y), line_text, font=font)
        qty_abs_bbox = draw.textbbox((qty_x, y), quantity_text, font=font)
        row_text = f"{line_text} {quantity_text}"
        rows.append(
            PrescriptionRow(
                text=row_text,
                quantity=quantity,
                bbox=(
                    max(0, min(name_bbox[0], qty_abs_bbox[0]) - 4),
                    max(0, min(name_bbox[1], qty_abs_bbox[1]) - 4),
                    min(width, max(name_bbox[2], qty_abs_bbox[2]) + 4),
                    min(height, max(name_bbox[3], qty_abs_bbox[3]) + 4),
                ),
                medicine_name=name,
                unit=resolved_unit,
                lines=[line_text, quantity_text],
                raw_text=row_text,
                row_id=f"row_{index:03d}",
            )
        )
        y += line_height
        if index < num_rows:
            draw.line([(margin, y - 8), (width - margin, y - 8)], fill="gray", width=1)

    return SyntheticPrescription(image=image, rows=rows, layout="legacy")


ALL_LAYOUTS = (
    "table_bordered",
    "table_borderless",
    "clinic_list",
    "multiline_split",
    "single_line_table",
)


def _sample_unit_quantity(rng: random.Random, spec: MedicineCatalogSpec) -> tuple[int, str]:
    unit = rng.choice(spec.units)
    low, high = UNIT_QUANTITY_RANGES[unit]
    return rng.randint(low, high), unit


def generate_realistic_prescription(
    rng: random.Random,
    families: list[FontFamilySet],
    num_rows: int | None = None,
    layout: str | None = None,
    pool: SplitTemplatePool | None = None,
) -> SyntheticPrescription:
    """Sinh một đơn thuốc in máy Việt Nam theo template tách split & chuẩn Phase 4."""
    active_pool = pool or SplitTemplatePool(
        split_name="default",
        medicines=ALL_REALISTIC_MEDICINES,
        clinics=SPLIT_POOLS["train"].clinics,
        doctors=SPLIT_POOLS["train"].doctors,
        patients=SPLIT_POOLS["train"].patients,
        diagnoses=SPLIT_POOLS["train"].diagnoses,
        usage_prefixes=("Cách dùng: ", "HDSD: ", "Liều dùng: ", ""),
        footer_notes=("Lời dặn: Tái khám sau 7 ngày hoặc khi có dấu hiệu bất thường.",),
    )

    layout = layout or rng.choice(ALL_LAYOUTS)
    family = rng.choice(families)
    num_rows = num_rows or rng.randint(3, 6)
    picked = rng.sample(active_pool.medicines, k=min(num_rows, len(active_pool.medicines)))

    if layout == "single_line_table":
        width = rng.choice([1080, 1140, 1200])
    else:
        width = rng.choice([880, 960, 1040])
    margin = rng.randint(36, 52)
    paper_color = rng.choice(
        [(255, 255, 255), (252, 253, 255), (249, 250, 252), (253, 251, 246)]
    )
    ink_dark = rng.choice([(15, 23, 42), (20, 20, 20), (30, 41, 59)])
    ink_muted = (71, 85, 105)
    border_color = rng.choice([(148, 163, 184), (100, 116, 139), (71, 85, 105)])

    temp_draw = ImageDraw.Draw(Image.new("RGB", (width, 200), paper_color))
    inner_w = width - margin * 2

    if layout == "single_line_table":
        col_stt_w = 50
        col_name_w = int(inner_w * 0.34)
        col_unit_w = 80
        col_qty_w = 80
        col_usage_w = inner_w - col_stt_w - col_name_w - col_unit_w - col_qty_w
        name_max_w = col_name_w - 18
    elif layout in {"table_bordered", "table_borderless"}:
        col_stt_w = 56
        col_unit_w = 90
        col_qty_w = 130
        col_name_w = inner_w - col_stt_w - col_unit_w - col_qty_w
        col_usage_w = 0
        name_max_w = col_name_w - 22
    else:
        col_stt_w = col_unit_w = col_qty_w = col_name_w = col_usage_w = 0
        name_max_w = inner_w - 200

    prepared = []
    for idx, spec in enumerate(picked, start=1):
        missing_qty = rng.random() < 0.10
        if missing_qty:
            quantity = None
            unit = None
        else:
            quantity, unit = _sample_unit_quantity(rng, spec)

        include_usage = True if layout != "clinic_list" else rng.random() < 0.80
        raw_usage = rng.choice(spec.usages) if include_usage else None
        usage_prefix = rng.choice(active_pool.usage_prefixes) if layout != "single_line_table" else ""
        usage_full = f"{usage_prefix}{raw_usage}" if raw_usage else None

        if layout in {"clinic_list", "multiline_split"}:
            title_line = f"{idx}. {spec.name}"
        else:
            title_line = spec.name

        title_wrapped = _wrap_text(temp_draw, title_line, family.bold, name_max_w)
        if layout == "single_line_table":
            usage_wrapped = (
                _wrap_text(temp_draw, usage_full, family.small, col_usage_w - 16)
                if usage_full
                else []
            )
        else:
            usage_wrapped = (
                _wrap_text(temp_draw, usage_full, family.small, name_max_w)
                if usage_full
                else []
            )

        if quantity is None:
            qty_display = ""
            unit_display = ""
        elif layout in {"table_bordered", "table_borderless", "single_line_table"}:
            unit_display = unit or ""
            qty_display = (
                f"{quantity}"
                if (layout == "single_line_table" or rng.random() < 0.72)
                else f"{quantity} {unit}"
            )
        else:
            unit_display = ""
            style = rng.random()
            if style < 0.45:
                qty_display = f"SL: {quantity} {unit}"
            elif style < 0.8:
                qty_display = f"{quantity} {unit}"
            else:
                qty_display = f"Số lượng: {quantity} {unit}"

        if layout == "single_line_table":
            lines_needed = max(len(title_wrapped), len(usage_wrapped), 1)
            row_h = max(44, lines_needed * 23 + 18)
        elif layout in {"table_bordered", "table_borderless"}:
            row_h = max(48, len(title_wrapped) * 25 + len(usage_wrapped) * 21 + 18)
        elif layout == "multiline_split":
            row_h = max(
                48,
                len(title_wrapped) * 25
                + len(usage_wrapped) * 21
                + (24 if qty_display else 0)
                + 16,
            )
        else:  # clinic_list
            row_h = max(44, len(title_wrapped) * 25 + len(usage_wrapped) * 21 + 14)

        prepared.append(
            {
                "index": idx,
                "spec": spec,
                "quantity": quantity,
                "unit": unit,
                "title_wrapped": title_wrapped,
                "usage_wrapped": usage_wrapped,
                "qty_display": qty_display,
                "unit_display": unit_display,
                "row_h": row_h,
            }
        )

    header_block_h = 205
    table_header_h = (
        36 if layout in {"table_bordered", "table_borderless", "single_line_table"} else 12
    )
    footer_h = 85
    total_rows_h = sum(
        item["row_h"] + (8 if layout in {"clinic_list", "multiline_split"} else 0)
        for item in prepared
    )
    height = margin + header_block_h + table_header_h + total_rows_h + footer_h + margin

    image = Image.new("RGB", (width, height), paper_color)
    draw = ImageDraw.Draw(image)

    # --- Header hành chính (ngoài vùng medicine_row) ------------------------
    y = margin
    clinic = rng.choice(active_pool.clinics)
    draw.text((margin, y), clinic, fill=ink_muted, font=family.bold)
    y += 28

    title_str = "ĐƠN THUỐC"
    tbox = draw.textbbox((0, 0), title_str, font=family.title)
    draw.text(
        ((width - (tbox[2] - tbox[0])) // 2, y),
        title_str,
        fill=ink_dark,
        font=family.title,
    )
    y += 38

    patient = rng.choice(active_pool.patients)
    age = rng.randint(18, 72)
    draw.text((margin, y), f"Họ tên bệnh nhân: {patient}", fill=ink_dark, font=family.regular)
    draw.text((width - margin - 180, y), f"Tuổi: {age}", fill=ink_dark, font=family.regular)
    y += 26

    draw.text(
        (margin, y),
        f"Chẩn đoán: {rng.choice(active_pool.diagnoses)}",
        fill=ink_dark,
        font=family.regular,
    )
    y += 26

    date_str = f"Ngày kê: {rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{rng.randint(2024, 2026)}"
    draw.text((margin, y), date_str, fill=ink_muted, font=family.small)
    draw.text(
        (width - margin - 260, y),
        f"Mã đơn: RX{rng.randint(10000, 99999)}",
        fill=ink_muted,
        font=family.small,
    )
    y += 30
    draw.line([(margin, y), (width - margin, y)], fill=border_color, width=1)
    y += 14

    # --- Tiêu đề bảng thuốc (ngoài vùng medicine_row) -----------------------
    table_top = y
    if layout == "single_line_table":
        x_stt = margin
        x_name = x_stt + col_stt_w
        x_unit = x_name + col_name_w
        x_qty = x_unit + col_unit_w
        x_usage = x_qty + col_qty_w
        draw.rectangle(
            [margin, y, width - margin, y + table_header_h],
            fill=(239, 246, 255),
            outline=border_color,
            width=1,
        )
        draw.text((x_stt + 8, y + 8), "STT", fill=ink_dark, font=family.bold)
        draw.text((x_name + 10, y + 8), "Tên thuốc & Hàm lượng", fill=ink_dark, font=family.bold)
        draw.text((x_unit + 10, y + 8), "ĐVT", fill=ink_dark, font=family.bold)
        draw.text((x_qty + 10, y + 8), "SL", fill=ink_dark, font=family.bold)
        draw.text((x_usage + 10, y + 8), "Cách dùng", fill=ink_dark, font=family.bold)
        y += table_header_h
    elif layout in {"table_bordered", "table_borderless"}:
        x_stt = margin
        x_name = margin + col_stt_w
        x_unit = width - margin - col_qty_w - col_unit_w
        x_qty = width - margin - col_qty_w
        x_usage = width - margin
        if layout == "table_bordered":
            draw.rectangle(
                [margin, y, width - margin, y + table_header_h],
                fill=(239, 246, 255),
                outline=border_color,
                width=1,
            )
        draw.text((x_stt + 10, y + 8), "STT", fill=ink_dark, font=family.bold)
        draw.text(
            (x_name + 10, y + 8),
            "Tên thuốc / Hàm lượng & Cách dùng",
            fill=ink_dark,
            font=family.bold,
        )
        draw.text((x_unit + 12, y + 8), "ĐVT", fill=ink_dark, font=family.bold)
        draw.text((x_qty + 12, y + 8), "Số lượng", fill=ink_dark, font=family.bold)
        y += table_header_h
        if layout == "table_borderless":
            draw.line([(margin, y), (width - margin, y)], fill=border_color, width=1)
    else:
        x_stt = x_name = x_unit = x_qty = x_usage = margin

    rows: list[PrescriptionRow] = []

    for item in prepared:
        idx = item["index"]
        spec: MedicineCatalogSpec = item["spec"]
        row_h = item["row_h"]
        row_top = y
        row_bottom = y + row_h

        row_lines: list[str] = []
        drawn_boxes: list[tuple[int, int, int, int]] = []

        if layout == "single_line_table":
            stt_str = f"{idx}"
            stt_pos = (x_stt + 14, row_top + 10)
            draw.text(stt_pos, stt_str, fill=ink_dark, font=family.regular)
            drawn_boxes.append(draw.textbbox(stt_pos, stt_str, font=family.regular))

            cy = row_top + 10
            for tline in item["title_wrapped"]:
                draw.text((x_name + 10, cy), tline, fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox((x_name + 10, cy), tline, font=family.bold))
                cy += 23

            if item["unit_display"]:
                upos = (x_unit + 10, row_top + 10)
                draw.text(upos, item["unit_display"], fill=ink_dark, font=family.regular)
                drawn_boxes.append(draw.textbbox(upos, item["unit_display"], font=family.regular))
            if item["qty_display"]:
                qpos = (x_qty + 12, row_top + 10)
                draw.text(qpos, item["qty_display"], fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox(qpos, item["qty_display"], font=family.bold))

            uy = row_top + 11
            for uline in item["usage_wrapped"]:
                draw.text((x_usage + 10, uy), uline, fill=ink_muted, font=family.small)
                drawn_boxes.append(draw.textbbox((x_usage + 10, uy), uline, font=family.small))
                uy += 22

            # Reading-order trái -> phải trên cùng 1 hàng ngang.
            parts = [f"{idx}.", " ".join(item["title_wrapped"])]
            if item["unit_display"]:
                parts.append(item["unit_display"])
            if item["qty_display"]:
                parts.append(item["qty_display"])
            if item["usage_wrapped"]:
                parts.append(" ".join(item["usage_wrapped"]))
            row_lines.append(" | ".join(parts))

            draw.rectangle([margin, row_top, width - margin, row_bottom], outline=border_color, width=1)
            content_x1 = min(b[0] for b in drawn_boxes)
            content_y1 = min(b[1] for b in drawn_boxes)
            content_x2 = max(b[2] for b in drawn_boxes)
            content_y2 = max(b[3] for b in drawn_boxes)
            bbox = (
                max(margin + 1, content_x1 - 6),
                max(row_top + 1, content_y1 - 4),
                min(width - margin - 1, content_x2 + 6),
                min(row_bottom - 1, content_y2 + 4),
            )
            y = row_bottom

        elif layout in {"table_bordered", "table_borderless"}:
            stt_str = f"{idx}"
            stt_pos = (x_stt + 16, row_top + 10)
            draw.text(stt_pos, stt_str, fill=ink_dark, font=family.regular)
            drawn_boxes.append(draw.textbbox(stt_pos, stt_str, font=family.regular))

            cy = row_top + 9
            for tline in item["title_wrapped"]:
                draw.text((x_name + 10, cy), tline, fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox((x_name + 10, cy), tline, font=family.bold))
                row_lines.append(tline)
                cy += 25

            if item["unit_display"]:
                upos = (x_unit + 12, row_top + 10)
                draw.text(upos, item["unit_display"], fill=ink_dark, font=family.regular)
                drawn_boxes.append(draw.textbbox(upos, item["unit_display"], font=family.regular))
            if item["qty_display"]:
                qpos = (x_qty + 12, row_top + 10)
                draw.text(qpos, item["qty_display"], fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox(qpos, item["qty_display"], font=family.bold))
                if item["unit_display"] and item["unit_display"].lower() not in item["qty_display"].lower():
                    row_lines[0] = f"{row_lines[0]} | {item['qty_display']} {item['unit_display']}"
                else:
                    row_lines[0] = f"{row_lines[0]} | {item['qty_display']}"

            for uline in item["usage_wrapped"]:
                draw.text((x_name + 14, cy), uline, fill=ink_muted, font=family.small)
                drawn_boxes.append(draw.textbbox((x_name + 14, cy), uline, font=family.small))
                row_lines.append(uline)
                cy += 21

            if layout == "table_bordered":
                draw.rectangle([margin, row_top, width - margin, row_bottom], outline=border_color, width=1)
            else:
                draw.line([(margin, row_bottom), (width - margin, row_bottom)], fill=(203, 213, 225), width=1)

            content_x1 = min(b[0] for b in drawn_boxes)
            content_y1 = min(b[1] for b in drawn_boxes)
            content_x2 = max(b[2] for b in drawn_boxes)
            content_y2 = max(b[3] for b in drawn_boxes)
            bbox = (
                max(margin + 1, content_x1 - 6),
                max(row_top + 1, content_y1 - 4),
                min(width - margin - 1, content_x2 + 6),
                min(row_bottom - 1, content_y2 + 4),
            )
            y = row_bottom

        elif layout == "clinic_list":
            cy = row_top + 6
            for i_line, tline in enumerate(item["title_wrapped"]):
                draw.text((margin, cy), tline, fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox((margin, cy), tline, font=family.bold))
                row_lines.append(tline)
                if i_line == 0 and item["qty_display"]:
                    qbox = draw.textbbox((0, 0), item["qty_display"], font=family.bold)
                    qx = width - margin - (qbox[2] - qbox[0])
                    draw.text((qx, cy), item["qty_display"], fill=ink_dark, font=family.bold)
                    drawn_boxes.append(draw.textbbox((qx, cy), item["qty_display"], font=family.bold))
                    row_lines[0] = f"{row_lines[0]} — {item['qty_display']}"
                cy += 25

            for uline in item["usage_wrapped"]:
                draw.text((margin + 18, cy), uline, fill=ink_muted, font=family.small)
                drawn_boxes.append(draw.textbbox((margin + 18, cy), uline, font=family.small))
                row_lines.append(uline)
                cy += 21

            content_x1 = min(b[0] for b in drawn_boxes)
            content_y1 = min(b[1] for b in drawn_boxes)
            content_x2 = max(b[2] for b in drawn_boxes)
            content_y2 = max(b[3] for b in drawn_boxes)
            bbox = (
                max(0, content_x1 - 5),
                max(0, content_y1 - 4),
                min(width, content_x2 + 5),
                min(height, content_y2 + 4),
            )
            y = row_bottom + 6
            if idx < len(prepared):
                draw.line([(margin, y - 3), (width - margin, y - 3)], fill=(226, 232, 240), width=1)

        else:  # multiline_split
            cy = row_top + 6
            for tline in item["title_wrapped"]:
                draw.text((margin, cy), tline, fill=ink_dark, font=family.bold)
                drawn_boxes.append(draw.textbbox((margin, cy), tline, font=family.bold))
                row_lines.append(tline)
                cy += 25

            for uline in item["usage_wrapped"]:
                draw.text((margin + 16, cy), uline, fill=ink_muted, font=family.small)
                drawn_boxes.append(draw.textbbox((margin + 16, cy), uline, font=family.small))
                row_lines.append(uline)
                cy += 21

            if item["qty_display"]:
                q_str = item["qty_display"]
                qbox = draw.textbbox((0, 0), q_str, font=family.regular)
                qx = width - margin - (qbox[2] - qbox[0])
                draw.text((qx, cy), q_str, fill=ink_dark, font=family.regular)
                drawn_boxes.append(draw.textbbox((qx, cy), q_str, font=family.regular))
                row_lines.append(q_str)
                cy += 24

            content_x1 = min(b[0] for b in drawn_boxes)
            content_y1 = min(b[1] for b in drawn_boxes)
            content_x2 = max(b[2] for b in drawn_boxes)
            content_y2 = max(b[3] for b in drawn_boxes)
            bbox = (
                max(0, content_x1 - 5),
                max(0, content_y1 - 4),
                min(width, content_x2 + 5),
                min(height, content_y2 + 4),
            )
            y = row_bottom + 6

        raw_text = "\n".join(row_lines)
        single_line_text = f"{spec.name} {item['qty_display']}".strip() if item["qty_display"] else spec.name
        rows.append(
            PrescriptionRow(
                text=single_line_text,
                quantity=item["quantity"],
                bbox=bbox,
                medicine_name=spec.name,
                strength=spec.strength,
                unit=item["unit"],
                lines=row_lines,
                raw_text=raw_text,
                row_id=f"row_{idx:03d}",
            )
        )

    if layout in {"table_bordered", "single_line_table"}:
        table_bottom = y
        col_xs = (x_name, x_unit, x_qty, x_usage) if layout == "single_line_table" else (x_name, x_unit, x_qty)
        for col_x in col_xs:
            draw.line([(col_x, table_top), (col_x, table_bottom)], fill=border_color, width=1)

    fy = y + 18
    draw.text(
        (margin, fy),
        rng.choice(active_pool.footer_notes),
        fill=ink_muted,
        font=family.small,
    )
    doctor = rng.choice(active_pool.doctors)
    dbox = draw.textbbox((0, 0), doctor, font=family.bold)
    draw.text(
        (width - margin - (dbox[2] - dbox[0]), fy + 24),
        doctor,
        fill=ink_dark,
        font=family.bold,
    )

    return SyntheticPrescription(
        image=image,
        rows=rows,
        layout=layout,
        meta={
            "split": active_pool.split_name,
            "font": family.name,
            "paper_color": list(paper_color),
            "num_rows": len(rows),
        },
    )


def _draw_pen_circle(
    draw: ImageDraw.ImageDraw,
    bbox: tuple[int, int, int, int],
    rng: random.Random,
) -> tuple[int, int, int, int]:
    """Vẽ vòng tròn nét bút quanh STT mục thuốc (1/, 2/...) như trên đơn bệnh viện."""
    x1, y1, x2, y2 = bbox
    cx = (x1 + x2) / 2.0 + rng.uniform(-2.0, 2.0)
    cy = (y1 + y2) / 2.0 + rng.uniform(-1.5, 1.5)
    rx = max(14.0, (x2 - x1) / 2.0 + rng.uniform(5.0, 9.0))
    ry = max(12.0, (y2 - y1) / 2.0 + rng.uniform(4.0, 8.0))
    pen_color = rng.choice([(25, 70, 165), (30, 58, 138), (38, 38, 48)])
    width = rng.choice([2, 2, 3])
    rect = (int(cx - rx), int(cy - ry), int(cx + rx), int(cy + ry))
    draw.ellipse(rect, outline=pen_color, width=width)
    return rect


def generate_hospital_prescription(
    rng: random.Random,
    families: list[FontFamilySet],
    *,
    split_name: str = "train",
    num_rows: int | None = None,
) -> SyntheticPrescription:
    """Sinh đơn thuốc bệnh viện công Việt Nam (`hospital_rx`): chữ mảnh (~4-6% chiều cao ảnh), STT `1/`, `x 10 ống`."""
    pool = HOSPITAL_POOLS[split_name]
    family = rng.choice(families)
    num_rows = num_rows or rng.randint(4, 7)
    picked = rng.sample(pool.medicines, k=min(num_rows, len(pool.medicines)))

    width = rng.choice([880, 960, 1020])
    margin = rng.randint(36, 52)
    paper_color = rng.choice([
        (246, 247, 245),
        (238, 243, 240),
        (236, 241, 239),
        (243, 243, 240),
    ])
    ink_dark = rng.choice([(22, 28, 40), (30, 32, 36), (36, 44, 56)])
    ink_muted = (66, 78, 92)
    divider_color = rng.choice([(120, 132, 148), (92, 104, 118)])

    # Cỡ chữ mảnh & vừa sát đơn bệnh viện thực tế (cao ~4-6% tổng chiều cao khung giấy).
    title_sz = rng.choice([15, 16, 17])
    usage_sz = rng.choice([13, 14])
    title_path = family.regular.path if rng.random() < 0.72 else family.bold.path
    hosp_title_font = ImageFont.truetype(title_path, title_sz)
    hosp_usage_font = ImageFont.truetype(family.regular.path, usage_sz)
    hosp_qty_font = ImageFont.truetype(family.bold.path if rng.random() < 0.4 else family.regular.path, title_sz)
    title_step = title_sz + 4
    usage_step = usage_sz + 3

    inner_w = width - margin * 2
    has_right_index_col = rng.random() < 0.80
    right_col_w = 34 if has_right_index_col else 0
    qty_col_w = 132
    name_max_w = inner_w - qty_col_w - right_col_w - 28
    x_content_left = margin
    x_qty = width - margin - right_col_w - qty_col_w
    x_right_col = width - margin - 20

    temp_draw = ImageDraw.Draw(Image.new("RGB", (width, 200), paper_color))
    prepared = []
    for idx, spec in enumerate(picked, start=1):
        missing_qty = rng.random() < 0.05
        if missing_qty:
            quantity = None
            unit = None
            qty_display = ""
        else:
            quantity, unit = _sample_unit_quantity(rng, spec)
            unit_lower = (unit or "viên").lower()
            qty_str = f"{quantity:02d}" if (quantity < 10 and rng.random() < 0.5) else f"{quantity}"
            qty_display = f"x {qty_str} {unit_lower}"

        sep = "/" if rng.random() < 0.60 else "/ "
        title_line = f"{idx}{sep}{spec.name}"
        title_wrapped = _wrap_text(temp_draw, title_line, hosp_title_font, name_max_w)

        raw_usage = rng.choice(spec.usages)
        usage_prefix = rng.choice(pool.usage_prefixes)
        usage_wrapped = _wrap_text(
            temp_draw, f"{usage_prefix}{raw_usage}", hosp_usage_font, name_max_w + 28
        )

        gap = rng.randint(3, 7)
        row_h = len(title_wrapped) * title_step + len(usage_wrapped) * usage_step + 6 + gap
        prepared.append(
            {
                "index": idx,
                "spec": spec,
                "quantity": quantity,
                "unit": unit,
                "title_wrapped": title_wrapped,
                "usage_wrapped": usage_wrapped,
                "qty_display": qty_display,
                "row_h": row_h,
                "gap": gap,
                "circle_stt": rng.random() < 0.45,
                "stt_prefix": f"{idx}{sep}".strip(),
            }
        )

    header_block_h = 268
    footer_blank_h = rng.randint(230, 360)
    footer_h = footer_blank_h + 95
    min_h = int(width * rng.uniform(1.16, 1.32))
    raw_h = margin + header_block_h + sum(p["row_h"] for p in prepared) + footer_h + margin
    height = max(min_h, raw_h)

    image = Image.new("RGB", (width, height), paper_color)
    draw = ImageDraw.Draw(image)

    y = margin
    clinic = rng.choice(pool.clinics)
    draw.text((margin, y), clinic, fill=ink_dark, font=family.bold)
    # Mô phỏng mã vạch giả ở góc phải đầu đơn bệnh viện.
    bx = width - margin - 170
    for off_b in range(0, 155, 6):
        bw = rng.choice([1, 2, 3])
        draw.rectangle([bx + off_b, y, bx + off_b + bw, y + 36], fill=ink_dark)
    y += 26
    draw.text(
        (margin, y),
        f"SĐT: 0236.{rng.randint(3810000, 3999999)} — Mã BN: {rng.randint(20010000, 29999999)}",
        fill=ink_muted,
        font=hosp_usage_font,
    )
    y += 32

    title_str = "ĐƠN THUỐC"
    tbox = draw.textbbox((0, 0), title_str, font=family.title)
    draw.text(((width - (tbox[2] - tbox[0])) // 2, y), title_str, fill=ink_dark, font=family.title)
    y += 38

    patient = rng.choice(pool.patients)
    draw.text((margin, y), f"Họ tên BN: {patient}", fill=ink_dark, font=hosp_title_font)
    draw.text((width - margin - 220, y), f"Năm sinh: {rng.randint(1955, 2002)}   Giới tính: {rng.choice(['Nam', 'Nữ'])}", fill=ink_dark, font=hosp_usage_font)
    y += 24
    draw.text((margin, y), f"Chẩn đoán: {rng.choice(pool.diagnoses)}", fill=ink_dark, font=hosp_title_font)
    y += 24
    draw.text(
        (margin, y),
        f"Ngày kê đơn: {rng.randint(1, 28):02d}/{rng.randint(1, 12):02d}/{rng.randint(2024, 2026)}",
        fill=ink_muted,
        font=hosp_usage_font,
    )
    y += 26
    draw.text((margin, y), "Thuốc điều trị:", fill=ink_dark, font=hosp_title_font)
    y += 22
    draw.line([(margin, y), (width - margin, y)], fill=divider_color, width=1)
    y += 10

    rows: list[PrescriptionRow] = []
    for item in prepared:
        idx = item["index"]
        spec: MedicineCatalogSpec = item["spec"]
        row_top = y
        drawn_boxes: list[tuple[int, int, int, int]] = []
        row_lines: list[str] = []

        cy = row_top + 2
        for li, tline in enumerate(item["title_wrapped"]):
            draw.text((x_content_left, cy), tline, fill=ink_dark, font=hosp_title_font)
            tbox_line = draw.textbbox((x_content_left, cy), tline, font=hosp_title_font)
            drawn_boxes.append(tbox_line)
            row_lines.append(tline)

            if li == 0 and item["circle_stt"]:
                stt_b = draw.textbbox((x_content_left, cy), item["stt_prefix"], font=hosp_title_font)
                cbox = _draw_pen_circle(draw, stt_b, rng)
                drawn_boxes.append(cbox)

            if li == 0 and item["qty_display"]:
                draw.text((x_qty, cy), item["qty_display"], fill=ink_dark, font=hosp_qty_font)
                drawn_boxes.append(draw.textbbox((x_qty, cy), item["qty_display"], font=hosp_qty_font))
                row_lines[0] = f"{row_lines[0]} | {item['qty_display']}"

            if li == 0 and has_right_index_col:
                draw.text((x_right_col, cy), f"{idx}", fill=ink_muted, font=hosp_usage_font)
            cy += title_step

        for uline in item["usage_wrapped"]:
            draw.text((x_content_left + 12, cy), uline, fill=ink_muted, font=hosp_usage_font)
            drawn_boxes.append(draw.textbbox((x_content_left + 12, cy), uline, font=hosp_usage_font))
            row_lines.append(uline)
            cy += usage_step

        content_x1 = min(b[0] for b in drawn_boxes)
        content_y1 = min(b[1] for b in drawn_boxes)
        content_x2 = max(b[2] for b in drawn_boxes)
        content_y2 = max(b[3] for b in drawn_boxes)
        bbox = (
            max(0, content_x1 - 4),
            max(0, content_y1 - 2),
            min(x_right_col - 6 if has_right_index_col else width, content_x2 + 5),
            min(height, content_y2 + 3),
        )
        y += item["row_h"]

        raw_text = "\n".join(row_lines)
        single_text = f"{spec.name} {item['qty_display']}".strip() if item["qty_display"] else spec.name
        rows.append(
            PrescriptionRow(
                text=single_text,
                quantity=item["quantity"],
                bbox=bbox,
                medicine_name=spec.name,
                strength=spec.strength,
                unit=item["unit"],
                lines=row_lines,
                raw_text=raw_text,
                row_id=f"row_{idx:03d}",
            )
        )

    fy = height - margin - 90
    draw.text((margin, fy), rng.choice(pool.footer_notes), fill=ink_muted, font=hosp_usage_font)
    doc = rng.choice(pool.doctors)
    dbox = draw.textbbox((0, 0), doc, font=hosp_title_font)
    draw.text((width - margin - (dbox[2] - dbox[0]), fy + 26), doc, fill=ink_dark, font=hosp_title_font)

    return SyntheticPrescription(
        image=image,
        rows=rows,
        layout="hospital_rx",
        meta={"split": pool.split_name, "font": family.name, "paper_color": list(paper_color), "num_rows": len(rows)},
    )


def _apply_perspective_warp(
    image: Image.Image,
    rng: random.Random,
    rows: list[PrescriptionRow],
    bg_color: tuple[int, int, int],
) -> tuple[Image.Image, list[PrescriptionRow], bool]:
    """Biến đổi phối cảnh / shear nhẹ như ảnh chụp điện thoại nghiêng góc và cập nhật chuẩn bbox."""
    import cv2
    import numpy as np

    w, h = image.size
    if w < 120 or h < 120:
        return image, rows, False

    src = np.array([[0, 0], [w, 0], [w, h], [0, h]], dtype=np.float32)
    dx_top = rng.uniform(0.015, 0.048) * w
    dy_tilt = rng.uniform(-0.025, 0.025) * h
    shear_x = rng.uniform(-0.022, 0.022) * w

    dst = np.array(
        [
            [max(0.0, dx_top + shear_x), max(0.0, dy_tilt)],
            [min(float(w), w - dx_top + shear_x), max(0.0, -dy_tilt)],
            [min(float(w), w - max(0.0, shear_x)), h - max(0.0, -dy_tilt)],
            [max(0.0, -shear_x), h - max(0.0, dy_tilt)],
        ],
        dtype=np.float32,
    )
    matrix = cv2.getPerspectiveTransform(src, dst)
    warped = cv2.warpPerspective(
        np.asarray(image),
        matrix,
        (w, h),
        flags=cv2.INTER_LINEAR,
        borderMode=cv2.BORDER_CONSTANT,
        borderValue=bg_color,
    )

    updated: list[PrescriptionRow] = []
    for row in rows:
        x1, y1, x2, y2 = row.bbox
        pts = np.array([[[x1, y1], [x2, y1], [x2, y2], [x1, y2]]], dtype=np.float32)
        out_pts = cv2.perspectiveTransform(pts, matrix)[0]
        nx1 = max(0, min(w - 1, int(math.floor(out_pts[:, 0].min()))))
        ny1 = max(0, min(h - 1, int(math.floor(out_pts[:, 1].min()))))
        nx2 = min(w, max(nx1 + 2, int(math.ceil(out_pts[:, 0].max()))))
        ny2 = min(h, max(ny1 + 2, int(math.ceil(out_pts[:, 1].max()))))
        updated.append(
            PrescriptionRow(
                text=row.text,
                quantity=row.quantity,
                bbox=(nx1, ny1, nx2, ny2),
                medicine_name=row.medicine_name,
                strength=row.strength,
                unit=row.unit,
                lines=list(row.lines),
                raw_text=row.raw_text,
                row_id=row.row_id,
            )
        )
    return Image.fromarray(warped), updated, True


def apply_hospital_augmentation(
    image: Image.Image,
    rng: random.Random,
    rows: list[PrescriptionRow],
) -> tuple[Image.Image, list[PrescriptionRow], dict]:
    """Hiệu ứng chụp ảnh đơn thuốc bệnh viện: phối cảnh/shear nhẹ, đổ bóng góc, nếp nhăn giấy, tương phản thấp."""
    import numpy as np

    result = image
    updated_rows = list(rows)
    paper_fill = image.getpixel((0, 0)) if image.width > 0 and image.height > 0 else (242, 244, 242)

    # 1. Nếp gấp / nhăn giấy nhẹ + đổ bóng tối góc ảnh.
    arr = np.asarray(result, dtype=np.float32)
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    corner_x = 0.0 if rng.random() < 0.5 else float(w)
    corner_y = 0.0 if rng.random() < 0.5 else float(h)
    dist = np.sqrt(((xx - corner_x) / max(1.0, float(w))) ** 2 + ((yy - corner_y) / max(1.0, float(h))) ** 2)
    shadow_strength = rng.uniform(0.28, 0.52)
    shadow_mask = np.clip(1.0 - shadow_strength * np.exp(-dist * rng.uniform(1.8, 3.0)), 0.42, 1.0)

    crease_applied = rng.random() < 0.75
    if crease_applied:
        if rng.random() < 0.6:
            fy = rng.uniform(0.35 * h, 0.65 * h)
            band = np.exp(-((yy - fy) ** 2) / (2.0 * (rng.uniform(7.0, 16.0) ** 2)))
        else:
            fx = rng.uniform(0.38 * w, 0.62 * w)
            band = np.exp(-((xx - fx) ** 2) / (2.0 * (rng.uniform(7.0, 15.0) ** 2)))
        shadow_mask = shadow_mask * (1.0 - rng.uniform(0.10, 0.22) * band)

    arr = np.clip(arr * shadow_mask[:, :, None], 0, 255).astype(np.uint8)
    result = Image.fromarray(arr)

    # 2. Phối cảnh / shear nhẹ (~70% mẫu) + xoay nghiêng nhẹ.
    desk_bg = rng.choice([(44, 38, 32), (56, 52, 46), (34, 42, 52)])
    perspective_applied = False
    if rng.random() < 0.70:
        result, updated_rows, perspective_applied = _apply_perspective_warp(
            result, rng, updated_rows, desk_bg if rng.random() < 0.5 else paper_fill
        )

    angle = round(rng.uniform(-3.0, 3.0), 2)
    if abs(angle) > 0.2:
        old_size = result.size
        result = result.rotate(angle, resample=Image.BICUBIC, expand=True, fillcolor=paper_fill)
        new_size = result.size
        updated_rows = [
            PrescriptionRow(
                text=r.text,
                quantity=r.quantity,
                bbox=_transform_bbox_after_rotation(r.bbox, old_size, new_size, angle),
                medicine_name=r.medicine_name,
                strength=r.strength,
                unit=r.unit,
                lines=list(r.lines),
                raw_text=r.raw_text,
                row_id=r.row_id,
            )
            for r in updated_rows
        ]

    # 30% mẫu có viền bàn/nền tối nhẹ xung quanh.
    bordered = rng.random() < 0.30
    if bordered:
        pad_x = rng.randint(28, 84)
        pad_y = rng.randint(36, 96)
        canvas = Image.new("RGB", (result.width + pad_x * 2, result.height + pad_y * 2), desk_bg)
        canvas.paste(result, (pad_x, pad_y))
        result = canvas
        updated_rows = [
            PrescriptionRow(
                text=r.text,
                quantity=r.quantity,
                bbox=(r.bbox[0] + pad_x, r.bbox[1] + pad_y, r.bbox[2] + pad_x, r.bbox[3] + pad_y),
                medicine_name=r.medicine_name,
                strength=r.strength,
                unit=r.unit,
                lines=list(r.lines),
                raw_text=r.raw_text,
                row_id=r.row_id,
            )
            for r in updated_rows
        ]

    result = ImageEnhance.Brightness(result).enhance(rng.uniform(0.78, 1.02))
    result = ImageEnhance.Contrast(result).enhance(rng.uniform(0.72, 0.94))

    blur_r = 0.0
    if rng.random() < 0.60:
        blur_r = round(rng.uniform(0.25, 0.70), 2)
        result = result.filter(ImageFilter.GaussianBlur(radius=blur_r))

    noise = Image.effect_noise(result.size, rng.uniform(5.0, 11.0)).convert("RGB")
    result = Image.blend(result, noise, alpha=rng.uniform(0.015, 0.035))

    meta = {
        "camera_mode": True,
        "hospital_aug": True,
        "perspective": perspective_applied,
        "crease": crease_applied,
        "bordered": bordered,
        "angle_deg": angle,
        "blur_radius": blur_r,
        "noise": True,
        "lighting": True,
        "jpeg_quality": rng.randint(68, 86),
    }
    return result, updated_rows, meta


def generate_prescription(
    rng: random.Random,
    fonts: list[ImageFont.FreeTypeFont],
    num_rows: int | None = None,
    *,
    realistic: bool = False,
    families: list[FontFamilySet] | None = None,
    split: str | None = None,
) -> SyntheticPrescription:
    """Sinh đơn thuốc giả; mặc định giữ tương thích ngược cho `test_integration.py`."""
    if realistic:
        resolved_families = families or _load_font_families()
        pool = SPLIT_POOLS[split] if split else None
        return generate_realistic_prescription(
            rng, resolved_families, num_rows=num_rows, pool=pool
        )
    return _generate_legacy_prescription(rng, fonts, num_rows=num_rows)


def _transform_bbox_after_rotation(
    bbox: tuple[int, int, int, int],
    old_size: tuple[int, int],
    new_size: tuple[int, int],
    angle_deg: float,
) -> tuple[int, int, int, int]:
    """Cập nhật chính xác tọa độ 4 góc bbox khi xoay ảnh Pillow (expand=True)."""
    x1, y1, x2, y2 = bbox
    old_w, old_h = old_size
    new_w, new_h = new_size
    cx_old, cy_old = old_w / 2.0, old_h / 2.0
    cx_new, cy_new = new_w / 2.0, new_h / 2.0

    rad = math.radians(angle_deg)
    cos_a = math.cos(rad)
    sin_a = math.sin(rad)

    corners = [(x1, y1), (x2, y1), (x2, y2), (x1, y2)]
    transformed_x: list[float] = []
    transformed_y: list[float] = []
    for x, y in corners:
        dx = x - cx_old
        dy = y - cy_old
        nx = dx * cos_a + dy * sin_a + cx_new
        ny = -dx * sin_a + dy * cos_a + cy_new
        transformed_x.append(nx)
        transformed_y.append(ny)

    rx1 = max(0, int(math.floor(min(transformed_x))))
    ry1 = max(0, int(math.floor(min(transformed_y))))
    rx2 = min(new_w, int(math.ceil(max(transformed_x))))
    ry2 = min(new_h, int(math.ceil(max(transformed_y))))
    return (rx1, ry1, rx2, ry2)


def _apply_uneven_lighting(image: Image.Image, rng: random.Random) -> Image.Image:
    """Mô phỏng đổ bóng / ánh sáng không đều nhẹ trên bề mặt giấy."""
    w, h = image.size
    grad = Image.linear_gradient("L")
    mode = rng.choice(["horizontal", "vertical", "diagonal"])
    if mode == "horizontal":
        grad = grad.rotate(90)
    elif mode == "diagonal":
        grad = grad.rotate(45)
    if rng.random() < 0.5:
        grad = grad.rotate(180)
    low = rng.randint(195, 228)
    high = rng.randint(245, 255)
    grad = grad.point(lambda v: int(low + (high - low) * (v / 255.0)))
    mask = grad.resize((w, h), resample=Image.BILINEAR)
    darkened = ImageEnhance.Brightness(image).enhance(0.80)
    return Image.composite(image, darkened, mask)


def apply_augmentation(
    image: Image.Image,
    rng: random.Random,
    rows: list[PrescriptionRow] | None = None,
    *,
    camera_probability: float = 0.65,
) -> tuple[Image.Image, list[PrescriptionRow], dict]:
    """Tăng cường ảnh chụp camera trên ~65% mẫu, giữ chữ đọc rõ và đồng bộ bbox."""
    result = image
    updated_rows = list(rows or [])
    paper_fill = image.getpixel((0, 0)) if image.width > 0 and image.height > 0 else (255, 255, 255)

    camera_mode = rng.random() < camera_probability
    aug_meta: dict = {
        "camera_mode": camera_mode,
        "angle_deg": 0.0,
        "blur_radius": 0.0,
        "noise": False,
        "lighting": False,
        "jpeg_quality": rng.randint(70, 88) if camera_mode else rng.randint(88, 95),
    }

    if camera_mode:
        angle = round(rng.uniform(-2.5, 2.5), 2)
        if abs(angle) > 0.2:
            old_size = result.size
            result = result.rotate(
                angle, resample=Image.BICUBIC, expand=True, fillcolor=paper_fill
            )
            new_size = result.size
            updated_rows = [
                PrescriptionRow(
                    text=row.text,
                    quantity=row.quantity,
                    bbox=_transform_bbox_after_rotation(row.bbox, old_size, new_size, angle),
                    medicine_name=row.medicine_name,
                    strength=row.strength,
                    unit=row.unit,
                    lines=list(row.lines),
                    raw_text=row.raw_text,
                    row_id=row.row_id,
                )
                for row in updated_rows
            ]
            aug_meta["angle_deg"] = angle

        if rng.random() < 0.85:
            result = _apply_uneven_lighting(result, rng)
            aug_meta["lighting"] = True

        result = ImageEnhance.Brightness(result).enhance(rng.uniform(0.88, 1.10))
        result = ImageEnhance.Contrast(result).enhance(rng.uniform(0.88, 1.12))

        if rng.random() < 0.55:
            radius = round(rng.uniform(0.3, 0.8), 2)
            result = result.filter(ImageFilter.GaussianBlur(radius=radius))
            aug_meta["blur_radius"] = radius

        if rng.random() < 0.70:
            noise = Image.effect_noise(result.size, rng.uniform(5.0, 11.0)).convert("RGB")
            result = Image.blend(result, noise, alpha=rng.uniform(0.018, 0.038))
            aug_meta["noise"] = True
    else:
        # Bản scan sạch hơn nhưng vẫn đa dạng nhẹ độ tương phản/nghiêng tối thiểu.
        if rng.random() < 0.35:
            result = ImageEnhance.Contrast(result).enhance(rng.uniform(0.95, 1.05))

    return result, updated_rows, aug_meta


def render_visual_check(
    image: Image.Image,
    rows: list[PrescriptionRow],
    title_caption: str,
    font: ImageFont.FreeTypeFont,
) -> Image.Image:
    """Vẽ đè khung `medicine_row` (tag lề trái) và bảng ground truth để audit trực quan."""
    annotated = image.copy()
    draw = ImageDraw.Draw(annotated)

    palette = [
        (37, 99, 235),
        (5, 150, 105),
        (217, 119, 6),
        (124, 58, 237),
        (220, 38, 38),
        (13, 148, 136),
    ]

    summary_lines = [title_caption]
    for idx, row in enumerate(rows, start=1):
        color = palette[(idx - 1) % len(palette)]
        x1, y1, x2, y2 = row.bbox
        draw.rectangle([x1, y1, x2, y2], outline=color, width=2)
        tag = f"#{idx}"
        tag_x = max(4, x1 - 30) if x1 >= 34 else x2 + 4
        if tag_x + 28 > annotated.width:
            tag_x = max(4, x1 + 4)
        tag_y = max(4, min(annotated.height - 20, (y1 + y2) // 2 - 9))
        tbox = draw.textbbox((tag_x, tag_y), tag, font=font)
        draw.rectangle([tbox[0] - 3, tbox[1] - 2, tbox[2] + 4, tbox[3] + 2], fill=color)
        draw.text((tag_x, tag_y), tag, fill=(255, 255, 255), font=font)

        qty_str = "null" if row.quantity is None else str(row.quantity)
        unit_str = "null" if row.unit is None else row.unit
        strength_str = "null" if row.strength is None else row.strength
        summary_lines.append(
            f"[{idx}] name={row.medicine_name} | strength={strength_str} | qty={qty_str} | unit={unit_str} | lines={len(row.lines)}"
        )

    panel_h = 16 + len(summary_lines) * 20 + 12
    canvas = Image.new("RGB", (annotated.width, annotated.height + panel_h), (248, 250, 252))
    canvas.paste(annotated, (0, 0))
    pdraw = ImageDraw.Draw(canvas)
    pdraw.line([(0, annotated.height), (annotated.width, annotated.height)], fill=(203, 213, 225), width=2)
    py = annotated.height + 10
    for i, line in enumerate(summary_lines):
        color = (30, 64, 175) if i == 0 else (15, 23, 42)
        pdraw.text((16, py), line, fill=color, font=font)
        py += 20
    return canvas


def _validate_single_split(split_dir: Path, split_name: str) -> tuple[dict, set[str], set[str]]:
    """Kiểm tra toàn vẹn một thư mục split và thu thập tập hash + tên thuốc."""
    images_dir = split_dir / "images"
    labels_dir = split_dir / "labels"
    jsonl_file = split_dir / "annotations.jsonl"
    ocr_file = split_dir / "ocr_annotations.json"

    errors: list[str] = []
    hashes: set[str] = set()
    medicine_names: set[str] = set()

    if not images_dir.is_dir():
        errors.append(f"[{split_name}] Thiếu thư mục ảnh: {images_dir}")
    if not labels_dir.is_dir():
        errors.append(f"[{split_name}] Thiếu thư mục nhãn: {labels_dir}")

    entries: list[dict] = []
    if jsonl_file.is_file():
        for ln_no, raw_ln in enumerate(
            jsonl_file.read_text(encoding="utf-8").splitlines(), start=1
        ):
            if raw_ln.strip():
                try:
                    entries.append(json.loads(raw_ln))
                except json.JSONDecodeError as exc:
                    errors.append(f"[{split_name}] JSONL lỗi dòng {ln_no}: {exc}")
    elif ocr_file.is_file():
        entries = json.loads(ocr_file.read_text(encoding="utf-8"))
    else:
        errors.append(f"[{split_name}] Thiếu annotations.jsonl / ocr_annotations.json")

    if errors:
        return {"passed": False, "errors": errors}, hashes, medicine_names

    image_files = sorted(images_dir.glob("*.jpg"))
    label_files = sorted(labels_dir.glob("*.txt"))

    if len(image_files) != len(label_files) or len(image_files) != len(entries):
        errors.append(
            f"[{split_name}] Số lượng không khớp: images={len(image_files)}, "
            f"labels={len(label_files)}, annotations={len(entries)}"
        )

    ann_by_image = {entry["image"]: entry for entry in entries}
    total_rows = 0
    null_quantity_rows = 0
    null_strength_rows = 0
    camera_count = 0
    layout_counts: dict[str, int] = {}

    for img_path in image_files:
        lbl_path = labels_dir / f"{img_path.stem}.txt"
        if not lbl_path.exists():
            errors.append(f"[{split_name}] Thiếu file nhãn cho {img_path.name}")
            continue
        if img_path.name not in ann_by_image:
            errors.append(f"[{split_name}] Thiếu annotation cho {img_path.name}")
            continue

        img_bytes = img_path.read_bytes()
        img_hash = hashlib.sha256(img_bytes).hexdigest()
        if img_hash in hashes:
            errors.append(f"[{split_name}] Trùng SHA-256 nội bộ ở {img_path.name}")
        hashes.add(img_hash)

        try:
            with Image.open(img_path) as probe:
                probe.verify()
            with Image.open(img_path) as opened:
                opened.load()
                width, height = opened.size
        except Exception as exc:
            errors.append(f"[{split_name}] Ảnh hỏng {img_path.name}: {exc}")
            continue

        entry = ann_by_image[img_path.name]
        layout_name = entry.get("layout", "unknown")
        layout_counts[layout_name] = layout_counts.get(layout_name, 0) + 1
        if entry.get("meta", {}).get("augmentation", {}).get("camera_mode"):
            camera_count += 1

        rows = entry.get("rows", [])
        yolo_lines = [
            ln.strip()
            for ln in lbl_path.read_text(encoding="utf-8").splitlines()
            if ln.strip()
        ]
        if not rows:
            errors.append(f"[{split_name}] Không có dòng thuốc: {img_path.name}")
            continue
        if len(yolo_lines) != len(rows):
            errors.append(
                f"[{split_name}] YOLO lines ({len(yolo_lines)}) != rows ({len(rows)}) ở {img_path.name}"
            )
            continue

        for row_idx, (yline, row) in enumerate(zip(yolo_lines, rows), start=1):
            total_rows += 1
            parts = yline.split()
            if len(parts) != 5 or parts[0] != "0":
                errors.append(f"[{split_name}] Nhãn YOLO sai ở {lbl_path.name}: {yline}")
                continue
            try:
                cx, cy, w, h = (float(v) for v in parts[1:])
            except ValueError:
                errors.append(f"[{split_name}] Tọa độ lỗi ở {lbl_path.name}: {yline}")
                continue
            if not all(math.isfinite(v) for v in (cx, cy, w, h)):
                errors.append(f"[{split_name}] NaN/Inf ở {lbl_path.name}")
                continue
            if not (0.0 < w <= 1.0 and 0.0 < h <= 1.0):
                errors.append(f"[{split_name}] Diện tích/kích thước YOLO <=0 hoặc >1 ở {lbl_path.name}")
            if not (0.0 <= cx - w / 2 + 1e-6 and cx + w / 2 <= 1.0 + 1e-6):
                errors.append(f"[{split_name}] Bbox X vượt biên chuẩn hóa ở {lbl_path.name}")
            if not (0.0 <= cy - h / 2 + 1e-6 and cy + h / 2 <= 1.0 + 1e-6):
                errors.append(f"[{split_name}] Bbox Y vượt biên chuẩn hóa ở {lbl_path.name}")

            bbox = row.get("bbox")
            if not isinstance(bbox, list) or len(bbox) != 4:
                errors.append(f"[{split_name}] Thiếu bbox ở {img_path.name}")
                continue
            x1, y1, x2, y2 = bbox
            if not (0 <= x1 < x2 <= width and 0 <= y1 < y2 <= height):
                errors.append(
                    f"[{split_name}] Bbox vượt kích thước ({width}x{height}) ở {img_path.name}: {bbox}"
                )
            if (y2 - y1) < 12 or (x2 - x1) < 30:
                errors.append(f"[{split_name}] Bbox quá nhỏ ở {img_path.name}: {bbox}")

            gt = row.get("ground_truth") or {}
            med_name = row.get("name") or gt.get("name")
            if not isinstance(med_name, str) or not med_name.strip():
                errors.append(f"[{split_name}] Thiếu name ở {img_path.name}")
            else:
                medicine_names.add(med_name)

            lines = row.get("lines")
            raw_text = row.get("raw_text")
            if not isinstance(lines, list) or not lines or any(not str(l).strip() for l in lines):
                errors.append(f"[{split_name}] `lines` rỗng ở {img_path.name}")
            if not isinstance(raw_text, str) or not raw_text.strip():
                errors.append(f"[{split_name}] `raw_text` rỗng ở {img_path.name}")

            strength = gt.get("strength")
            if strength is None:
                null_strength_rows += 1
            elif not isinstance(strength, str) or not strength.strip():
                errors.append(f"[{split_name}] `strength` sai ở {img_path.name}")

            qty = gt.get("quantity")
            unit = gt.get("unit")
            if qty is None:
                null_quantity_rows += 1
                if unit is not None:
                    errors.append(f"[{split_name}] `unit` phải null khi `quantity` null ở {img_path.name}")
            else:
                if not isinstance(qty, int) or isinstance(qty, bool) or not (1 <= qty <= 999):
                    errors.append(f"[{split_name}] `quantity` sai ở {img_path.name}: {qty}")
                if unit is not None and (not isinstance(unit, str) or not unit.strip()):
                    errors.append(f"[{split_name}] `unit` sai ở {img_path.name}")

    summary = {
        "passed": len(errors) == 0,
        "total_images": len(image_files),
        "total_labels": len(label_files),
        "total_medicine_rows": total_rows,
        "null_quantity_rows": null_quantity_rows,
        "null_strength_rows": null_strength_rows,
        "camera_augmented_images": camera_count,
        "distinct_medicines": len(medicine_names),
        "layout_distribution": layout_counts,
        "error_count": len(errors),
        "errors": errors[:25],
    }
    return summary, hashes, medicine_names


def validate_dataset(dataset_dir: Path) -> dict:
    """Kiểm tra toàn vẹn dataset đơn lẻ (prototype) hoặc dataset đa split (`dataset_v1` / `dataset_v2_hospital`)."""
    has_train_val = (dataset_dir / "train").is_dir() and (dataset_dir / "val").is_dir()
    has_test = (dataset_dir / "test").is_dir()
    if has_train_val:
        active_splits = ("train", "val", "test") if has_test else ("train", "val")
        split_reports: dict[str, dict] = {}
        split_hashes: dict[str, set[str]] = {}
        split_meds: dict[str, set[str]] = {}
        all_errors: list[str] = []

        for split_name in active_splits:
            rep, hashes, meds = _validate_single_split(dataset_dir / split_name, split_name)
            split_reports[split_name] = rep
            split_hashes[split_name] = hashes
            split_meds[split_name] = meds
            all_errors.extend(rep.get("errors", []))

        # Kiểm tra chống rò rỉ dữ liệu giữa các tập.
        hash_overlap_tv = len(split_hashes["train"] & split_hashes["val"])
        hash_overlap_tt = len(split_hashes["train"] & split_hashes["test"]) if has_test else 0
        hash_overlap_vt = len(split_hashes["val"] & split_hashes["test"]) if has_test else 0
        med_overlap_tv = sorted(split_meds["train"] & split_meds["val"])
        med_overlap_tt = sorted(split_meds["train"] & split_meds["test"]) if has_test else []
        med_overlap_vt = sorted(split_meds["val"] & split_meds["test"]) if has_test else []

        if any((hash_overlap_tv, hash_overlap_tt, hash_overlap_vt)):
            all_errors.append("Phát hiện trùng lặp hash ảnh giữa các split!")
        if med_overlap_tv or med_overlap_tt or med_overlap_vt:
            all_errors.append(
                f"Phát hiện trùng tên thuốc giữa các split: tv={med_overlap_tv}, tt={med_overlap_tt}, vt={med_overlap_vt}"
            )

        total_images = sum(r.get("total_images", 0) for r in split_reports.values())
        total_rows = sum(r.get("total_medicine_rows", 0) for r in split_reports.values())
        report = {
            "passed": len(all_errors) == 0,
            "dataset_dir": str(dataset_dir),
            "total_images": total_images,
            "total_medicine_rows": total_rows,
            "splits": split_reports,
            "leakage_check": {
                "zero_hash_leakage": (hash_overlap_tv + hash_overlap_tt + hash_overlap_vt) == 0,
                "zero_medicine_pool_overlap": not (med_overlap_tv or med_overlap_tt or med_overlap_vt),
                "hash_overlaps": {
                    "train_val": hash_overlap_tv,
                    "train_test": hash_overlap_tt,
                    "val_test": hash_overlap_vt,
                },
                "medicine_overlaps": {
                    "train_val": med_overlap_tv,
                    "train_test": med_overlap_tt,
                    "val_test": med_overlap_vt,
                },
            },
            "error_count": len(all_errors),
            "errors": all_errors[:50],
        }
        (dataset_dir / "validation_report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8"
        )
        return report

    summary, _, _ = _validate_single_split(dataset_dir, dataset_dir.name)
    report = {"dataset_dir": str(dataset_dir), **summary}
    (dataset_dir / "validation_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return report


def _generate_split(
    *,
    split_name: str,
    count: int,
    split_dir: Path,
    seed: int,
    families: list[FontFamilySet],
    visual_dir: Path | None = None,
    target_visual_layouts: set[str] | None = None,
    camera_probability: float = 0.65,
) -> dict:
    rng = random.Random(seed)
    pool = SPLIT_POOLS.get(split_name)
    audit_font = families[0].small

    images_dir = split_dir / "images"
    labels_dir = split_dir / "labels"
    images_dir.mkdir(parents=True, exist_ok=True)
    labels_dir.mkdir(parents=True, exist_ok=True)
    if visual_dir is not None:
        visual_dir.mkdir(parents=True, exist_ok=True)

    jsonl_path = split_dir / "annotations.jsonl"
    ocr_json_path = split_dir / "ocr_annotations.json"
    all_entries: list[dict] = []

    with jsonl_path.open("w", encoding="utf-8") as jf:
        for idx in range(count):
            rx = generate_realistic_prescription(rng, families, pool=pool)
            aug_image, aug_rows, aug_meta = apply_augmentation(
                rx.image, rng, rx.rows, camera_probability=camera_probability
            )
            final_rx = SyntheticPrescription(
                image=aug_image,
                rows=aug_rows,
                layout=rx.layout,
                meta={**rx.meta, "augmentation": aug_meta},
            )

            stem = f"{split_name}_{idx:05d}"
            img_path = images_dir / f"{stem}.jpg"
            final_rx.image.save(
                img_path, "JPEG", quality=int(aug_meta.get("jpeg_quality", 90))
            )
            img_sha = hashlib.sha256(img_path.read_bytes()).hexdigest()

            lbl_path = labels_dir / f"{stem}.txt"
            lbl_path.write_text("\n".join(final_rx.yolo_labels()) + "\n", encoding="utf-8")

            if (
                visual_dir is not None
                and target_visual_layouts is not None
                and final_rx.layout in target_visual_layouts
                and aug_meta["camera_mode"]
            ):
                target_visual_layouts.remove(final_rx.layout)
                caption = (
                    f"{split_name}/{img_path.name} | layout={final_rx.layout} "
                    f"| font={rx.meta.get('font')} | cam={aug_meta['camera_mode']} "
                    f"| q={aug_meta['jpeg_quality']} | angle={aug_meta['angle_deg']}°"
                )
                audit_img = render_visual_check(
                    final_rx.image, final_rx.rows, caption, audit_font
                )
                audit_img.save(visual_dir / f"audit_{stem}.jpg", "JPEG", quality=92)

            entry = {
                "image": img_path.name,
                "split": split_name,
                "width": final_rx.image.width,
                "height": final_rx.image.height,
                "sha256": img_sha,
                "layout": final_rx.layout,
                "font": rx.meta.get("font"),
                "meta": final_rx.meta,
                "rows": final_rx.ocr_annotations(),
            }
            jf.write(json.dumps(entry, ensure_ascii=False) + "\n")
            all_entries.append(entry)

            if (idx + 1) % 200 == 0 or (idx + 1) == count:
                print(f"  [{split_name}] Đã sinh {idx + 1}/{count} ảnh...")

    ocr_json_path.write_text(
        json.dumps(all_entries, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return {"split": split_name, "count": count}


def generate_dataset_v1(
    output_dir: Path,
    *,
    train_count: int = 2000,
    val_count: int = 300,
    test_count: int = 300,
    base_seed: int = 202612,
    visual_check_count: int = 5,
) -> dict:
    """Sinh dataset chính thức `dataset_v1` gồm train/val/test tách nguồn chống leakage."""
    families = _load_font_families()
    visual_dir = output_dir / "visual_check"
    visual_dir.mkdir(parents=True, exist_ok=True)

    # Phân bổ ảnh visual_check: test trước -> val -> train để phủ đủ cả 5 layout + hiệu ứng camera.
    remaining_layouts = set(ALL_LAYOUTS[:visual_check_count]) if visual_check_count <= len(ALL_LAYOUTS) else set(ALL_LAYOUTS)

    split_specs = [
        ("test", test_count, base_seed + 50000),
        ("val", val_count, base_seed + 20000),
        ("train", train_count, base_seed + 1000),
    ]
    for s_name, s_count, s_seed in split_specs:
        _generate_split(
            split_name=s_name,
            count=s_count,
            split_dir=output_dir / s_name,
            seed=s_seed,
            families=families,
            visual_dir=visual_dir,
            target_visual_layouts=remaining_layouts,
            camera_probability=0.65,
        )

    yaml_file = output_dir / "data.yaml"
    yaml_file.write_text(
        "# Dataset chính thức Phase 4 — zero data leakage giữa train/val/test\n"
        "path: .\n"
        "train: train/images\n"
        "val: val/images\n"
        "test: test/images\n"
        "\n"
        "names:\n"
        "  0: medicine_row\n",
        encoding="utf-8",
    )

    report = validate_dataset(output_dir)
    print(
        f"\nHoàn tất dataset_v1: total={report['total_images']} ảnh, "
        f"rows={report['total_medicine_rows']}, passed={report['passed']}, "
        f"errors={report['error_count']}"
    )
    return report


def generate_dataset(
    count: int,
    output_dir: Path,
    seed: int = 42,
    *,
    visual_check_count: int = 10,
    realistic: bool = True,
) -> dict:
    """Sinh dataset đơn lẻ (prototype) và chạy validator."""
    rng = random.Random(seed)
    families = _load_font_families()
    fonts = [family.regular for family in families]
    audit_font = families[0].small

    images_dir = output_dir / "images"
    labels_dir = output_dir / "labels"
    visual_dir = output_dir / "visual_check"
    images_dir.mkdir(parents=True, exist_ok=True)
    labels_dir.mkdir(parents=True, exist_ok=True)
    if visual_check_count > 0:
        visual_dir.mkdir(parents=True, exist_ok=True)

    visual_indices: set[int] = set()
    if visual_check_count > 0 and count > 0:
        step = max(1, count // visual_check_count)
        visual_indices = set(range(0, count, step)[:visual_check_count])

    annotations = []
    jsonl_path = output_dir / "annotations.jsonl"
    with jsonl_path.open("w", encoding="utf-8") as jf:
        for index in range(count):
            if realistic:
                prescription = generate_realistic_prescription(rng, families)
            else:
                prescription = _generate_legacy_prescription(rng, fonts)

            aug_image, aug_rows, aug_meta = apply_augmentation(
                prescription.image, rng, prescription.rows, camera_probability=0.65
            )
            final_rx = SyntheticPrescription(
                image=aug_image,
                rows=aug_rows,
                layout=prescription.layout,
                meta={**prescription.meta, "augmentation": aug_meta},
            )

            name = f"rx_{index:05d}"
            image_path = images_dir / f"{name}.jpg"
            final_rx.image.save(
                image_path, "JPEG", quality=int(aug_meta.get("jpeg_quality", 90))
            )

            label_path = labels_dir / f"{name}.txt"
            label_path.write_text("\n".join(final_rx.yolo_labels()) + "\n", encoding="utf-8")

            if index in visual_indices:
                caption = (
                    f"{image_path.name} | layout={final_rx.layout} | font={prescription.meta.get('font')} "
                    f"| size={final_rx.image.size[0]}x{final_rx.image.size[1]} | angle={aug_meta['angle_deg']}°"
                )
                audit_img = render_visual_check(final_rx.image, final_rx.rows, caption, audit_font)
                audit_img.save(visual_dir / f"audit_{name}.jpg", "JPEG", quality=92)

            entry = {
                "image": image_path.name,
                "width": final_rx.image.width,
                "height": final_rx.image.height,
                "layout": final_rx.layout,
                "font": prescription.meta.get("font"),
                "meta": final_rx.meta,
                "rows": final_rx.ocr_annotations(),
            }
            jf.write(json.dumps(entry, ensure_ascii=False) + "\n")
            annotations.append(entry)

    (output_dir / "ocr_annotations.json").write_text(
        json.dumps(annotations, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    (output_dir / "data.yaml").write_text(
        "# Dataset cho YOLOv8n phát hiện dòng thuốc (Phase 4)\n"
        "path: .\n"
        "train: images\n"
        "val: images\n"
        "\n"
        "names:\n"
        "  0: medicine_row\n",
        encoding="utf-8",
    )
    return validate_dataset(output_dir)


def generate_hospital_dataset(
    output_dir: Path,
    *,
    zip_path: Path | None = None,
    train_count: int = 600,
    val_count: int = 100,
    base_seed: int = 202613,
    visual_check_count: int = 5,
) -> dict:
    """Sinh gói dữ liệu bổ sung đơn bệnh viện (`hospital_rx`) kèm file zip tối ưu cho Colab."""
    import zipfile

    families = _load_font_families()
    audit_font = families[0].small
    visual_dir = output_dir / "visual_check"
    visual_dir.mkdir(parents=True, exist_ok=True)

    for split_name, count, s_seed in (
        ("val", val_count, base_seed + 2000),
        ("train", train_count, base_seed + 100),
    ):
        rng = random.Random(s_seed)
        split_dir = output_dir / split_name
        images_dir = split_dir / "images"
        labels_dir = split_dir / "labels"
        images_dir.mkdir(parents=True, exist_ok=True)
        labels_dir.mkdir(parents=True, exist_ok=True)

        jsonl_path = split_dir / "annotations.jsonl"
        entries: list[dict] = []
        vis_step = max(1, count // max(1, visual_check_count))
        with jsonl_path.open("w", encoding="utf-8") as jf:
            for idx in range(count):
                rx = generate_hospital_prescription(rng, families, split_name=split_name)
                aug_img, aug_rows, aug_meta = apply_hospital_augmentation(rx.image, rng, rx.rows)
                final_rx = SyntheticPrescription(
                    image=aug_img,
                    rows=aug_rows,
                    layout="hospital_rx",
                    meta={**rx.meta, "augmentation": aug_meta},
                )
                stem = f"hosp_{split_name}_{idx:05d}"
                img_path = images_dir / f"{stem}.jpg"
                final_rx.image.save(img_path, "JPEG", quality=int(aug_meta["jpeg_quality"]))
                img_sha = hashlib.sha256(img_path.read_bytes()).hexdigest()

                lbl_path = labels_dir / f"{stem}.txt"
                lbl_path.write_text("\n".join(final_rx.yolo_labels()) + "\n", encoding="utf-8")

                if split_name == "val" and idx % vis_step == 0 and len(list(visual_dir.glob("*.jpg"))) < visual_check_count:
                    caption = f"{stem}.jpg | hospital_rx | angle={aug_meta['angle_deg']}° | bordered={aug_meta['bordered']}"
                    audit = render_visual_check(final_rx.image, final_rx.rows, caption, audit_font)
                    audit.save(visual_dir / f"audit_{stem}.jpg", "JPEG", quality=92)

                entry = {
                    "image": img_path.name,
                    "split": split_name,
                    "width": final_rx.image.width,
                    "height": final_rx.image.height,
                    "sha256": img_sha,
                    "layout": "hospital_rx",
                    "font": rx.meta.get("font"),
                    "meta": final_rx.meta,
                    "rows": final_rx.ocr_annotations(),
                }
                jf.write(json.dumps(entry, ensure_ascii=False) + "\n")
                entries.append(entry)
                if (idx + 1) % 200 == 0 or (idx + 1) == count:
                    print(f"  [hospital/{split_name}] Đã sinh {idx + 1}/{count} ảnh...")

        (split_dir / "ocr_annotations.json").write_text(
            json.dumps(entries, ensure_ascii=False, indent=2), encoding="utf-8"
        )

    yaml_file = output_dir / "data.yaml"
    yaml_file.write_text(
        "# Dataset bổ sung đơn bệnh viện (`hospital_rx`) cho fine-tune YOLOv8n trên Colab\n"
        "path: /content/dataset_v2_hospital\n"
        "train: train/images\n"
        "val: val/images\n"
        "\n"
        "nc: 1\n"
        "names:\n"
        "  - medicine_row\n",
        encoding="utf-8",
    )

    report = validate_dataset(output_dir)
    if zip_path is not None and report["passed"]:
        zip_path.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            zf.write(yaml_file, "data.yaml")
            for sp in ("train", "val"):
                for sub in ("images", "labels"):
                    for fp in sorted((output_dir / sp / sub).iterdir()):
                        if fp.is_file():
                            zf.write(fp, f"{sp}/{sub}/{fp.name}")
        report["zip_path"] = str(zip_path)
        report["zip_bytes"] = zip_path.stat().st_size
    return report


def generate_mixed_v3_dataset(
    output_dir: Path,
    *,
    v1_dir: Path = Path("data/dataset_v1"),
    zip_path: Path | None = None,
    hospital_train_count: int = 700,
    hospital_val_count: int = 100,
    base_seed: int = 202614,
    visual_check_count: int = 5,
) -> dict:
    """Trộn dataset_v1 (2000 train + 300 val) với hospital_rx thu nhỏ (700 train + 100 val)."""
    import shutil
    import zipfile

    if output_dir.exists():
        shutil.rmtree(output_dir)
    families = _load_font_families()
    audit_font = families[0].small
    visual_dir = output_dir / "visual_check"
    visual_dir.mkdir(parents=True, exist_ok=True)

    # Thu thập tập SHA-256 của dataset_v1/test để xác minh 0 rò rỉ sang tập gộp v3.
    test_hashes: set[str] = set()
    test_img_dir = v1_dir / "test" / "images"
    if test_img_dir.is_dir():
        for tp in test_img_dir.glob("*.jpg"):
            test_hashes.add(hashlib.sha256(tp.read_bytes()).hexdigest())

    for split_name, hosp_count, s_seed in (
        ("val", hospital_val_count, base_seed + 2000),
        ("train", hospital_train_count, base_seed + 100),
    ):
        split_dir = output_dir / split_name
        images_dir = split_dir / "images"
        labels_dir = split_dir / "labels"
        images_dir.mkdir(parents=True, exist_ok=True)
        labels_dir.mkdir(parents=True, exist_ok=True)

        merged_entries: list[dict] = []
        src_split = v1_dir / split_name
        for fp in sorted((src_split / "images").glob("*.jpg")):
            shutil.copy2(fp, images_dir / fp.name)
        for fp in sorted((src_split / "labels").glob("*.txt")):
            shutil.copy2(fp, labels_dir / fp.name)
        src_jsonl = src_split / "annotations.jsonl"
        if src_jsonl.is_file():
            for ln in src_jsonl.read_text(encoding="utf-8").splitlines():
                if ln.strip():
                    merged_entries.append(json.loads(ln))

        rng = random.Random(s_seed)
        vis_step = max(1, hosp_count // max(1, visual_check_count))
        for idx in range(hosp_count):
            rx = generate_hospital_prescription(rng, families, split_name=split_name)
            aug_img, aug_rows, aug_meta = apply_hospital_augmentation(rx.image, rng, rx.rows)
            final_rx = SyntheticPrescription(
                image=aug_img,
                rows=aug_rows,
                layout="hospital_rx",
                meta={**rx.meta, "augmentation": aug_meta},
            )
            stem = f"hosp_{split_name}_{idx:05d}"
            img_path = images_dir / f"{stem}.jpg"
            final_rx.image.save(img_path, "JPEG", quality=int(aug_meta["jpeg_quality"]))
            img_sha = hashlib.sha256(img_path.read_bytes()).hexdigest()

            lbl_path = labels_dir / f"{stem}.txt"
            lbl_path.write_text("\n".join(final_rx.yolo_labels()) + "\n", encoding="utf-8")

            if split_name == "val" and idx % vis_step == 0 and len(list(visual_dir.glob("*.jpg"))) < visual_check_count:
                avg_h_pct = (
                    sum((r.bbox[3] - r.bbox[1]) for r in final_rx.rows)
                    / max(1, len(final_rx.rows))
                    / max(1, final_rx.image.height)
                    * 100.0
                )
                caption = (
                    f"{stem}.jpg | hospital_rx | row_h~{avg_h_pct:.1f}% | "
                    f"persp={aug_meta['perspective']} | angle={aug_meta['angle_deg']}°"
                )
                audit = render_visual_check(final_rx.image, final_rx.rows, caption, audit_font)
                audit.save(visual_dir / f"audit_{stem}.jpg", "JPEG", quality=92)

            merged_entries.append(
                {
                    "image": img_path.name,
                    "split": split_name,
                    "width": final_rx.image.width,
                    "height": final_rx.image.height,
                    "sha256": img_sha,
                    "layout": "hospital_rx",
                    "font": rx.meta.get("font"),
                    "meta": final_rx.meta,
                    "rows": final_rx.ocr_annotations(),
                }
            )
            if (idx + 1) % 250 == 0 or (idx + 1) == hosp_count:
                print(f"  [mixed_v3/{split_name}] Đã trộn {len(merged_entries)} ảnh...")

        with (split_dir / "annotations.jsonl").open("w", encoding="utf-8") as jf:
            for item in merged_entries:
                jf.write(json.dumps(item, ensure_ascii=False) + "\n")
        (split_dir / "ocr_annotations.json").write_text(
            json.dumps(merged_entries, ensure_ascii=False, indent=2), encoding="utf-8"
        )

    yaml_file = output_dir / "data.yaml"
    yaml_file.write_text(
        "# Dataset gộp v3 (dataset_v1 + hospital_rx chuẩn tỷ lệ) cho train sạch trên Colab\n"
        "path: /content/dataset_v3_mixed\n"
        "train: train/images\n"
        "val: val/images\n"
        "\n"
        "nc: 1\n"
        "names:\n"
        "  - medicine_row\n",
        encoding="utf-8",
    )

    report = validate_dataset(output_dir)
    # Kiểm tra thêm hash trùng với dataset_v1/test.
    v3_hashes: set[str] = set()
    for sp in ("train", "val"):
        for fp in (output_dir / sp / "images").glob("*.jpg"):
            v3_hashes.add(hashlib.sha256(fp.read_bytes()).hexdigest())
    test_overlap = len(v3_hashes & test_hashes)
    report["leakage_check"]["test_hash_overlap"] = test_overlap
    if test_overlap > 0:
        report["passed"] = False
        report["error_count"] = report.get("error_count", 0) + 1
        report["errors"].append(f"Phát hiện {test_overlap} ảnh trùng hash với dataset_v1/test!")
    (output_dir / "validation_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    if zip_path is not None and report["passed"]:
        zip_path.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            zf.write(yaml_file, "data.yaml")
            for sp in ("train", "val"):
                for sub in ("images", "labels"):
                    for fp in sorted((output_dir / sp / sub).iterdir()):
                        if fp.is_file():
                            zf.write(fp, f"{sp}/{sub}/{fp.name}")
        report["zip_path"] = str(zip_path)
        report["zip_bytes"] = zip_path.stat().st_size
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Sinh và kiểm tra dataset đơn thuốc giả")
    parser.add_argument("--dataset-v1", action="store_true", help="Sinh tập train/val/test chính thức (2.600 ảnh)")
    parser.add_argument("--hospital-v2", action="store_true", help="Sinh tập đơn bệnh viện (`hospital_rx`, 600 train + 100 val)")
    parser.add_argument("--mixed-v3", action="store_true", help="Tạo dataset gộp v3 (dataset_v1 + hospital_rx)")
    parser.add_argument("--v1-dir", type=Path, default=Path("data/dataset_v1"), help="Thư mục dataset_v1 gốc")
    parser.add_argument("--count", type=int, default=150, help="Số ảnh (chế độ đơn lẻ)")
    parser.add_argument("--train-count", type=int, default=None)
    parser.add_argument("--val-count", type=int, default=None)
    parser.add_argument("--test-count", type=int, default=300)
    parser.add_argument("--out", type=Path, default=Path("data/prototype"), help="Thư mục output")
    parser.add_argument("--zip-out", type=Path, default=None, help="Đường dẫn file .zip xuất ra (tuỳ chọn)")
    parser.add_argument("--seed", type=int, default=42, help="Random seed")
    parser.add_argument("--visual-check", type=int, default=5, help="Số ảnh audit trực quan")
    parser.add_argument("--validate-only", action="store_true", help="Chỉ kiểm tra tính toàn vẹn")
    args = parser.parse_args()

    if args.validate_only:
        report = validate_dataset(args.out)
        print(json.dumps(report, ensure_ascii=False, indent=2))
        raise SystemExit(0 if report["passed"] else 1)

    if args.mixed_v3:
        out_dir = args.out if args.out != Path("data/prototype") else Path("data/dataset_v3_mixed")
        zip_out = args.zip_out or Path("data/dataset_v3_mixed.zip")
        report = generate_mixed_v3_dataset(
            out_dir,
            v1_dir=args.v1_dir,
            zip_path=zip_out,
            hospital_train_count=args.train_count if args.train_count is not None else 700,
            hospital_val_count=args.val_count if args.val_count is not None else 100,
            visual_check_count=args.visual_check,
        )
        print(json.dumps({k: v for k, v in report.items() if k != "splits"}, ensure_ascii=False, indent=2))
    elif args.hospital_v2:
        out_dir = args.out if args.out != Path("data/prototype") else Path("data/dataset_v2_hospital")
        zip_out = args.zip_out or Path("data/dataset_v2_hospital.zip")
        report = generate_hospital_dataset(
            out_dir,
            zip_path=zip_out,
            train_count=args.train_count if args.train_count is not None else 600,
            val_count=args.val_count if args.val_count is not None else 100,
            visual_check_count=args.visual_check,
        )
        print(json.dumps({k: v for k, v in report.items() if k != "splits"}, ensure_ascii=False, indent=2))
    elif args.dataset_v1:
        report = generate_dataset_v1(
            args.out,
            train_count=args.train_count if args.train_count is not None else 2000,
            val_count=args.val_count if args.val_count is not None else 300,
            test_count=args.test_count,
            visual_check_count=args.visual_check,
        )
    else:
        report = generate_dataset(
            args.count, args.out, args.seed, visual_check_count=args.visual_check
        )

    if not report["passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
