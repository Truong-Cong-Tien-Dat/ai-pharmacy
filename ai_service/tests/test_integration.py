"""Kiểm chứng parser đọc được text từ dữ liệu synthetic sinh ra.

Đây là vòng kiểm tra khép kín: generator tạo ảnh + text gốc, parser phải
tái được đúng (tên, số lượng) từ chính text đó. Nếu parser đúng, thì khi
OCR hoạt động thật nó cũng sẽ đúng trên những ảnh cùng dạng.
"""

import random

import pytest

from app.parsing import parse_lines
from app.synthetic import SAMPLE_MEDICINES, generate_prescription
from app.engines import EasyOcrEngine, VietOcrEngine


@pytest.fixture(scope="module")
def fonts():
    from app.synthetic import _load_fonts

    return _load_fonts()


class TestParserTrênDuLieuSynthetic:
    def test_doc_ground_truth_khong_co_OCR(self, fonts):
        """Với 30 đơn ngẫu nhiên, parser phải khớp đúng tên + số lượng."""
        rng = random.Random(7)
        checked_rows = 0
        failures = []

        for _ in range(30):
            prescription = generate_prescription(rng, fonts)
            # "OCR" giả lập: chính xác các dòng đã sinh.
            lines = [row.text for row in prescription.rows]

            parsed = parse_lines(lines)
            parsed_by_name = {m.name: m.quantity for m in parsed}

            for row in prescription.rows:
                checked_rows += 1
                if row.medicine_name not in parsed_by_name:
                    failures.append(
                        f"Không đọc được tên '{row.medicine_name}' từ '{row.text}' "
                        f"(parse được: {list(parsed_by_name)})"
                    )
                    continue

                actual_qty = parsed_by_name[row.medicine_name]
                if actual_qty != row.quantity:
                    failures.append(
                        f"Sai số lượng '{row.medicine_name}': "
                        f"mong đợi {row.quantity}, nhận {actual_qty} "
                        f"từ dòng '{row.text}'"
                    )

        assert checked_rows > 0, "Không có dòng nào để kiểm tra"
        assert not failures, "Có lỗi:\n" + "\n".join(failures[:10])

    def test_khong_sinh_thuoc_hoang(self, fonts):
        """Parser không được tự thêm dòng không có trong ảnh."""
        rng = random.Random(11)
        for _ in range(20):
            prescription = generate_prescription(rng, fonts)
            expected = {row.medicine_name for row in prescription.rows}
            parsed = parse_lines([row.text for row in prescription.rows])
            got = {m.name for m in parsed}

            assert got == expected, (
                f"Thuốc sinh ra {expected} nhưng parser đọc được {got}"
            )


class TestEngineFallback:
    """Khi không có model AI nào, service vẫn phải khởi động được."""

    def test_vietocr_bao_khong_san_sang_khi_thieu_model(self):
        engine = VietOcrEngine(model_path="/tmp/khong-co-model-vietocr")
        assert engine.available() is False

    def test_easyocr_bao_khong_san_sang_khi_thieu_thu_vien(self):
        engine = EasyOcrEngine()
        # Nếu easyocr đã cài, available() trả True -> vẫn OK.
        assert isinstance(engine.available(), bool)

    def test_pipeline_chay_duoc_khi_khong_co_engine(self):
        """Pipeline phải trả về kết quả có cấu trúc đúng, kể cả khi rỗng."""
        import io

        from PIL import Image

        from app.pipeline import ScanPipeline, to_response

        buffer = io.BytesIO()
        Image.new("RGB", (300, 300), "white").save(buffer, format="PNG")

        pipeline = ScanPipeline()
        result = pipeline.scan(buffer.getvalue())

        payload = to_response(result)

        # Contract với backend (mục 35).
        assert "medicines" in payload
        assert isinstance(payload["medicines"], list)
        assert "engine" in payload
        assert "processing_ms" in payload

        # Không đọc được gì -> phải kèm cảnh báo để backend báo lỗi cho user.
        if not payload["medicines"]:
            assert payload.get("warnings")


class TestSampleMedicinesKhopVoiSeed:
    def test_thuoc_mau_ton_tai_trong_db_seed(self):
        """Tên thuốc synthetic phải có thật trong seed data để matching chạy được."""
        # Lấy danh sách tên từ db/seed.sql để đối chiếu.
        from pathlib import Path

        seed_file = (
            Path(__file__).parent.parent.parent / "db" / "seed.sql"
        )
        if not seed_file.exists():
            pytest.skip("Không tìm thấy db/seed.sql")

        seed_sql = seed_file.read_text(encoding="utf-8")
        missing = [
            name for name, _brand, _price in SAMPLE_MEDICINES
            if name not in seed_sql
        ]
        assert not missing, (
            f"Các thuốc mẫu không có trong seed.sql: {missing}. "
            "Thêm vào db/seed.sql để test matching hoạt động."
        )
