"""Unit test cho phần parsing đơn thuốc.

Đây là logic dễ sai nhất trong AI service: tách đúng tên thuốc và
số lượng từ dòng text OCR đọc được.
"""

import pytest

from app.parsing import (
    DetectedMedicine,
    clean_medicine_name,
    extract_quantity,
    is_meaningful_name,
    looks_like_header,
    parse_lines,
    strip_accents,
)


class TestStripAccents:
    def test_bỏ_dấu_tiếng_việt(self):
        assert strip_accents("Paracetamol") == "Paracetamol"
        assert strip_accents("Thương") == "Thuong"
        assert strip_accents("Hạnh phúc") == "Hanh phuc"
        assert strip_accents("Chẩn đoán") == "Chan đoan"

    def test_giu_nguyên_chữ_khong_dau(self):
        assert strip_accents("ABC 123") == "ABC 123"


class TestExtractQuantity:
    def test_nhan_so_luong_co_nhan(self):
        qty, rest = extract_quantity("Paracetamol 500mg    SL: 20")
        assert qty == 20
        assert "Paracetamol" in rest

    def test_nhan_so_luong_tieng_viet(self):
        qty, _ = extract_quantity("Vitamin C  Số lượng: 30")
        assert qty == 30

    def test_nhan_so_luong_theo_don_vi(self):
        qty, _ = extract_quantity("Amoxicillin 500mg x 10")
        assert qty == 10

    def test_nhan_so_luong_voi_don_vi_viet(self):
        qty, _ = extract_quantity("Panadol Extra 2 viên")
        assert qty == 2

    def test_khong_nham_lieu_dung_thanh_so_luong(self):
        # "500mg" là liều dùng, KHÔNG phải số lượng. Đây là lỗi hay gặp nhất.
        qty, rest = extract_quantity("Amoxicillin 500mg")
        assert qty is None
        assert rest == "Amoxicillin 500mg"

    def test_nhan_so_dong(self):
        qty, _ = extract_quantity("Tổng: 3 hộp")
        assert qty == 3

    def test_khong_co_so_luong(self):
        qty, rest = extract_quantity("Paracetamol Stella 500mg")
        assert qty is None
        assert rest == "Paracetamol Stella 500mg"

    def test_bỏ_qua_so_qua_lon(self):
        # 1000 hộp nhiều khả năng là nhiễu, không phải số lượng hợp lệ
        qty, _ = extract_quantity("Thuốc A  1000 viên")
        assert qty is None


class TestCleanMedicineName:
    def test_bỏ_so_dong_dau(self):
        assert clean_medicine_name("1. Paracetamol 500mg") == "Paracetamol 500mg"

    def test_bỏ_so_dong_dau_dau_bang_dau_nguoc(self):
        assert clean_medicine_name("- Vitamin C 500mg") == "Vitamin C 500mg"

    def test_bỏ_nhan_sau(self):
        assert clean_medicine_name("Paracetamol 500mg) ") == "Paracetamol 500mg"

    def test_bỏ_nhan_so_luong_con_sot(self):
        assert "SL" not in clean_medicine_name("Paracetamol  SL : 20")


class TestLooksLikeHeader:
    def test_nhan_dien_tieu_de(self):
        assert looks_like_header("Tên thuốc") is True
        assert looks_like_header("STT") is True
        assert looks_like_header("Số lượng") is True
        assert looks_like_header("Họa chất") is True

    def test_khong_phai_tieu_de(self):
        assert looks_like_header("Paracetamol Stella 500mg") is False
        assert looks_like_header("Amoxicillin ABC 500mg") is False


class TestIsMeaningfulName:
    def test_ten_co_ynh_nghia(self):
        assert is_meaningful_name("Paracetamol Stella 500mg") is True
        assert is_meaningful_name("Vitamin C") is True

    def test_ten_qua_ngan(self):
        assert is_meaningful_name("A") is False
        assert is_meaningful_name("") is False

    def test_ten_chi_to_so(self):
        assert is_meaningful_name("12345") is False

    def test_ten_la_tu_bo(self):
        assert is_meaningful_name("toa") is False

    def test_ten_la_don_vi_do(self):
        """Đơn vị đo không phải tên thuốc.

        OCR tách "x 2 hộp" thành dòng riêng thì "hộp" trở thành mục thuốc
        riêng, gây nhiễu cho bước matching của backend.
        """
        assert is_meaningful_name("hộp") is False
        assert is_meaningful_name("chai") is False
        assert is_meaningful_name("viên") is False
        assert is_meaningful_name("vỉ") is False
        # Có dấu lẫn không dấu đều phải loại.
        assert is_meaningful_name("hop") is False
        # Nhưng tên thuốc thật vẫn phải qua.
        assert is_meaningful_name("Paracetamol 500mg") is True


class TestParseLinesOcrThatTachDong:
    """OCR thật hay tách tên thuốc và số lượng thành hai dòng.

    Đây là dạng output thực tế của RapidOCR/PaddleOCR trên ảnh đơn thuốc:
    cột tên và cột số lượng ở hai vị trí khác nhau nên thành hai dòng riêng.
    """

    def test_gop_so_luong_vao_dong_thuoc_truoc(self):
        lines = [
            "Paracetamol500mg",
            "x 2 hop",
            "Amoxicillin 500mg",
            "x 3 hop",
        ]
        result = parse_lines(lines)

        assert [(m.name, m.quantity) for m in result] == [
            ("Paracetamol500mg", 2),
            ("Amoxicillin 500mg", 3),
        ]

    def test_don_vi_do_khong_bi_thanh_thuoc(self):
        result = parse_lines(["Vitamin C 500mg", "x 1 chai"])

        assert len(result) == 1
        assert result[0].name == "Vitamin C 500mg"
        assert result[0].quantity == 1

    def test_khong_gop_khi_so_luong_da_co(self):
        """Dòng trước đã đọc được số lượng thì không ghi đè bằng số sau."""
        lines = ["Paracetamol 500mg SL: 20", "x 2 hop"]
        result = parse_lines(lines)

        assert len(result) == 1
        assert result[0].quantity == 20

    def test_dong_so_luong_dau_tien_khong_gop(self):
        """Không có dòng thuốc trước thì bỏ qua, không tạo mục rỗng."""
        result = parse_lines(["x 2 hop"])

        assert result == []

    def test_van_doc_duoc_don_mot_dong(self):
        """Dạng một dòng gộp vẫn phải hoạt động như trước."""
        result = parse_lines(["1. Paracetamol 500mg    x 2 hộp"])

        assert len(result) == 1
        assert result[0].quantity == 2


class TestParseLines:
    def test_parse_du_don_thuoc_vi_thuong(self):
        lines = [
            "ĐƠN THUỐC",
            "Bác sĩ: Nguyễn Văn A",
            "Tên thuốc                    Số lượng",
            "1. Paracetamol 500mg          SL: 20",
            "2. Amoxicillin 500mg         SL: 10",
            "3. Vitamin C 500mg           SL: 20",
        ]
        result = parse_lines(lines)

        names = [m.name for m in result]
        assert "Paracetamol 500mg" in names
        assert "Amoxicillin 500mg" in names
        assert "Vitamin C 500mg" in names

    def test_parse_can_it_dau_tien(self):
        result = parse_lines([
            "BÁC SĨ",
            "1. Paracetamol Stella 500mg   SL: 20",
        ])
        assert len(result) == 1
        assert result[0].quantity == 20

    def test_parse_bo_tieu_de(self):
        result = parse_lines([
            "STT | Tên thuốc | Số lượng",
            "1 | Paracetamol 500mg | 20",
        ])
        # Chỉ 1 dòng dữ liệu, tiêu đề bị bỏ
        assert len(result) == 1

    def test_parse_giu_hai_muc_trung_ten(self):
        result = parse_lines([
            "1. Paracetamol 500mg  SL: 20",
            "2. Paracetamol 500mg  SL: 5",
        ])
        assert len(result) == 2
        assert [item.quantity for item in result] == [20, 5]

    def test_parse_ten_khong_co_so_luong_tra_null_va_canh_bao(self):
        result = parse_lines(["Paracetamol Stella 500mg"])
        assert len(result) == 1
        assert result[0].quantity is None
        assert result[0].strength == '500mg'
        assert 'QUANTITY_UNCERTAIN' in result[0].warnings

    def test_lieu_dung_khong_phai_so_luong_cap(self):
        result = parse_lines(['Paracetamol 500mg 2 lần/ngày'])
        assert len(result) == 1
        assert result[0].quantity is None

    def test_mot_vien_moi_lan_khong_phai_so_luong_cap(self):
        result = parse_lines(['Paracetamol 500mg uống 1 viên/lần'])
        assert len(result) == 1
        assert result[0].quantity is None

    def test_parse_danh_sach_rong(self):
        assert parse_lines([]) == []
        assert parse_lines(["", "   "]) == []

    def test_parse_bo_tieu_de_don_thuoc(self):
        result = parse_lines([
            "ĐƠN THUỐC BỔ SUNG",
            "Họ tên bệnh nhân",
            "Chẩn đoán: Viêm đường hô hấp",
        ])
        # Không có dòng thuốc nào -> kết quả rỗng
        assert result == []

    def test_parse_giu_raw_text(self):
        result = parse_lines(["1. Vitamin C 500mg  SL: 15"])
        assert "Vitamin C" in result[0].raw_text

    def test_parse_xu_lý_don_vi_sau_so(self):
        result = parse_lines([
            "Paracetamol 500mg      30",
            "Amoxicillin 500mg      5 hộp",
        ])
        quantities = {m.name: m.quantity for m in result}
        assert quantities.get("Paracetamol 500mg") == 30
        assert quantities.get("Amoxicillin 500mg") == 5
