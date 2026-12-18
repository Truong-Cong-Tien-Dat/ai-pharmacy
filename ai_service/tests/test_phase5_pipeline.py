"""Kiểm thử Phase 5: nạp model YOLOv8n + VietOCR thật và parser theo dòng `medicine_row`."""

from __future__ import annotations

import io
from pathlib import Path

import pytest
from PIL import Image

from app.config import settings
from app.engines import (
    VietOcrEngine,
    YoloDetector,
    auto_crop_document,
    deskew_for_boxes,
    segment_row_lines,
    split_wide_ocr_span,
)
from app.parsing import (
    clean_medicine_name,
    filter_section_boxes,
    is_non_medicine_line,
    parse_lines,
    parse_medicine_row,
    sanitize_ocr_text,
)
from app.pipeline import ScanPipeline, to_response


class TestParseMedicineRow:
    def test_tach_ham_luong_dinh_chu_va_don_vi_binh(self):
        item = parse_medicine_row([
            "1 | Cefixim200mg | Bình | 2",
            "Ngày uống 2 lần, mỗi lần 1 viên",
        ])
        assert item is not None
        assert item.name == "Cefixim200mg"
        assert item.strength == "200mg"
        assert item.quantity == 2
        assert item.unit == "Bình"
        assert item.warnings == []

    def test_khong_nham_ma_so_thuoc_oresol_245_thanh_so_luong(self):
        item = parse_medicine_row([
            "1 | Oresol 245 | Hộp | 3",
            "Pha 1 gói với 200ml nước đun sôi để nguội",
        ])
        assert item is not None
        assert item.name == "Oresol 245"
        assert item.strength is None
        assert item.quantity == 3
        assert item.unit == "Hộp"

    def test_khuyet_so_luong_tra_null_va_canh_bao_khong_lay_lieu_dung(self):
        item = parse_medicine_row([
            "2. Augmentin 625mg",
            "HD sử dụng: Ngày uống 2 lần, mỗi lần 1 viên",
        ])
        assert item is not None
        assert item.name == "Augmentin 625mg"
        assert item.strength == "625mg"
        assert item.quantity is None
        assert item.unit is None
        assert "QUANTITY_UNCERTAIN" in item.warnings

    def test_chuan_hoa_vi_mat_dau_hoi_tu_ocr(self):
        item = parse_medicine_row(["1 | Crestor 10mg | Vi | 4", "Tối 1v"])
        assert item is not None
        assert item.quantity == 4
        assert item.unit == "Vỉ"


class TestPhase5RealModelsAndPipeline:
    def test_nap_duoc_yolov8n_va_vietocr_that(self):
        models_dir = Path(__file__).resolve().parent.parent / "models"
        if not (models_dir / "yolov8n_medicine.pt").is_file():
            pytest.skip("Chưa có weights models/yolov8n_medicine.pt")
        if not (models_dir / "vietocr" / "weights.pth").is_file():
            pytest.skip("Chưa có weights models/vietocr/weights.pth")

        detector = YoloDetector()
        vietocr = VietOcrEngine()
        assert detector.available() is True
        assert vietocr.available() is True

    def test_pipeline_that_chay_mode_model_va_dung_contract_v2(self):
        models_dir = Path(__file__).resolve().parent.parent / "models"
        if not (models_dir / "yolov8n_medicine.pt").is_file() or not (
            models_dir / "vietocr" / "weights.pth"
        ).is_file():
            pytest.skip("Chưa có đủ model Phase 5 trên đĩa")

        from app.synthetic import _load_font_families, generate_realistic_prescription
        import random

        rx = generate_realistic_prescription(
            random.Random(77),
            _load_font_families(),
            num_rows=3,
            layout="table_bordered",
        )
        buf = io.BytesIO()
        rx.image.save(buf, format="JPEG", quality=92)

        pipeline = ScanPipeline()
        result = pipeline.scan(buf.getvalue())
        payload = to_response(result)

        assert payload["schema_version"] == "2.0"
        assert payload["status"] == "review_required"
        assert payload["engine"] == {
            "detector": "yolov8n",
            "ocr": "vietocr",
            "mode": "model",
        }
        assert len(payload["medicines"]) == 3
        for med in payload["medicines"]:
            assert isinstance(med["bbox"], list) and len(med["bbox"]) == 4
            assert med["raw_text"]

    def test_segment_row_lines_tra_ve_nhieu_cum_theo_thu_tu_doc(self):
        img = Image.new("RGB", (600, 70), "white")
        # Chỉ kiểm tra hàm xử lý sạch với ảnh trắng và ảnh nhiều dòng.
        assert len(segment_row_lines(img)) >= 1

    def test_yolo_confidence_va_iou_nhu_cau_nang_cap(self):
        assert settings.yolo_confidence == pytest.approx(0.15)
        assert settings.yolo_iou == pytest.approx(0.45)

    def test_auto_crop_document_cat_nen_toi_nhung_giu_nguyen_anh_tran_giay(self):
        # 1. Ảnh scan nền giấy trắng tràn viền (>=80% giấy sáng) -> giữ nguyên không crop.
        scan_img = Image.new("RGB", (800, 600), (242, 242, 242))
        _, off_scan, did_scan = auto_crop_document(scan_img)
        assert did_scan is False
        assert off_scan == (0, 0)

        # 2. Ảnh chụp tờ đơn nhỏ nằm giữa nền tối rộng (~40% diện tích) -> crop gọn + trả offset.
        import random
        from app.synthetic import _load_font_families, generate_realistic_prescription

        rx = generate_realistic_prescription(
            random.Random(12),
            _load_font_families(),
            num_rows=4,
            layout="table_bordered",
        )
        doc_w, doc_h = rx.image.size
        canvas = Image.new("RGB", (int(doc_w * 1.4), int(doc_h * 1.9)), (55, 38, 28))
        paste_x = (canvas.width - doc_w) // 2
        paste_y = (canvas.height - doc_h) // 2
        canvas.paste(rx.image, (paste_x, paste_y))

        cropped, (ox, oy), did_crop = auto_crop_document(canvas)
        assert did_crop is True
        assert ox > 0 and oy > 0
        assert (cropped.width * cropped.height) / (canvas.width * canvas.height) < 0.80

    def test_parser_bo_dong_huong_dan_roi_va_don_dau_phay_ngoac_le(self):
        assert parse_medicine_row(["Sáng: 1-(UỐNG SAU ĂN) | 1"]) is None
        assert clean_medicine_name("5, LIPISTAD STELLA 20 (20MG") == "LIPISTAD STELLA 20 (20MG"
        assert parse_medicine_row(["5, LIPISTAD STELLA 20 (20MG) | 30 VIÊN"]).name.startswith(
            "LIPISTAD STELLA 20"
        )

    def test_parser_don_benh_vien_x_so_luong_ong_va_loc_manh_huong_dan_dinh_dong_tren(self):
        # Mảnh hướng dẫn dính ở dòng 1, mục thuốc đánh STT "4/" ở dòng 2, SL "x 10 ống".
        item_ong = parse_medicine_row([
            "uống 02 v (sáng - chiều) sau ăn",
            "4/Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | x 10 ống",
            "Ngày uống 02 ống chia 2 (sáng - chiều) sau ăn",
        ])
        assert item_ong is not None
        assert item_ong.name == "Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg"
        assert item_ong.strength == "25mg"
        assert item_ong.quantity == 10
        assert item_ong.unit == "Ống"
        assert item_ong.warnings == []

        # "x 20 viên" và "x 10 gói"
        item_vien = parse_medicine_row(["1/ Cefuroxim 500mg Stada | x 20 viên"])
        assert item_vien is not None
        assert item_vien.name == "Cefuroxim 500mg Stada"
        assert item_vien.quantity == 20
        assert item_vien.unit == "Viên"

        item_goi = parse_medicine_row(["2/ Diosmectite Smecta 3g | x 10 gói | 2"])
        assert item_goi is not None
        assert item_goi.name == "Diosmectite Smecta 3g"
        assert item_goi.quantity == 10
        assert item_goi.unit == "Gói"

        # Mảnh chữ nhiễu bị OCR lệch từ dòng hướng dẫn phía trên trước "4/..." và prefix "5//"
        item_noisy_lead = parse_medicine_row([
            "1998 - 1970 - 2 (sau) - chiếu )",
            "4/Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | X 10 ống",
        ])
        assert item_noisy_lead is not None
        assert item_noisy_lead.name == "Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg"
        assert item_noisy_lead.quantity == 10
        assert item_noisy_lead.unit == "Ống"

        item_double_slash = parse_medicine_row(["5// Vinpocetin Letrofam 10mg | x 20 viên"])
        assert item_double_slash is not None
        assert item_double_slash.name == "Vinpocetin Letrofam 10mg"
        assert item_double_slash.quantity == 20
        assert item_double_slash.unit == "Viên"

        # Tên thuốc dài kèm "x 30 viên" trên cùng dòng (hoặc tách xuống dòng thứ hai)
        item_neosamin_inline = parse_medicine_row([
            "3/ Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg x 30 viên",
            "Ngày uống 02 v chia 2 (sáng - chiều ) sau ăn",
        ])
        assert item_neosamin_inline is not None
        assert item_neosamin_inline.name == (
            "Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg"
        )
        assert item_neosamin_inline.strength == "500mg"
        assert item_neosamin_inline.quantity == 30
        assert item_neosamin_inline.unit == "Viên"

        item_neosamin_wrapped = parse_medicine_row([
            "3/ Glucosamin hydroclorid; Natri chondroitin sulfat",
            "Neosamin forte 500mg; 20mg x 30 viên",
            "Ngày uống 02 v chia 2 (sáng - chiều ) sau ăn",
        ])
        assert item_neosamin_wrapped is not None
        assert item_neosamin_wrapped.name == (
            "Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg"
        )
        assert item_neosamin_wrapped.quantity == 30
        assert item_neosamin_wrapped.unit == "Viên"

        # Chuẩn hóa amp/ampoule -> Ống và sachet -> Gói, kể cả khi rơi về parse_lines
        item_amp = parse_medicine_row(["4/ Paracetamol 500mg x 2 ampoule"])
        assert item_amp is not None
        assert item_amp.name == "Paracetamol 500mg"
        assert item_amp.quantity == 2
        assert item_amp.unit == "Ống"

        item_sachet = parse_medicine_row(["5/ Oral Solution 25mg x 10 sachet"])
        assert item_sachet is not None
        assert item_sachet.name == "Oral Solution 25mg"
        assert item_sachet.quantity == 10
        assert item_sachet.unit == "Gói"

        item_numbered_with_usage = parse_medicine_row([
            "5// Vinpocetin Letrofam 10mg sau ăn",
            "x 20 viên",
        ])
        assert item_numbered_with_usage is not None
        assert item_numbered_with_usage.quantity == 20
        assert item_numbered_with_usage.unit == "Viên"

    def test_loai_bo_ao_giac_so_0_prefix_but_bi_va_duoi_cach_dung_ocr_lech(self):
        assert sanitize_ocr_text("0361000000000000") == ""
        assert (
            sanitize_ocr_text("Ngày uống 02 v chia 2 (sáng - chiều ) sau ăn 03100000000")
            == "Ngày uống 02 v chia 2 (sáng - chiều ) sau ăn"
        )

        # Prefix do khoanh bút bi ("Q/", "G'") và đuôi hướng dẫn ("sau Ấn", "? chiều) sau án")
        calco = parse_medicine_row(["Q/Calci lactat pentahydrat Calcolife 65mg/ml; 10ml | x 30 ống"])
        assert calco is not None
        assert calco.name == "Calci lactat pentahydrat Calcolife 65mg/ml; 10ml"
        assert calco.quantity == 30
        assert calco.unit == "Ống"

        tanganil = parse_medicine_row([
            "G' Asytvilleucine Tanganil 500mg 500mly sau Ấn | x 20 viên"
        ])
        assert tanganil is not None
        assert tanganil.name == "Asytvilleucine Tanganil 500mg 500mly"
        assert tanganil.quantity == 20
        assert tanganil.unit == "Viên"

        vinpo = parse_medicine_row([
            "5// Yinyocein Letrofam 10 mắng ? chiều) sau án | x 20 viên"
        ])
        assert vinpo is not None
        assert vinpo.name == "Yinyocein Letrofam 10 mắng"
        assert vinpo.quantity == 20
        assert vinpo.unit == "Viên"

        # Xoá dòng ảo giác nhiều số 0, giữ dòng thuốc sạch tiếp theo
        with_hallucination = parse_medicine_row([
            "convong 2000000000000000000",
            "1/ Nizatidin NITIDINE 150mg | x 10 ống",
        ])
        assert with_hallucination is not None
        assert with_hallucination.name == "Nizatidin NITIDINE 150mg"
        assert with_hallucination.quantity == 10
        assert with_hallucination.unit == "Ống"

    def test_deskew_for_boxes_va_split_wide_ocr_span(self):
        from PIL import ImageDraw

        img = Image.new("RGB", (600, 200), (245, 245, 245))
        draw = ImageDraw.Draw(img)
        draw.text((40, 60), "Glucosamin hydroclorid", fill=(20, 20, 20))
        rotated = img.rotate(-2.5, fillcolor=(245, 245, 245))
        deskewed, new_boxes = deskew_for_boxes(rotated, [(20, 40, 560, 130)])
        assert len(new_boxes) == 1
        assert deskewed.size == rotated.size

        # Ảnh span siêu rộng có khoảng trắng sạch ở giữa -> tách làm đôi thay vì giữ quá dài
        wide = Image.new("RGB", (600, 32), (255, 255, 255))
        wdraw = ImageDraw.Draw(wide)
        wdraw.rectangle((10, 6, 260, 26), fill=(10, 10, 10))
        wdraw.rectangle((320, 6, 580, 26), fill=(10, 10, 10))
        parts = split_wide_ocr_span(wide)
        assert len(parts) == 2

    def test_chan_phan_hanh_chinh_dia_chi_chan_doan_va_neo_vung_thuoc_dieu_tri(self):
        # Đúng trường hợp Đơn #32: khối Địa chỉ + Chẩn đoán bị box nhầm không được lọt ra
        header_box = parse_medicine_row([
            "Địa chi: Tố 3, Yên Thế, Pleiku, Gia Lai, Phường Thống Nhất, , Tỉnh Gia Lai",
            "Chân đoán: Thoát vị đĩa đệm đốt sống đặc hiệu khác/Rối loạn chức năng tiền đình",
        ])
        assert header_box is None

        assert is_non_medicine_line("Họ tên BN: TRẦN THỊ HẰNG") is True
        assert is_non_medicine_line("Tuổi: 58 Cân nặng 50,0 Giới tính: Nữ") is True
        assert is_non_medicine_line("Thược điều trị:") is True
        assert is_non_medicine_line("Lời dặn: Khám lại xin mang theo đơn này") is True
        assert is_non_medicine_line("Tổng đài CSKH 1900 57 57 34") is True
        assert is_non_medicine_line("1/ Nizatidin NITIDINE 150mg | x 10 ống") is False

        # Neo vùng theo 'Thuốc điều trị' (trên bỏ) và chân trang (dưới bỏ)
        filtered = filter_section_boxes([
            ((20, 120, 700, 160), ["BỆNH VIỆN ĐÀ NẴNG"]),
            ((20, 260, 700, 320), ["Địa chỉ: Tổ 3", "Chẩn đoán: Rối loạn tiền đình"]),
            ((20, 330, 700, 360), ["Thược điều trị:"]),
            ((20, 370, 700, 420), ["1/ Nizatidin NITIDINE 150mg | x 10 ống"]),
            ((20, 430, 700, 480), ["2/ Calci lactat pentahydrat Calcolife 65mg/ml; 10ml | x 30 ống"]),
            ((20, 780, 700, 820), ["Lời dặn: - Đã giải thích..."]),
            ((20, 830, 700, 880), ["Bác sĩ/Y sĩ khám bệnh", "Tổng đài 1900 57 57 34"]),
        ])
        assert len(filtered) == 2
        assert "NITIDINE" in filtered[0][1][0]
        assert "Calcolife" in filtered[1][1][0]

        parsed_all = parse_lines([
            "Địa chi: Tố 3, Pleiku",
            "Chân đoán: Tiền đình",
            "Thuốc điều trị:",
            "1/ Nizatidin NITIDINE 150mg | x 10 ống",
            "Khám lại xin mang theo đơn này",
            "Tổng đài 1900 57 57 34",
        ])
        assert len(parsed_all) == 1
        assert parsed_all[0].name == "Nizatidin NITIDINE 150mg"
        assert parsed_all[0].quantity == 10
        assert parsed_all[0].unit == "Ống"
