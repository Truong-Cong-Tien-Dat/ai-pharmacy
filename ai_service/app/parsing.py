"""Post-processing: từ text OCR ra danh sách (tên thuốc, số lượng).

Đây là phần quan trọng nhất về mặt nghiệp vụ, nhưng vẫn thuộc phạm vi AI:
AI chỉ đọc và trả về **dữ liệu thô đã tách nhẹ** (mục 41). Việc quyết định
tên thuốc này khớp với sản phẩm nào trong kho do Core Backend đảm nhiệm.

Cách tiếp cận:
1. Tách ảnh thành các dòng (nếu YOLO có chạy) hoặc theo từng dòng text.
2. Trên mỗi dòng, nhận diện số lượng bằng các mẫu tiếng Việt phổ biến:
   "SL: 20", "Số lượng: 20", "20 viên", "x 20", "20 hộp"...
3. Phần còn lại của dòng là tên thuốc.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field


@dataclass
class DetectedMedicine:
    """Một dòng thuốc AI đọc được từ đơn."""

    name: str
    quantity: int | None = None
    raw_text: str = ""
    confidence: float | None = None
    strength: str | None = None
    unit: str | None = None
    dosage_form: str | None = None
    row_id: str | None = None
    bbox: list[int] | None = None
    warnings: list[str] = field(default_factory=list)

    def to_dict(self) -> dict:
        return {
            "name": self.name,
            "quantity": self.quantity,
            "raw_text": self.raw_text,
            "strength": self.strength,
            "unit": self.unit,
            "dosage_form": self.dosage_form,
            "row_id": self.row_id,
            "bbox": self.bbox,
            "warnings": self.warnings,
            **({"confidence": self.confidence} if self.confidence is not None else {}),
        }


# --- Chuẩn hoá text -------------------------------------------------------

# Các từ bỏ nhiều trong đơn thuốc tiếng Việt, không mang thông tin thuốc.
STOP_WORDS = {
    "toa", "toa", "toa thuoc", "don thuoc", "bac si", "bac si day", "ho ten",
    "ngay", "ngay kê", "chanh doan", "tuoi", "tuoi truong thon", "ke don",
    "don so", "so", "stt", "tt", "stt.", "loai", "ten thuoc", "so luong",
    "sl", "sl.", "hoat chat", "lieue", "lieu", "dung luong", "ham luong",
    "thanh phan", "bao che", "dang", "dong", "nhom", "qd", "nsx", "hd",
    "hieu luc", "han xu", "bao tri", "huong dan", "dung", "ngay", "thang",
    "nam", "ngan", "ngan vay", "vay", "tong", "ghi chu", "y ta", "danh",
    "danh sach", "thuoc", "ke", "mua", "gia", "don vi", "cua", "cho", "va",
    "voi", "mot", "hai", "ba", "bon", "nam",
}

# Đơn vị đo thường gặp trên đơn.
DOSE_UNITS = (
    "mg", "mcg", "ug", "ml", "g", "iu", "ui", "viên", "vien", "vỉ", "vi",
    "ống", "ong", "chai", "hộp", "hop", "tuýp", "tuyp", "gói", "goi",
    "miếng", "mieng", "chai", "lọ", "lo",
)

# Các mẫu "số lượng" theo thứ tự độ ưu tiên (từ rõ nhất tới mơ hồ nhất).
# Nhóm 2 là "nhãn + số": mạnh nhất vì chỉ định rõ ý nghĩa.
QUANTITY_LABELS = (
    r"s[oô]\s*l[uư][oơ]n[g]?",
    r"sl",
    r"so\s*luong",
    r"soluong",
    r"quantity",
    r"qty",
    r"so\s*dong",
    r"tap\s*so",
    r"taps[oô]",
    r"l[uư][oơ]n[g]?",
)

# Nhóm 1: "số + đơn vị" ví dụ "20 viên", "20 hộp".
#
# Bắt buộc có ít nhất một khoảng trắng giữa số và đơn vị. Đây là điểm mấu
# chốt để phân biệt:
#   "Amoxicillin 500mg" -> 500 + mg nhưng đây là LIỀU DÙNG, không phải số lượng
#   "Amoxicillin  5 hộp" -> 5 hộp là SỐ LƯỢNG
# Nếu cho phép khớp liền ("500mg"), mọi tên thuốc có liều đều bị đọc nhầm
# số lượng, đây là lỗi phổ biến nhất khi parse đơn thuốc.
_QUANTITY_NUMBER_UNIT_HEAD = r"(\d{1,4})\s+(?:x\s*)?(?:" + "|".join(DOSE_UNITS) + r")\b"
QUANTITY_NUMBER_UNIT = _QUANTITY_NUMBER_UNIT_HEAD

# Nhóm 2: "nhãn (:|=) số" ví dụ "SL: 20", "Số lượng = 20".
# Giá trị được gán ở dưới, sau khi khai báo _fold_aligned, vì mẫu không có
# dấu được áp dụng lên chuỗi đã chuẩn hoá.
QUANTITY_LABEL_NUMBER = ""

# Nhóm 3: "số" đứng riêng cuối dòng, ví dụ cột số lượng bị tách cột.
QUANTITY_TRAILING_NUMBER = r"(?:^|\s)(\d{1,4})\s*$"

# Dòng chỉ chứa số lượng, không có tên thuốc.
#
# OCR thật (RapidOCR/PaddleOCR) thường tách một mục đơn thuốc thành hai dòng
# rời nhau: "Paracetamol 500mg" rồi "x 2 hộp". Nếu coi dòng sau là một dòng
# mới thì số lượng bị mất (thành 1) và đơn vị đo "hộp" lại bị nhận nhầm là
# tên thuốc. Dòng dạng này phải được gộp vào dòng thuốc ngay trước.
QUANTITY_ONLY_LINE = r"^(?:x\s*)?(\d{1,4})\s*(?:" + "|".join(DOSE_UNITS) + r")?$"

# Ký hiệu toán học hay gặp: 2x, x2, ×2, *2
QUANTITY_MULTIPLIER = r"(?:^|\s)(?:x\s*(\d{1,4})|(\d{1,4})\s*x)\s*(?:$|\s)"

# Thứ tự thử: nhãn rõ nhất trước, rồi số+đơn vị, rồi hệ số, cuối cùng
# là số đứng cuối dòng.
QUANTITY_PATTERNS = (
    QUANTITY_LABEL_NUMBER,
    QUANTITY_MULTIPLIER,
    QUANTITY_NUMBER_UNIT,
    QUANTITY_TRAILING_NUMBER,
)


def strip_accents(text: str) -> str:
    """Bỏ dấu tiếng Việt, giữ nguyên chữ cái gốc."""
    decomposed = unicodedata.normalize("NFD", text)
    without_marks = "".join(
        ch for ch in decomposed if not unicodedata.combining(ch)
    )
    return unicodedata.normalize("NFC", without_marks)


def normalize_whitespace(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


# Tập đơn vị đo đã bỏ dấu, để so khớp tên chỉ gồm đơn vị đo ("hộp", "chai").
_DOSE_UNIT_LOOKUP = {strip_accents(unit).lower() for unit in DOSE_UNITS}


# Các tiền tố/nhãn cho biết dòng này là thông tin hành chính trên đơn,
# KHÔNG phải dòng thuốc. Nếu không lọc, các trường này sẽ bị đưa vào
# danh sách thuốc và gây nhiễu cho bước matching của backend.
NON_MEDICINE_PREFIXES = (
    "chan doan", "ho ten", "ho ten benh nhan", "nam sinh", "tuoi",
    "ngay", "gio", "dia chi", "so ho so", "ho so", "bao hiem",
    "bac si", "bs", "dieu tri", "huong dan dung", "luu y", "ghi chu",
    "kho duoc", "benh vien", "phong kham", "trong luong", "chieu cao",
    "nghe", "di ung", "tiet trung", "mach", "huyet ap", "mau",
    "ke don", "don so", "loi gioi", "thuong hieu",
)

# Tiêu đề bảng thuốc — không phải dữ liệu.
HEADER_MARKERS = (
    "ten thuoc", "hoa chat", "lieue", "hieu luc", "so luong",
    "stt", "stp", "ten", "loai thuoc", "thuoc", "don vi", "tap so",
)


def _fold(text: str) -> str:
    """Chuẩn hoá để so khớp: bỏ dấu, hạ chữ thường, Đ -> đ."""
    return strip_accents(normalize_whitespace(text)).lower().replace("đ", "d")


def _fold_aligned(text: str) -> str:
    """Chuẩn hoá nhưng GIỮ NGUYÊN độ dài, để chỉ số khớp với chuỗi gốc.

    Đây là mấu chốt để các biểu thức chính quy có dấu tiếng Việt
    ("Số lượng", "Hướng dẫn"...) khớp được với mẫu không dấu
    ("so luong", "huong dan").

    Cách làm: lập bảng tra từng ký tự sang ký tự đã chuẩn hoá, thay trực
    tiếp — không dùng NFD vì NFD làm thay đổi độ dài chuỗi.
    """
    out = []
    for ch in text:
        folded = strip_accents(ch).lower().replace("đ", "d")
        # Trường hợp hiếm nhưng phải an toàn: chuẩn hoá 1 ký tự ra nhiều
        # ký tự -> giữ nguyên ký tự gốc để chỉ số không lệch.
        out.append(folded if len(folded) == 1 else ch)
    return "".join(out)


# Các mẫu "số lượng" viết KHÔNG có dấu, vì sẽ được áp dụng lên chuỗi đã
# chuẩn hoá qua _fold_aligned.
QUANTITY_LABEL_PATTERN = (
    r"(?:" + "|".join(QUANTITY_LABELS) + r")\s*[:=]?\s*(\d{1,4})"
)

# Gán lại sau khi đã khai báo mẫu đầy đủ ở trên.
QUANTITY_LABEL_NUMBER = QUANTITY_LABEL_PATTERN


def looks_like_header(line: str) -> bool:
    """Dòng tiêu đề của bảng thuốc, không phải dữ liệu.

    Hai điều kiện phải thỏa cùng lúc:
    1. Có chứa từ khoá tiêu đề.
    2. KHÔNG chứa chữ số nào.

    Điều kiện 2 là chìa khoá: một dòng thuốc thật luôn có liều hoặc số
    lượng, nên không thể vừa là tiêu đề vừa có số. Chỉ dựa vào điều kiện 1
    sẽ loại nhầm mọi dòng có cột "Số lượng" — đây chính là dạng đơn thuốc
    phổ biến nhất ở Việt Nam.
    """
    normalized = _fold(line)

    if re.search(r"\d", normalized):
        return False

    # So khớp theo ranh giới từ để "ten" không khớp nhầm "Tenolol".
    return any(
        re.search(rf"\b{re.escape(marker)}\b", normalized)
        for marker in HEADER_MARKERS
    )


def is_non_medicine_line(line: str) -> bool:
    """Dòng thông tin hành chính (chẩn đoán, họ tên...) trên đơn."""
    normalized = _fold(line)
    # Nhãn thường nằm đầu dòng, theo sau là dấu hai chấm.
    head = normalized.split(":", 1)[0].strip()
    return any(
        head == prefix or head.startswith(f"{prefix} ")
        for prefix in NON_MEDICINE_PREFIXES
    )


def extract_quantity(line: str) -> tuple[int | None, str]:
    """Tách số lượng khỏi một dòng.

    Việc so khớp thực hiện trên bản chuẩn hoá (đã bỏ dấu, hạ chữ thường)
    nhưng phần cắt bỏ áp dụng lên chuỗi GỐC, nên tên thuốc trả về vẫn
    giữ đúng dấu tiếng Việt.

    Returns:
        (quantity, phần tên thuốc còn lại). quantity = None nếu không
        tìm thấy số lượng nào trên dòng.
    """
    original = normalize_whitespace(line)
    searchable = _fold_aligned(original)

    quantity: int | None = None

    for pattern in QUANTITY_PATTERNS:
        match = re.search(pattern, searchable, flags=re.IGNORECASE)
        if not match:
            continue
        # A dose such as "1 viên/lần" is not the dispensed quantity.
        tail = searchable[match.end():]
        if pattern == QUANTITY_NUMBER_UNIT and re.match(
            r"\s*(?:/\s*(?:lan|ngay)|(?:x|moi)\s*\d*\s*(?:lan|ngay))",
            tail,
        ):
            continue

        # Với nhóm có 2 nhóm bắt, lấy nhóm đầu tiên khác None.
        raw_number = next((group for group in match.groups() if group), None)
        if raw_number is None:
            continue

        try:
            value = int(raw_number)
        except ValueError:
            continue

        # Số lượng thuốc hợp lý: 1..999. Bỏ qua số quá lớn (nhiều khả năng
        # là liều dùng như "500mg" đã bị tách sai).
        if not 1 <= value <= 999:
            continue

        quantity = value
        # Cắt bỏ chính phần vừa khớp khỏi dòng để lấy tên thuốc.
        # Chỉ số lấy từ `searchable` nên áp dụng cho `original`.
        original = original[: match.start()] + " " + original[match.end() :]
        break

    return quantity, normalize_whitespace(original)


def clean_medicine_name(raw_name: str) -> str:
    """Làm sạch phần tên thuốc sau khi đã tách số lượng.

    So khớp thực hiện trên bản chuẩn hoá, cắt bỏ trên chuỗi gốc để giữ
    dấu tiếng Việt.
    """
    original = normalize_whitespace(raw_name)

    # Bỏ các nhãn còn sót lại.
    label_pattern = re.compile(
        r"(?:" + "|".join(QUANTITY_LABELS) + r")\s*[:=]?\s*", re.IGNORECASE
    )
    while True:
        match = label_pattern.search(_fold_aligned(original))
        if not match:
            break
        original = original[: match.start()] + " " + original[match.end() :]

    # Bỏ số ở đầu (đánh số dòng "1." "2)") và các ký hiệu bullet.
    bullet_pattern = re.compile(r"^[\-–—•*o\s]*\d{0,2}\s*[\.\)\-–—•]\s*")
    match = bullet_pattern.search(_fold_aligned(original))
    if match:
        original = original[match.end() :]

    bullet_only = re.compile(r"^[\-–—•*o]+\s+")
    match = bullet_only.search(_fold_aligned(original))
    if match:
        original = original[match.end() :]

    # Bỏ dấu chấm phẩy, ngoặc vuông ở cuối.
    return normalize_whitespace(original.strip(" \t,;:.|)]}"))


def is_meaningful_name(name: str, min_length: int = 3) -> bool:
    """Tên có đủ thông tin để backend đối chiếu hay không."""
    if len(name) < min_length:
        return False

    normalized = _fold(name)

    # Tên chỉ toàn ký hiệu/số không phải tên thuốc.
    if not re.search(r"[a-zA-ZÀ-ỹ]{3,}", name):
        return False

    # Tên chỉ là từ bỏ hoặc cụm từ bỏ.
    if normalized in STOP_WORDS:
        return False

    # Tên chính là đơn vị đo ("hộp", "chai", "viên") chứ không phải tên thuốc.
    # Trường hợp này xuất hiện khi OCR tách "x 2 hộp" thành dòng riêng.
    if normalized in _DOSE_UNIT_LOOKUP:
        return False

    return True


def _merge_quantity_only_line(
    line: str, detected: list[DetectedMedicine]
) -> bool:
    """Gộp dòng chỉ chứa số lượng vào thuốc ngay trước đó.

    Trả về True nếu dòng đã được gộp (và không nên xử lý như dòng mới).

    OCR không phải lúc nào cũng giữ một mục đơn thuốc trong một dòng: ảnh
    chụp đơn thường cho "Paracetamol 500mg" ở cột trái và "x 2 hộp" ở cột
    phải, các engine OCR trả về hai dòng riêng. Nếu không gộp, số lượng mất
    (mặc định thành 1) và đơn vị đo bị nhận thành một mục thuốc riêng.
    """
    match = re.match(QUANTITY_ONLY_LINE, _fold(line))
    if match is None or not detected:
        return False

    try:
        value = int(match.group(1))
    except (TypeError, ValueError):
        return False

    if not 1 <= value <= 999:
        return False

    # Chỉ ghi đè số lượng mặc định 1. Nếu dòng trước đã đọc được số lượng rõ
    # ràng thì giữ nguyên — dòng này có thể chỉ là phần dư của cột khác.
    if detected[-1].quantity is None:
        detected[-1].quantity = value
        detected[-1].unit = _extract_dispense_unit(line)
        detected[-1].warnings = [w for w in detected[-1].warnings if w != "QUANTITY_UNCERTAIN"]
        detected[-1].raw_text = f"{detected[-1].raw_text} {line}"

    return True


def parse_lines(lines: list[str]) -> list[DetectedMedicine]:
    """Biến danh sách dòng OCR thành danh sách thuốc nhận diện được."""
    detected: list[DetectedMedicine] = []

    for raw_line in lines:
        line = normalize_whitespace(raw_line)
        if not line:
            continue
        if looks_like_header(line):
            continue
        if is_non_medicine_line(line):
            continue

        # Dòng chỉ có số lượng ("x 2 hộp") là phần của dòng thuốc ngay trước,
        # do OCR tách dòng. Gộp vào thay vì coi là thuốc mới.
        merged = _merge_quantity_only_line(line, detected)
        if merged:
            continue

        quantity, remainder = extract_quantity(line)
        name = clean_medicine_name(remainder)

        # Dòng chỉ có tên, không có số lượng -> vẫn giữ với số lượng = 1.
        if not is_meaningful_name(name):
            continue

        detected.append(
            DetectedMedicine(
                name=name,
                quantity=quantity,
                raw_text=line,
                strength=_extract_strength(line),
                unit=_extract_dispense_unit(line) if quantity is not None else None,
                row_id=f"row_{len(detected)+1:03d}",
                warnings=["QUANTITY_UNCERTAIN"] if quantity is None else [],
            )
        )

    return detected


_STRENGTH = re.compile(r"\b\d+(?:[.,]\d+)?\s*(?:mg|mcg|ug|g|ml|iu|ui)\b", re.I)
_DISPENSE_UNIT = re.compile(r"\b\d+\s*(viên|vien|vỉ|vi|hộp|hop|ống|ong|chai|lọ|lo|gói|goi|tuýp|tuyp)\b", re.I)


def _extract_strength(text: str) -> str | None:
    match = _STRENGTH.search(text)
    return match.group(0).replace(" ", "") if match else None


def _extract_dispense_unit(text: str) -> str | None:
    match = _DISPENSE_UNIT.search(text)
    return match.group(1) if match else None
