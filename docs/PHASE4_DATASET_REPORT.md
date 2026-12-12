# Phase 4 — Dataset Preparation & OCR Baseline Report

**Ngày hoàn thành:** 2026-12-09  
**Phạm vi:** Phase 4.1 (Hardware/Code Audit + OCR Baseline), Phase 4.2 (Label Spec), Phase 4.3 (Prototype 150 ảnh & Tinh chỉnh Generator), Phase 4.4 (Sinh `dataset_v1` 2.600 ảnh chống rò rỉ dữ liệu & Kiểm tra toàn vẹn).  
**Ràng buộc đã tuân thủ:** Không đụng database chính `ai_pharmacy`, không đổi stack (`FastAPI + YOLOv8n + VietOCR`), không sửa nghiệp vụ V5.0, chưa chạy train model chính thức, chưa commit/push.

---

## 1. Cấu hình Phần cứng & Môi trường Python (Phase 4.1 Audit)

### A. Phần cứng thực tế trên máy
- **GPU / CUDA:** Không có GPU NVIDIA khả dụng (`nvidia-smi`: không giao tiếp được driver NVIDIA; `nvcc`: không có). Mọi tác vụ chạy trên CPU.
- **CPU:** Intel(R) Core(TM) i5-11400H @ 2.70GHz (6 cores / 12 threads).
- **RAM:** 7.5 GiB tổng (~2.3 GiB khả dụng lúc kiểm tra, Swap 8.0 GiB).
- **Ổ đĩa:** `/dev/nvme0n1p5` (118 GB), trống **18 GB** trước khi sinh dataset.

### B. Trạng thái thư viện Python (`Python 3.12.3`)
- **System Python (`/usr/bin/python3`):** Có sẵn `Pillow 10.2.0`; thiếu `torch`, `ultralytics`, `vietocr`, `cv2`, `numpy`, `rapidocr-onnxruntime`, `pytest`, `fastapi`.
- **Venv chạy AI Service & Baseline (`/tmp/aipharmacy_phase3_venv`):**
  - Đã cài: `fastapi 0.166.0`, `Pillow 13.0.0`, `pytest` + `httpx`, `rapidocr-onnxruntime 1.4.4`, `onnxruntime 1.32.0`, `opencv-python 5.1.0.95`, `numpy 2.5.5`.
  - Còn thiếu (dành cho Phase 5 train/tích hợp model): `torch`, `ultralytics`, `vietocr`, `easyocr`. Không tự ý cài đè bộ `torch` CUDA nặng khi máy không có GPU và dung lượng ổ trống hạn chế.

---

## 2. Chuẩn hóa Generator & Sinh `dataset_v1` Chống Rò Rỉ (Phase 4.2–4.4)

### A. Các nâng cấp trong `ai_service/app/synthetic.py`
1. **Tên thuốc Việt Nam thực tế & đủ 24 thuốc seed DB:**
   - Mở rộng lên **44 thuốc thực tế Việt Nam**, bao gồm đủ 24 sản phẩm trong `db/seed.sql` (thay thế cặp tên giả `Amoxicillin ABC/XYZ 500mg` trên đơn thực tế thành `Amoxicillin Domesco 500mg` và `Amoxicillin Imexpharm 500mg`, chuẩn hóa chính tả `Siro ho bổ phế`, `Nước súc miệng Vitas` để khớp fuzzy catalog matching của backend) kết hợp 20 biệt dược/thuốc phổ biến tại Việt Nam (`Efferalgan 500mg`, `Hapacol 650mg`, `Klamentin 875/125mg`, `Cefuroxim 500mg Stada`, `Telfast HD 180mg`, `Nexium Mups 40mg`, `Gaviscon`, `Smecta 3g`, `Coversyl 5mg`, `Crestor 10mg`, ...).
   - Giữ nguyên `SAMPLE_MEDICINES` tương thích ngược cho `ai_service/tests/test_integration.py`.
2. **Ràng buộc số lượng cấp phát hợp lý theo đơn vị tính (`UNIT_QUANTITY_RANGES`):**
   - `Viên`: 4–60 | `Vỉ`: 1–6 | `Hộp` / `Chai` / `Lọ` / `Bình` / `Tuýp`: 1–3 | `Gói`: 5–30.
   - ~10% dòng thuốc cố tình khuyết số lượng (`quantity = null`, `unit = null`) và giữ `strength = null` cho thuốc không ghi hàm lượng.
3. **5 bố cục đơn thuốc in máy Việt Nam:**
   - `table_bordered` (bảng có khung & đường chia cột STT / Tên thuốc / ĐVT / SL)
   - `table_borderless` (bảng không kẻ khung dọc)
   - `clinic_list` (danh sách đánh số kiểu phòng khám)
   - `multiline_split` (tên → cách dùng → dòng số lượng tách riêng)
   - `single_line_table` *(mới)*: bảng ngang 1 dòng (`STT | Tên thuốc & Hàm lượng | ĐVT | SL | Cách dùng`)
   - Đa dạng cách ghi hướng dẫn sử dụng (có hoặc bỏ tiền tố `Cách dùng:`/`HDSD:`/`HD sử dụng:`, viết tắt kiểu `1v/lần`, `Sáng 1v tối 1v`).
4. **Hiệu ứng camera chân thực (~65% mẫu) & đồng bộ tọa độ BBox:**
   - Áp dụng xoay nghiêng (`-2.5°..+2.5°` với `expand=True` và tính lại tọa độ 4 góc thành tight axis-aligned bounding box), đổ bóng/ánh sáng không đều gradient, điều chỉnh sáng/tương phản, làm mờ Gaussian nhẹ (`0.3–0.8`), nhiễu hạt camera nhẹ và nén JPEG chất lượng 70–95 (mẫu camera: 70–88; mẫu scan sạch: 88–95).

### B. Cơ chế chống rò rỉ dữ liệu (Zero Data Leakage)
Trước khi sinh ảnh, `SPLIT_POOLS` tách rời hoàn toàn giữa `train` / `val` / `test`:
- **Tên thuốc rời nhau 100%:** `train` (24 thuốc), `val` (10 thuốc), `test` (10 thuốc) — **0 thuốc trùng nhau giữa bất kỳ cặp split nào**, nhưng gộp cả 3 tập phủ trọn `seed_id` 1..24.
- **Metadata & template rời nhau 100%:** Phòng khám, bác sĩ, họ tên bệnh nhân, chẩn đoán, cụm mở đầu cách dùng và lời dặn cuối đơn đều tách biệt hoàn toàn giữa 3 tập + seed PRNG riêng biệt.

### C. Thống kê Dataset `ai_service/data/dataset_v1/` (217 MB, đã loại trừ trong `.gitignore`)
Nguồn: `ai_service/data/dataset_v1/validation_report.json`

| Split | Số ảnh | Số `medicine_row` | Camera augmented | `qty = null` | `strength = null` | Số thuốc phân biệt | Lỗi |
|---|---:|---:|---:|---:|---:|---:|---:|
| **`train`** | 2.000 | 8.994 | 1.301 (65,1%) | 892 | 1.512 | 24 | **0** |
| **`val`** | 300 | 1.311 | 204 (68,0%) | 131 | 365 | 10 | **0** |
| **`test`** | 300 | 1.362 | 201 (67,0%) | 133 | 532 | 10 | **0** |
| **Tổng cộng** | **2.600** | **11.667** | **1.706 (65,6%)** | **1.156** | **2.409** | **44** | **0** |

**Phân bố layout đồng đều trên cả 3 tập:**
- `train`: `clinic_list` (380), `multiline_split` (399), `single_line_table` (401), `table_bordered` (396), `table_borderless` (424).
- `val`: `clinic_list` (60), `multiline_split` (52), `single_line_table` (63), `table_bordered` (59), `table_borderless` (66).
- `test`: `clinic_list` (63), `multiline_split` (58), `single_line_table` (60), `table_bordered` (64), `table_borderless` (55).

**Kết quả kiểm tra toàn vẹn & chống leakage (`validation_report.json`):**
- `passed`: **`true`** (`error_count = 0`).
- `0` ảnh hỏng, `0` nhãn YOLO sai định dạng (`0: medicine_row`), `0` bbox vượt kích thước ảnh hoặc diện tích ≤ 0.
- `zero_hash_leakage`: **`true`** (`train∩val = 0`, `train∩test = 0`, `val∩test = 0` theo SHA-256 file ảnh).
- `zero_medicine_pool_overlap`: **`true`** (0 tên thuốc trùng giữa 3 tập).
- Đã kiểm tra trực quan 5 ảnh `ai_service/data/dataset_v1/visual_check/audit_test_0000{0,1,2,3,7}.jpg` phủ đủ 5 layout + hiệu ứng camera (`cam=True`, JPEG `q=75..88`, góc `-2.45°..+2.35°`): khung bao đúng từng mục thuốc và chữ đọc rõ ràng. *(Lưu ý kỹ thuật cho Phase 5: ở bảng ngang rộng `single_line_table` khi xoay `+2.35°`, bbox AABB chuẩn hóa theo trục của YOLO cao hơn chiều cao dòng thật do cạnh ngang nghiêng, nên bước crop sang VietOCR ở Phase 5 nên kết hợp ngưỡng lọc chiều cao / `segment_text_lines` hoặc padding kiểm soát).*

---

## 3. Kết quả Đo OCR Baseline trên 300 ảnh Tập `test` (Phase 4.1 Benchmark)

Nguồn: `ai_service/data/dataset_v1/ocr_baseline_report.json` (`ScanPipeline` không có YOLO, dùng `RapidOCR` whole-page + heuristic parser hiện tại trên CPU với 3 workers; thời gian chạy: `1562.54s`, trung bình `12,333.5 ms/ảnh` tính cả 30 ảnh đầu có đo crop).

| Nhóm chỉ số | Kết quả Baseline hiện tại | Ghi chú kỹ thuật |
|---|---:|---|
| **Row Recall (khớp mờ tên ≥ 0.55)** | **100.0%** (`1.362 / 1.362`) | Tìm được tên dòng thuốc |
| **Row Precision** | **29.90%** (`1.362 / 4.555` dòng dự đoán) | Phát sinh **3,34× số dòng thừa** do không có YOLO tách khung, nên tiêu đề/cách dùng/cột bị tách thành row giả |
| **Row F1** | **46.04%** | Hạn chế nặng do precision thấp |
| **CER / WER (Whole-page raw_text vs GT rows)** | **CER `1.2752`** / **WER `1.1479`** | > 1.0 vì whole-page chứa thêm tiêu đề phòng khám/bệnh nhân/footer ngoài vùng thuốc |
| **CER / WER thuần OCR trên crop GT (`30` ảnh đầu, `128` rows)** | **CER `42.38%`** / **WER `93.33%`** | `RapidOCR` (model mặc định PP-OCR) làm **mất dấu tiếng Việt** (VD: `Nước mắt nhân tạo` → `Nuoc mat nhan tao`) và **dính khoảng trắng trước hàm lượng** (`Cefixim200mg`) |
| **Trích xuất `name` (exact / fuzzy ≥ 0.85)** | **35.02%** / **100.0%** | `name_exact` thấp do mất dấu & dính chữ `200mg` |
| **Trích xuất `strength` exact** | **51.32%** | Dính chuỗi `Cefixim200mg` làm regex `\b\d+mg` bỏ sót hàm lượng |
| **Trích xuất `quantity` exact** | **46.62%** | Tụt mạnh khi cột SL tách khỏi tên thuốc |
| **Trích xuất `unit` exact** | **19.75%** | Bảng tách cột ĐVT/SL sang dòng text riêng khi OCR toàn trang |
| **Chính xác toàn bộ dòng (`name + strength + quantity + unit`)** | **6.31%** (`86 / 1.362`) | Mốc khởi đầu rất rõ để so sánh mức nhảy vọt khi thay bằng `YOLOv8n + VietOCR` + parser cải tiến ở Phase 5 |
| **Bảo vệ `quantity = null` (`133` dòng GT `null`)** | **96.24% giữ `null`** (`128/133`), `5` dòng bị đoán nhầm số | 3,76% trường hợp bị lọt số từ chữ liều dùng/lỗi OCR |

### Phân rã theo Layout & Camera Mode (`accuracy trên toàn bộ GT rows`)
- **Theo ảnh sạch vs ảnh camera:**
  - `clean` (`464` rows): `quantity_exact = 63.79%`
  - `camera` (`898` rows): `quantity_exact = 37.75%` *(xoay nghiêng làm RapidOCR whole-page tách cột số lượng lệch hàng so với tên thuốc)*
- **Theo layout:**
  - `single_line_table`: `quantity_exact = 79.12%`, `full_row_exact = 4.76%`
  - `table_bordered`: `quantity_exact = 56.95%`, `full_row_exact = 9.49%`
  - `table_borderless`: `quantity_exact = 55.00%`, `full_row_exact = 6.15%`
  - `clinic_list`: `quantity_exact = 27.24%`, `full_row_exact = 6.81%`
  - `multiline_split`: `quantity_exact = 12.55%`, `full_row_exact = 3.92%` *(thấp nhất vì dòng cách dùng chen giữa tên thuốc và dòng số lượng)*

---

## 4. Kiểm thử Mã nguồn AI sau Chỉnh sửa cuối

- `pytest tests -q -o addopts=''` (sau khi thêm `tests/test_synthetic_phase4.py` và nâng cấp `synthetic.py`): **62 passed** (59 test Phase 1–3 cũ + 3 test Phase 4 mới kiểm tra đủ 5 layout, giới hạn số lượng theo đơn vị, tách pool không trùng giữa 3 split, và kiểm chứng bộ validator phát hiện leakage/lỗi nhãn).

---

## 5. Kết luận & Bước tiếp theo (Chuyển sang Phase 5 khi được duyệt)

1. Tập `ai_service/data/dataset_v1/` (2.600 ảnh, 11.667 `medicine_row`, zero data leakage) và mốc OCR Baseline (`full_row_exact = 6.31%`, `Precision = 29.90%`, crop OCR `CER = 42.38%`) đã sẵn sàng làm chuẩn đối chiếu cho Phase 5.
2. Lưu ý phần cứng khi sang Phase 5: máy hiện tại không có GPU NVIDIA và ổ trống ~18 GB, nên nếu train `YOLOv8n` (2.000 ảnh train) hoặc chạy `VietOCR`, có thể cân nhắc chạy train `YOLOv8n` trên Google Colab GPU rồi tải file `yolov8n_medicine.pt` về `ai_service/models/`, hoặc chạy tối ưu CPU nếu chấp nhận thời gian train dài hơn.
