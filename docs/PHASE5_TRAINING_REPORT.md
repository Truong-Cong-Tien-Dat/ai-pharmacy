# Phase 5 — Đánh giá & Tích hợp Pipeline AI (`YOLOv8n + VietOCR + Parser`)

**Ngày hoàn thành:** 2026-12-10  
**Môi trường thực thi:** CPU local (`Intel Core i5-11400H`, `/tmp/aipharmacy_phase3_venv`, PyTorch `2.15.0+cpu`, Ultralytics `8.4.231`, VietOCR `0.3.13`).  
**Ràng buộc đã tuân thủ:** Không dùng tập `test` để tinh chỉnh ngược ngưỡng thuật toán (chỉ thử nghiệm tách dòng/lỗi chung trên tập `val`), không chạm database chính `ai_pharmacy`, không commit/push.

---

## 1. Cấu trúc Pipeline AI đã hoàn thiện (`YOLOv8n + VietOCR + Parser`)

1. **Weights đã nạp:**
   - **Stage 1 (`YOLOv8n`):** `ai_service/models/yolov8n_medicine.pt` (6,3 MB, huấn luyện trên Google Colab GPU với `dataset_v1_colab.zip`, 1 class duy nhất `0: medicine_row`).
   - **Stage 2 (`VietOCR`):** `ai_service/models/vietocr/{config.yml, weights.pth}` (145 MB, pretrained `vgg_transformer`, chạy offline `device: cpu`, `cnn.pretrained: False`, `image_max_width >= 1024`).
2. **Cập nhật mã nguồn (`ai_service/app/`):**
   - [engines.py](file:///home/dat/Documents/TestDANC/flashflow/ai_service/app/engines.py):
     - Sửa adapter `VietOcrEngine` sang chuẩn API `vietocr 0.3.13` (`Cfg.load_config_from_file` + `Predictor(cfg)` + `read_batch`).
     - Nâng cấp `YoloDetector.detect_rows`: chuẩn hóa bbox trong biên ảnh, lọc chiều cao tối thiểu, **triệt tiêu box con lồng nhau** (`intersection / min(area_a, area_b) >= 0.65`) và sắp xếp theo thứ tự đọc từ trên xuống dưới.
     - Nâng cấp `segment_row_lines`: tách cột theo trục X trước (`col_sum >= 3`, bỏ qua đường kẻ ngang 1–2px và cột kẻ bảng dọc) rồi tách dòng Y bên trong từng cột để `VietOCR` đọc đủ chữ bên phải/cột bảng mà không bị khoảng trắng rộng làm co nén ở `image_max_width`.
   - [pipeline.py](file:///home/dat/Documents/TestDANC/flashflow/ai_service/app/pipeline.py):
     - Gom toàn bộ cụm chữ của các vùng `medicine_row` trong ảnh thành một lượt `read_batch` qua `VietOCR` (tăng tốc CPU ~2,45×), sau đó gọi `parse_medicine_row` cho từng vùng crop.
     - Trả đúng hợp đồng AI v2 (`schema_version: "2.0"`, `status: "review_required"`, `engine: {"detector": "yolov8n", "ocr": "vietocr", "mode": "model"}`).
   - [parsing.py](file:///home/dat/Documents/TestDANC/flashflow/ai_service/app/parsing.py):
     - Bổ sung đơn vị `Bình`/`binh`, sửa `_extract_strength` hỗ trợ hàm lượng dính chữ (`Cefixim200mg` → `200mg`), và bổ sung `parse_medicine_row` (tối đa 1 mục thuốc/vùng crop, tách riêng câu hướng dẫn sử dụng, ghép cột ĐVT/SL, chuẩn hóa `"Vi"` → `"Vỉ"`, không lấy trailing number trong tên thuốc như `"Oresol 245"`, giữ fail-closed `quantity = null` khi thiếu số lượng cấp phát).

---

## 2. Kết quả Đánh giá Định lượng trên Tập `test` (300 ảnh, 1.362 GT rows)

Nguồn: `ai_service/data/dataset_v1/phase5_yolo_metrics.json` & `ai_service/data/dataset_v1/phase5_eval_report.json`, đối chiếu trực tiếp với `ocr_baseline_report.json` (Phase 4).

### A. Bộ phát hiện dòng thuốc `YOLOv8n` (`model.val(split='test')`)
| Chỉ số | Giá trị đo được |
|---|---:|
| **Precision** | **97,65%** (`0.9765`) |
| **Recall** | **97,71%** (`0.9771`) |
| **mAP50** | **97,96%** (`0.9796`) |
| **mAP50-95** | **93,87%** (`0.9387`) |
| **Inference CPU (`640px`)** | **67,9 ms/ảnh** (lần chạy `OMP_NUM_THREADS=2`) |

### B. Bộ nhận diện chữ `VietOCR` vs `RapidOCR` Baseline (trên crop `medicine_row`)
| Tập đánh giá | `RapidOCR` Baseline (Phase 4) | `VietOCR` (Phase 5) | Cải thiện |
|---|---:|---:|---:|
| **30 ảnh đầu (128 dòng — đối xứng 1:1)** | CER `42,38%` / WER `93,33%` | **CER `32,55%` / WER `41,81%`** | Giảm `9,83%` CER, giảm **`51,52%` WER** |
| **Toàn bộ 300 ảnh test (1.362 dòng)** | — | **CER `25,16%` / WER `36,14%`** | — |

### C. Toàn bộ Pipeline End-to-End (`YOLOv8n + VietOCR + Parser` vs Phase 4 Baseline)
| Chỉ số (trên 1.362 GT rows) | Phase 4 Baseline (No YOLO + RapidOCR) | Phase 5 (`YOLOv8n + VietOCR + Parser`) | Trên các dòng khớp (`1.232` matched) |
|---|---:|---:|---:|
| **Số dòng dự đoán (`pred_rows`)** | 4.555 (nhiễu 3,34×) | **1.349** (sát 1.362 GT) | — |
| **Row Recall** | 100,00% | **90,46%** | — |
| **Row Precision** | 29,90% | **91,33%** (+61,43%) | — |
| **Row F1** | 46,04% | **90,89%** (+44,85%) | — |
| **`name_exact`** | 35,02% | **75,33%** | **83,28%** |
| **`name_fuzzy_85`** | 100,00% | **79,52%** | **87,91%** |
| **`strength_exact`** | 51,32% | **84,95%** | **93,91%** |
| **`quantity_exact`** | 46,62% | **83,26%** | **92,05%** |
| **`unit_exact`** | 19,75% | **83,11%** (+63,36%) | **91,88%** |
| **`full_row_exact`** | **6,31%** (`86/1.362`) | **72,03%** (`981/1.362`, **×11,4**) | **79,63%** |
| **Thời gian xử lý CPU (đơn tiến trình, 10 ảnh)** | `12.333,5 ms/ảnh` | **5.034,8 ms/ảnh** (nhanh **2,45×**) | — |

**Bảo vệ trường khuyết số lượng (`quantity = null`, 133 GT rows):**
- Khớp và giữ nguyên `null`: **`107 / 133`** (**93,86%** trong số `114` dòng được match).
- Đoán nhầm thành số (`hallucinated_quantity`): **`7`** dòng (`19` dòng còn lại thuộc `MISSED_ROW`).

---

## 3. Phân tích Lỗi (Error Analysis theo Layout & Camera Mode)

### Theo chế độ ảnh sạch vs ảnh camera (`by_camera_mode`)
| Chế độ ảnh | GT rows | Row Recall | `quantity_exact` | `full_row_exact` |
|---|---:|---:|---:|---:|
| **`clean`** (ảnh quét thẳng 0°) | 464 | **99,57%** | **96,98%** | **96,34%** |
| **`camera`** (xoay nghiêng ±2,5°, đổ bóng, blur, nhiễu) | 898 | 85,75% | 76,17% | **59,47%** |

### Theo từng Layout (`by_layout`)
| Layout | GT rows | Row Recall | Row Precision | `name_exact` | `strength_exact` | `quantity_exact` | `unit_exact` | `full_row_exact` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **`clinic_list`** | 279 | 93,55% | 95,96% | 83,51% | 89,96% | 89,25% | 88,53% | **81,36%** |
| **`multiline_split`** | 255 | 96,08% | 96,46% | 80,39% | 87,06% | 91,37% | 92,16% | **79,22%** |
| **`table_borderless`** | 260 | 89,62% | 90,66% | 74,62% | 83,08% | 85,38% | 85,38% | **74,23%** |
| **`single_line_table`** | 273 | 94,87% | 94,87% | 80,95% | 93,41% | 75,82% | 75,46% | **69,96%** |
| **`table_bordered`** | 295 | **79,32%** | **79,86%** | **58,64%** | **72,20%** | 75,59% | 75,25% | **56,95%** |

### Nguyên nhân gốc các nhóm lỗi còn lại (đã kiểm chứng trên `visual_check_phase5/` & `sample_failures`)
1. **Đường kẻ bảng xoay nghiêng trong `table_bordered` (gây tụt từ `96,34%` bản sạch xuống `56,95%`):**
   Khi bảng có viền ngang/dọc bị xoay `±2°`, cạnh trên của `medicine_row` trong AABB chạm vào viền kẻ bảng khiến `segment_row_lines` đôi lúc cắt thành dải mảnh chứa nét kẻ ngang. `VietOCR` pretrained (chưa fine-tune trên vùng nhiễu đường kẻ) sinh ảo giác chuỗi ASCII/tiếng Anh (`STICILITUDENTS`, `Contractionalized`, `TRANSMONDERS` — quan sát trực tiếp tại `pred_table_bordered_test_00001.jpg`), làm sụt `name_exact` và `Row Recall` khi đánh giá tên thuốc.
2. **Dính chữ dòng trên/dưới ở bảng ngang xoay (`single_line_table`, `test_00003.jpg`):**
   Do chiều rộng dòng ~800px xoay `+2,35°`, AABB ôm luôn góc của STT dòng trên hoặc tiêu đề `"STT Tên thuốc"`, khiến dòng khuyết số lượng bị dính chữ số `"3"` hoặc `"1"` làm số lượng cấp phát (`hallucinated_quantity = 7`).
3. **Lỗi đọc ký tự OCR thô (`VietOCR` chưa fine-tune):**
   Chữ tên thuốc ít phổ biến hoặc bị mờ nhẹ đôi lúc mất chữ cuối (`"625m"`, `"50m"` thay vì `"625mg"`, `"50mg"`, hoặc `"Nước mái nhân tạo"` thay vì `"Nước mắt nhân tạo"`). Lưu ý ở tầng sản phẩm thực tế, Core Backend chạy `MedicineMatcher` so khớp mờ (`fuzzy + token`), nên các lỗi nhỏ 1 ký tự như `"Nước mái nhân tạo"` vẫn có thể xếp hạng ứng viên cho người dùng review xác nhận (Phase 6 sẽ đo cả luồng khớp Backend end-to-end).

---

## 4. Ảnh Kiểm tra Trực quan & Kiểm thử Hồi quy

- **5 ảnh minh họa dự đoán Phase 5 (`ai_service/data/dataset_v1/visual_check_phase5/`):**
  - `pred_clinic_list_test_00007.jpg` (5/5 dòng khớp 100%)
  - `pred_multiline_split_test_00002.jpg`
  - `pred_single_line_table_test_00003.jpg`
  - `pred_table_bordered_test_00001.jpg`
  - `pred_table_borderless_test_00000.jpg`
- **Kiểm thử tự động `pytest` (`ai_service/tests/test_phase5_pipeline.py` + toàn bộ suite):**
  - `pytest tests -q -o addopts=''` → **69 passed** (62 test Phase 1–4 cũ + 7 test Phase 5 mới kiểm tra nạp model `YOLOv8n` + `VietOCR` thật, luồng `ScanPipeline` trả `mode: "model"` đúng hợp đồng AI v2 và các ca biên `parse_medicine_row`).

---

## 5. Khuyến nghị bước tiếp theo (Phase 6)
1. **Tối ưu tiền xử lý deskew/xóa nét kẻ bảng có chọn lọc ở Phase 6 (trước OCR) hoặc fine-tune nhẹ `VietOCR` trên các crop trích xuất từ tập `train`**, tập trung vào bảng `table_bordered` xoay nghiêng để kéo nhóm `camera` tiệm cận mức `96,34%` của `clean`.
2. **Tích hợp & Kiểm thử End-to-End AI Service → Core Backend → Flutter Web** trên `ai_pharmacy_test` dùng `YOLOv8n + VietOCR` thật để đo tỷ lệ khớp catalog (`MedicineMatcher`) và thời gian phản hồi thực tế.
