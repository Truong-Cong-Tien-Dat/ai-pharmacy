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
    "ống", "ong", "ampoule", "amp", "chai", "hộp", "hop", "tuýp", "tuyp",
    "gói", "goi", "sachet", "miếng", "mieng", "bình", "binh", "lọ", "lo",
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

# Đơn vị cấp phát (dùng cho mẫu "x 10 ống", không bao gồm mg/ml/g).
_DISPENSE_UNITS_LIST = (
    "viên", "vien", "vỉ", "vi", "ống", "ong", "ampoule", "amp",
    "chai", "hộp", "hop", "tuýp", "tuyp", "gói", "goi", "sachet",
    "miếng", "mieng", "bình", "binh", "lọ", "lo",
)

# Mẫu bệnh viện: "x 10 ống", "x 20 viên", "× 10 gói"
QUANTITY_X_NUMBER_UNIT = (
    r"(?:^|\s)[x×]\s*(\d{1,4})\s*(?:" + "|".join(_DISPENSE_UNITS_LIST) + r")\b"
)

# Ký hiệu toán học hay gặp: 2x, x2, ×2
QUANTITY_MULTIPLIER = r"(?:^|\s)(?:[x×]\s*(\d{1,4})|(\d{1,4})\s*[x×])(?=\s|$)"

# Thứ tự thử: nhãn rõ nhất trước, rồi "x SL + đơn vị", hệ số, số+đơn vị,
# cuối cùng là số đứng cuối dòng.
QUANTITY_PATTERNS = (
    QUANTITY_LABEL_NUMBER,
    QUANTITY_X_NUMBER_UNIT,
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
    "chan doan", "ho ten", "ho ten benh nhan", "benh nhan", "nam sinh", "tuoi",
    "ngay", "gio", "dia chi", "so ho so", "ho so", "bao hiem",
    "bac si", "y si", "bs", "dieu tri", "thuoc dieu tri",
    "huong dan dung", "luu y", "ghi chu", "kho duoc",
    "benh vien", "phong kham", "trong luong", "chieu cao",
    "nghe", "di ung", "tiet trung", "mach", "huyet ap", "mau",
    "mau so", "ma don", "so phieu", "cmnd", "cccd", "can cuoc",
    "dien thoai", "gioi tinh", "can nang", "loi dan", "kham lai",
    "vi su an toan", "tong dai", "ke don", "don so", "loi gioi", "thuong hieu",
)

# Từ khóa hành chính không thể xuất hiện trong tên thuốc (khớp trên cả đoạn văn bản).
_ADMIN_BLACKLIST_RE = re.compile(
    r"(?:\b(?:"
    r"dia\s*chi|chan\s*doan|ho\s*ten|benh\s*nhan|cmnd|cccd|can\s*cuoc|"
    r"dien\s*thoai|gioi\s*tinh|can\s*nang|mau\s*so|ma\s*don|so\s*phieu|"
    r"benh\s*vien|loi\s*dan|kham\s*lai|bac\s*si|y\s*si|vi\s*su\s*an\s*toan|"
    r"tong\s*dai|thuoc\s*dieu\s*tri"
    r")\b|\btuoi\s*(?:[:\-]|\d{1,3}\b))"
)

_SECTION_START_ANCHOR_RE = re.compile(
    r"\bth[uư][oôơ]c\s*d[iì][eê]u\s*tr[iịln]\b|\bthuoc\s*dieu\s*tr[il]?\b"
)

_SECTION_END_ANCHOR_RE = re.compile(
    r"\b(?:loi\s*dan|kham\s*lai|bac\s*si\s*/\s*y\s*si|(?:bac|y)\s*si\s*kham|"
    r"vi\s*su\s*an\s*toan|tong\s*dai)\b"
)

_POST_MED_FOOTER_RE = re.compile(r"\b(?:bac|y)\s*si\b")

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


def is_section_start_anchor(text: str) -> bool:
    """Nhận diện tiêu đề bắt đầu khu vực thuốc (VD: 'Thuốc điều trị:', 'Thược điều trị')."""
    normalized = _fold(text)
    if not normalized:
        return False
    return bool(_SECTION_START_ANCHOR_RE.search(normalized))


def is_section_end_anchor(text: str) -> bool:
    """Nhận diện phần chân trang đơn thuốc (VD: 'Lời dặn', 'Khám lại', 'Bác sĩ', 'Tổng đài')."""
    normalized = _fold(text)
    if not normalized:
        return False
    return bool(_SECTION_END_ANCHOR_RE.search(normalized))


def is_non_medicine_line(line: str) -> bool:
    """Dòng thông tin hành chính (địa chỉ, chẩn đoán, họ tên...) trên đơn."""
    normalized = _fold(line)
    if not normalized:
        return False
    if _ADMIN_BLACKLIST_RE.search(normalized):
        return True
    # Nhãn thường nằm đầu dòng, theo sau là dấu hai chấm.
    head = normalized.split(":", 1)[0].strip()
    return any(
        head == prefix or head.startswith(f"{prefix} ")
        for prefix in NON_MEDICINE_PREFIXES
    )


def filter_section_boxes(
    entries: list[tuple[tuple[int, int, int, int], list[str]]],
) -> list[tuple[tuple[int, int, int, int], list[str]]]:
    """Lọc vùng YOLO theo mốc 'Thuốc điều trị' (bỏ phần trên) và chân trang (bỏ phần dưới)."""
    if not entries:
        return entries
    ordered = sorted(entries, key=lambda item: ((item[0][1] + item[0][3]) / 2.0, item[0][0]))

    start_cut_y: float | None = None
    for bbox, crop_lines in ordered:
        combined = "\n".join(crop_lines)
        if is_section_start_anchor(combined):
            start_cut_y = float(bbox[3])
            break

    end_cut_y: float | None = None
    seen_med_row = False
    for bbox, crop_lines in ordered:
        cy = (bbox[1] + bbox[3]) / 2.0
        if start_cut_y is not None and cy <= start_cut_y:
            continue
        combined = "\n".join(crop_lines)
        if is_section_end_anchor(combined) or (
            seen_med_row and bool(_POST_MED_FOOTER_RE.search(_fold(combined)))
        ):
            end_cut_y = float(bbox[1])
            break
        if any(
            not is_non_medicine_line(ln)
            and not is_section_start_anchor(ln)
            and not looks_like_header(ln)
            for ln in crop_lines
        ):
            seen_med_row = True

    kept: list[tuple[tuple[int, int, int, int], list[str]]] = []
    for bbox, crop_lines in ordered:
        cy = (bbox[1] + bbox[3]) / 2.0
        if start_cut_y is not None and cy <= start_cut_y:
            continue
        if end_cut_y is not None and cy >= end_cut_y:
            continue
        kept.append((bbox, crop_lines))
    return kept


def filter_section_lines(lines: list[str]) -> list[str]:
    """Cắt danh sách dòng OCR từ dưới 'Thuốc điều trị' đến trước chân trang."""
    start_idx = -1
    for i, ln in enumerate(lines):
        if is_section_start_anchor(ln):
            start_idx = i
            break
    sliced = lines[start_idx + 1 :] if start_idx >= 0 else list(lines)

    end_idx: int | None = None
    seen_med_line = False
    for i, ln in enumerate(sliced):
        if is_section_end_anchor(ln) or (
            seen_med_line and bool(_POST_MED_FOOTER_RE.search(_fold(ln)))
        ):
            end_idx = i
            break
        if ln.strip() and not is_non_medicine_line(ln) and not looks_like_header(ln):
            seen_med_line = True
    return sliced[:end_idx] if end_idx is not None else sliced


def extract_quantity(
    line: str, *, allow_trailing_number: bool = True
) -> tuple[int | None, str]:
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
    patterns = (
        QUANTITY_PATTERNS
        if allow_trailing_number
        else (
            QUANTITY_LABEL_NUMBER,
            QUANTITY_X_NUMBER_UNIT,
            QUANTITY_MULTIPLIER,
            QUANTITY_NUMBER_UNIT,
        )
    )

    for pattern in patterns:
        match = re.search(pattern, searchable, flags=re.IGNORECASE)
        if not match:
            continue
        # A dose such as "1 viên/lần" or "x 1 viên/ngày" is not the dispensed quantity.
        tail = searchable[match.end():]
        if pattern in (QUANTITY_NUMBER_UNIT, QUANTITY_X_NUMBER_UNIT) and re.match(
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

    # Bỏ số ở đầu (đánh số dòng "1/", "5//", "1.", "2)", "G'", "Q/", "G1") và các ký hiệu bullet.
    bullet_pattern = re.compile(
        r"^[\-–—•*o\s]*(?:\d{1,2}\s*[/\.\)\-–—•,:]+|[gqvGQV]\s*(?:['’\"/\\\)]+|[1Il]\s+)|[/\.\)\-–—•]+)\s*"
    )
    match = bullet_pattern.search(_fold_aligned(original))
    if match:
        original = original[match.end() :]

    bullet_only = re.compile(r"^[\-–—•*o]+\s+")
    match = bullet_only.search(_fold_aligned(original))
    if match:
        original = original[match.end() :]

    original = _strip_usage_tail(original)

    # Bỏ dấu chấm phẩy, ngoặc vuông, hoặc ngoặc mở bị rớt dấu đóng ở cuối.
    cleaned = normalize_whitespace(original.strip(" \t,;:.|)]}"))
    while cleaned.endswith("(") and cleaned.count("(") > cleaned.count(")"):
        cleaned = normalize_whitespace(cleaned[:-1].strip(" \t,;:.|)]}"))
    return cleaned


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
        detected[-1].unit = _canonical_unit(_extract_dispense_unit(line))
        detected[-1].warnings = [w for w in detected[-1].warnings if w != "QUANTITY_UNCERTAIN"]
        detected[-1].raw_text = f"{detected[-1].raw_text} {line}"

    return True


def parse_lines(lines: list[str]) -> list[DetectedMedicine]:
    """Biến danh sách dòng OCR thành danh sách thuốc nhận diện được."""
    detected: list[DetectedMedicine] = []

    for raw_line in filter_section_lines(lines):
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
                unit=(
                    _canonical_unit(_extract_dispense_unit(line))
                    if quantity is not None
                    else None
                ),
                row_id=f"row_{len(detected)+1:03d}",
                warnings=["QUANTITY_UNCERTAIN"] if quantity is None else [],
            )
        )

    return detected


_STRENGTH = re.compile(
    r"(?:^|(?<=\D))(\d+(?:[.,]\d+)?\s*(?:mg|mcg|ug|g|ml|iu|ui))\b", re.I
)
_DISPENSE_UNIT = re.compile(
    r"(?:^|\b|[x×]\s*)\d+\s*(viên|vien|vỉ|vi|hộp|hop|ống|ong|chai|lọ|lo|gói|goi|tuýp|tuyp|bình|binh|ampoule|amp|sachet)\b",
    re.I,
)

_CANONICAL_UNIT_MAP = {
    "vien": "Viên",
    "vi": "Vỉ",
    "hop": "Hộp",
    "chai": "Chai",
    "lo": "Lọ",
    "binh": "Bình",
    "tuyp": "Tuýp",
    "goi": "Gói",
    "sachet": "Gói",
    "ong": "Ống",
    "amp": "Ống",
    "ampoule": "Ống",
}

_USAGE_PREFIX_RE = re.compile(
    r"^(?:cach\s*dung|hdsd|hd\s*su\s*dung|lieu\s*dung|huong\s*dan(?:\s*su\s*dung)?)\s*[:\-]?",
    re.I,
)
_USAGE_LINE_RE = re.compile(
    r"^(?:ngay\s+(?:uong|dung|nho|xit|suc|pha|ngam|\d+\s*lan)|"
    r"sang\s+\d+|trua\s+\d+|chieu\s+\d+|toi\s+\d+|"
    r"uong\s+(?:\d+|tung\b)|pha\s+\d+|hoa\s+(?:tan\s+)?\d+|"
    r"nho\s+(?:moi\s+|mat\b)|xit\s+(?:moi\s+|\d+)|suc\s+mieng|"
    r"ngam\s+\d+|cach\s+\d|"
    r"\d+\s*(?:v|vien|goi|ong|ml|giot|nhat)\s*/\s*(?:lan|ngay))",
    re.I,
)


def _canonical_unit(raw_unit: str | None) -> str | None:
    if not raw_unit:
        return None
    key = _fold(raw_unit)
    return _CANONICAL_UNIT_MAP.get(key, raw_unit.strip())


_HALLUCINATION_RE = re.compile(r"0{4,}|(.)\1{6,}|\d{9,}")
_HALLUCINATION_TOKEN_RE = re.compile(r"(?:0{5,}|(.)\1{6,}|\d{9,})")


def _is_ocr_hallucination(text: str) -> bool:
    """Phát hiện chuỗi OCR ảo giác lặp ký tự hoặc dãy số vô nghĩa >= 9 chữ số."""
    compact = re.sub(r"\s+", "", text or "")
    if not compact:
        return False
    if _HALLUCINATION_RE.search(compact):
        # Cho phép dòng có nội dung thuốc hợp lệ nếu chỉ dính 1 token số 0 ở cuối
        # (token ảo giác sẽ được tách bỏ riêng bằng sanitize_ocr_text).
        if not re.search(r"[A-Za-zÀ-ỹ]", compact) or bool(re.search(r"(.)\1{6,}", compact)):
            return True
        tokens = [t for t in re.split(r"\s+", (text or "").strip()) if t]
        kept = [t for t in tokens if not _HALLUCINATION_TOKEN_RE.search(t)]
        return len(kept) == 0
    return False


def sanitize_ocr_text(text: str) -> str:
    """Loại bỏ token ảo giác OCR (chuỗi nhiều số 0 / >=9 chữ số / lặp ký tự) khỏi một dòng."""
    raw = normalize_whitespace(text)
    if not raw:
        return ""
    tokens = raw.split(" ")
    cleaned: list[str] = []
    for tok in tokens:
        if _HALLUCINATION_TOKEN_RE.search(tok) and not re.search(r"(?:mg|ml|mcg|iu|ui)\b", tok, re.I):
            continue
        cleaned.append(tok)
    joined = normalize_whitespace(" ".join(cleaned))
    if not joined or _is_ocr_hallucination(joined):
        return ""
    return joined


_USAGE_TAIL_PATTERNS = (
    re.compile(
        r"\s*(?:\(|\[|\?)?\s*\b(?:ngay\s+uong|chia\s*\d+\s*(?:lan)?|(?:truoc|sau)\s+(?:an|ngu)|uong\s+\d+\s*(?:v|vien|ong|goi))\b.*$",
        re.IGNORECASE,
    ),
    re.compile(
        r"\s*(?:\(\s*|\?\s*)*\b(?:sang|trua|chieu|toi)\b(?:\s*[\-–/,)?]*\s*(?:\b(?:sang|trua|chieu|toi)\b|\b(?:sau|truoc)\s+an\b|\d+\s*(?:v|vien|ong|goi|g)?))*\s*[\)\.\?\s]*$",
        re.IGNORECASE,
    ),
)


def _strip_usage_tail(text: str) -> str:
    """Cắt bỏ phần hướng dẫn sử dụng bị dính vào đuôi tên thuốc từ OCR."""
    original = normalize_whitespace(text)
    if not original:
        return ""
    for _ in range(3):
        changed = False
        for pat in _USAGE_TAIL_PATTERNS:
            m = pat.search(_fold_aligned(original))
            if m and m.start() >= 3:
                candidate = normalize_whitespace(original[: m.start()].strip(" \t,;:.|-–—?()[]"))
                if len(candidate) >= 3 and candidate != original:
                    original = candidate
                    changed = True
        if not changed:
            break
    return original


_ITEM_NUMBER_PREFIX_RE = re.compile(
    r"^\s*(?:\d{1,2}\s*[/\.\)]+|[gqvGQV]\s*(?:['’\"/\\\)]+|[1Il]\s+))\s*\S"
)
_STRICT_ITEM_NUM_PREFIX_RE = re.compile(r"^\s*(\d{1,2})\s*[/\.\)]+\s*[A-Za-zÀ-ỹ]")


def _is_usage_segment(text: str) -> bool:
    folded = _fold(text)
    if not folded:
        return False
    if _USAGE_PREFIX_RE.match(folded) or _USAGE_LINE_RE.match(folded):
        return True
    return bool(
        re.search(
            r"(?:\b(?:moi\s+lan|sau\s+an|truoc\s+an|truoc\s+ngu|trong\s+\d+\s+ngay|"
            r"lan\s*/\s*ngay|vien\s*/\s*lan|v\s*/\s*(?:lan|ngay)|x\s*\d+\s*lan)\b|"
            r"\bsang\s*[\-–/,]\s*(?:trua|chieu|toi)\b|\b(?:trua|chieu)\s*[\-–/,]\s*toi\b|"
            r"\bchia\s*\d+(?:\s*lan)?\b|\buong\s+\d+\s*(?:v|vien|ong|goi)\b)",
            folded,
        )
    )


def _extract_strength(text: str) -> str | None:
    match = _STRENGTH.search(text)
    return match.group(1).replace(" ", "") if match else None


def _extract_dispense_unit(text: str) -> str | None:
    match = _DISPENSE_UNIT.search(text)
    return match.group(1) if match else None


def parse_medicine_row(crop_lines: list[str]) -> DetectedMedicine | None:
    """Phân tích một vùng `medicine_row` (từ YOLO) thành tối đa 1 DetectedMedicine.

    Khác với `parse_lines` (nhận text toàn trang nên phải gộp/lọc nhiều thuốc),
    hàm này nhận các dòng OCR của ĐÚNG một mục thuốc, tách riêng các ô/cụm
    cách dùng, số lượng cấp phát, đơn vị tính và tên thuốc mà không suy đoán
    khi thiếu số lượng.
    """
    cleaned_lines = []
    for ln in crop_lines:
        clean_ln = sanitize_ocr_text(ln)
        if clean_ln and not _is_ocr_hallucination(clean_ln):
            cleaned_lines.append(clean_ln)
    if not cleaned_lines:
        return None

    # Nếu dòng đầu chỉ là mảnh hướng dẫn dùng hoặc mảnh chữ bị cắt từ dòng trên
    # trong khi dòng kế tiếp bắt đầu rõ ràng bằng STT mục thuốc ("1/", "2/", "G'") -> bỏ qua.
    # Riêng nếu dòng đầu chỉ chứa SL (VD "x 20 viên") và phía sau KHÔNG có SL nào khác thì giữ lại.
    while (
        len(cleaned_lines) >= 2
        and not _ITEM_NUMBER_PREFIX_RE.match(cleaned_lines[0])
        and (_extract_strength(cleaned_lines[0]) is None or _is_usage_segment(cleaned_lines[0]))
        and _ITEM_NUMBER_PREFIX_RE.match(cleaned_lines[1])
    ):
        head_qty, head_rem = extract_quantity(cleaned_lines[0], allow_trailing_number=False)
        head_is_pure_qty = head_qty is not None and not clean_medicine_name(head_rem)
        later_has_qty = any(
            extract_quantity(ln, allow_trailing_number=False)[0] is not None
            for ln in cleaned_lines[1:]
        )
        if head_is_pure_qty and not later_has_qty:
            break
        cleaned_lines = cleaned_lines[1:]

    # Nếu đầu dòng 0 là 1 mục thuốc đánh STT, cắt bỏ phần rìa dưới nếu bị tràn sang STT tiếp theo.
    head_num_match = _STRICT_ITEM_NUM_PREFIX_RE.match(cleaned_lines[0])
    if head_num_match:
        head_num = head_num_match.group(1)
        for idx in range(1, len(cleaned_lines)):
            next_num_match = _STRICT_ITEM_NUM_PREFIX_RE.match(cleaned_lines[idx])
            if next_num_match and next_num_match.group(1) != head_num:
                cleaned_lines = cleaned_lines[:idx]
                break

    raw_text = "\n".join(cleaned_lines)

    # Tách từng dòng thành các ô/cụm theo dấu phân tách cột '|' hoặc '—'.
    cells: list[tuple[int, str]] = []
    for line_idx, line in enumerate(cleaned_lines):
        for seg in re.split(r"\s*(?:\||—)\s*", line):
            seg_clean = normalize_whitespace(seg)
            if seg_clean and not _is_ocr_hallucination(seg_clean):
                cells.append((line_idx, seg_clean))

    # Tách tập ô không phải hướng dẫn dùng và lọc bỏ tiêu đề bảng / thông tin hành chính rìa crop.
    non_usage_cells: list[tuple[int, str]] = []
    for line_idx, cell in cells:
        if _is_usage_segment(cell) and not _ITEM_NUMBER_PREFIX_RE.match(cell.strip()):
            continue
        folded_cell = _fold(cell)
        if folded_cell in {"stt", "tt", "dvt", "don vi", "sl", "so luong", "ten thuoc", "cach dung"}:
            continue
        if is_section_start_anchor(cell) or is_section_end_anchor(cell) or is_non_medicine_line(cell):
            continue
        if looks_like_header(cell) and not _extract_strength(cell):
            # Nếu một dòng bị lẫn tiêu đề bảng ("STT Tên thuốc..."), bỏ đoạn tiêu đề.
            continue
        non_usage_cells.append((line_idx, cell))

    if not non_usage_cells:
        return None

    # Phân loại ô: STT đầu hàng, đơn vị đứng riêng, số đứng riêng, cụm có SL+đơn vị, tên thuốc.
    quantity: int | None = None
    unit: str | None = None
    standalone_unit_cells: list[tuple[int, str]] = []
    standalone_int_cells: list[tuple[int, int, int]] = []  # (cell_pos, line_idx, val)
    candidate_name_parts: list[str] = []
    seen_name = False

    for pos, (line_idx, cell) in enumerate(non_usage_cells):
        folded = _fold(cell)

        # Ô chỉ là đơn vị tính ("Viên", "Vỉ", "Hộp"...).
        if folded in _CANONICAL_UNIT_MAP:
            standalone_unit_cells.append((line_idx, _CANONICAL_UNIT_MAP[folded]))
            continue

        # Ô chỉ là số nguyên ("1", "45").
        if re.fullmatch(r"\d{1,3}", folded):
            val = int(folded)
            # Số đứng đầu trước tên thuốc nhiều khả năng là STT (1..20), không phải SL.
            if not seen_name and line_idx == 0 and pos == 0:
                continue
            if 1 <= val <= 999:
                standalone_int_cells.append((pos, line_idx, val))
            continue

        # Trong crop YOLO (đã tách cột riêng), KHÔNG dùng trailing number trên ô tên thuốc
        # để tránh nhận nhầm mã/số hiệu sản phẩm (như "Oresol 245") thành số lượng.
        qty_found, rem = extract_quantity(cell, allow_trailing_number=False)
        if qty_found is not None:
            if quantity is None:
                quantity = qty_found
                unit = _canonical_unit(_extract_dispense_unit(cell))
            rem_clean = clean_medicine_name(rem)
            # Cắt bỏ tiền tố hướng dẫn nếu bị dính cùng ô (VD: "HDSD: ...").
            rem_clean = normalize_whitespace(_USAGE_PREFIX_RE.split(rem_clean, maxsplit=1)[0])
            if rem_clean and is_meaningful_name(rem_clean):
                candidate_name_parts.append(rem_clean)
                seen_name = True
            continue

        # Nếu chưa có tên thuốc hoặc là phần tiếp theo của tên (không phải nhiễu ngắn).
        cleaned_cell = clean_medicine_name(cell)
        # Bỏ phần cách dùng nếu bị dính sau dấu ':' hoặc từ khóa hướng dẫn trên cùng 1 ô.
        if cleaned_cell and is_meaningful_name(cleaned_cell):
            candidate_name_parts.append(cleaned_cell)
            seen_name = True

    if not candidate_name_parts:
        # Nếu mọi ô chữ đều là hướng dẫn sử dụng/tiêu đề và không còn từ có nghĩa -> bỏ qua.
        if not any(re.search(r"[a-zA-ZÀ-ỹ]{2,}", c) for _, c in non_usage_cells):
            return None
        # Fallback về `parse_lines` nếu cấu trúc ô bất thường.
        fallback = parse_lines(cleaned_lines)
        if fallback:
            item = fallback[0]
            item.raw_text = raw_text
            return item
        return None

    # Chọn tên thuốc chính (ưu tiên cụm đầu tiên có nghĩa; gộp tiếp nếu tên thuốc xuống dòng ngắn).
    name = candidate_name_parts[0]
    if len(candidate_name_parts) > 1 and not _extract_strength(name):
        extra = candidate_name_parts[1]
        if len(extra) <= 48 and not _is_usage_segment(extra):
            name = f"{name} {extra}"

    # Cắt bỏ phần đơn vị/số lượng hoặc cách dùng nếu còn dính ở đuôi tên thuốc.
    if quantity is None and standalone_int_cells:
        # Ưu tiên số lượng đi kèm cột ĐVT cùng hàng hoặc ở cuối hàng.
        chosen_val: int | None = None
        if standalone_unit_cells:
            unit_lines = {ln for ln, _ in standalone_unit_cells}
            for _pos, ln, val in standalone_int_cells:
                if ln in unit_lines:
                    chosen_val = val
                    break
        if chosen_val is None:
            chosen_val = standalone_int_cells[-1][2]
        quantity = chosen_val

    if quantity is not None and unit is None and standalone_unit_cells:
        unit = standalone_unit_cells[0][1]

    # Nếu không có số lượng cấp phát -> bắt buộc để unit = None (fail-closed V5).
    if quantity is None:
        unit = None

    strength = _extract_strength(name)
    if strength is None:
        for _, cell in non_usage_cells:
            strength = _extract_strength(cell)
            if strength is not None:
                break

    return DetectedMedicine(
        name=name,
        quantity=quantity,
        raw_text=raw_text,
        strength=strength,
        unit=unit,
        warnings=["QUANTITY_UNCERTAIN"] if quantity is None else [],
    )
