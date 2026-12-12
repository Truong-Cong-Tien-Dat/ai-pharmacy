# BÁO CÁO TỔNG HỢP HOÀN THIỆN DỰ ÁN KHÓA LUẬN: AI PHARMACY

**Tên đề tài:** Xây dựng hệ thống bán thuốc đa nền tảng tích hợp trí tuệ nhân tạo nhận diện đơn thuốc  
**Cơ sở dữ liệu chính:** MySQL (`ai_pharmacy`)  
**Ngày cập nhật xác nhận:** 2026-12-12  
**Trạng thái chung:** Đã hoàn thiện toàn bộ từ **Phase 1 đến Phase 7** trên cơ sở dữ liệu chính `ai_pharmacy`, hoàn tất kiểm thử tự động đa tầng, kiểm thử End-to-End (E2E) trên trình duyệt thật và chuẩn hóa bộ ảnh demo [dataIMGTest/](file:///home/dat/Documents/TestDANC/flashflow/dataIMGTest).

---

## 1. Xác nhận tiến trình & Trạng thái hoàn thiện dự án

### 1.1. Tổng hợp tiến trình hoàn thiện theo từng giai đoạn (Phase 1 – Phase 7)

| Giai đoạn | Hạng mục trọng tâm | Kết quả đạt được & Xác nhận trên hệ thống |
|---|---|---|
| **Phase 1** | Nền tảng CSDL & API cốt lõi | Thiết kế & triển khai CSDL MySQL (`roles`, `users`, `refresh_tokens`, `medicine_categories`, `medicines`, `inventory`), xác thực JWT + Refresh Token, tìm kiếm/lọc danh mục thuốc và xử lý nợ kỹ thuật MySQL `ERROR 1419` bằng cập nhật `search_key` tại tầng ứng dụng (`MedicineRepository`). |
| **Phase 2** | Thương mại điện tử & Quản trị | Hoàn thiện giỏ hàng (`carts`, `cart_items`), đơn hàng (`orders`, `order_items`), thanh toán giả lập `MOCK` (`payments`), transaction trừ kho an toàn và các endpoint quản trị đơn hàng/danh mục/tồn kho. |
| **Phase 3** | Tái thiết kế UI/UX V5.0 & Nghiệp vụ chính sách mua | Chuẩn hóa giao diện Flutter Web & Mobile responsive theo hệ thiết kế Medical Blue (20 nhóm màn hình `SCR-01`–`SCR-20`, font `Be Vietnam Pro`), bổ sung phân loại `OTC`/`RX`/`UNKNOWN`, cửa sổ trượt giới hạn mua (`Rolling Window`), khóa giao dịch đồng thời và bộ kiểm thử hồi quy V5.0. |
| **Phase 4** | Chuẩn hóa dữ liệu & OCR Baseline | Xây dựng bộ sinh đơn thuốc tiếng Việt tổng hợp (`ai_service/app/synthetic.py`) với **2.600 ảnh / 11.667 dòng thuốc** (`dataset_v1`: 2.000 `train`, 300 `val`, 300 `test`), tách biệt hoàn toàn pool thuốc & SHA-256 (`zero data leakage`). Thiết lập mốc baseline `RapidOCR` không YOLO (`full_row_exact = 6,31%`, `CER = 42,38%`). |
| **Phase 5** | Huấn luyện `YOLOv8n` & Tích hợp `VietOCR` | Huấn luyện `YOLOv8n` phát hiện class `medicine_row` (`mAP50 = 97,96%` ở bản v1) và ghép `VietOCR 0.3.13` (`vgg_transformer`) + parser cải tiến: `full_row_exact` nhảy vọt lên **72,03%** (**×11,4** baseline; đạt **96,34%** trên ảnh sạch), `CER` giảm còn **25,16%** trên 300 ảnh test. |
| **Phase 6** | Tích hợp AI thật Full-stack & Nâng cấp `dataset_v3_mixed` | Tích hợp hoàn chỉnh `FastAPI` (`mode: "model"`) vào Backend & Flutter Web. Bổ sung **Auto Document Crop**, tách dòng cục bộ (`morphological closing`), parser đơn bệnh viện (`1/`, `x 10 ống`) và tái huấn luyện sạch trên `dataset_v3_mixed` (`2.700` train / `400` val): nâng **`mAP50 = 99,51%`**, **`detect_rows F1 = 98,68%`**. |
| **Phase 7** | Hoàn thiện sản phẩm, chuyển DB chính & Chuẩn bị Demo | Chuẩn hóa **23/24 ảnh thuốc thật** (`600×600` px) + `1` ảnh dự phòng, làm giàu mô tả tiếng Việt 4 mục cho cả **24 sản phẩm**, đồng bộ schema/dữ liệu sạch lên **`ai_pharmacy`**, xây dựng bộ 5 ảnh demo [dataIMGTest/](file:///home/dat/Documents/TestDANC/flashflow/dataIMGTest), bổ sung nút **Mua ngay** + sửa chấm điểm `PrescriptionService._matchMedicine` (`nameScore >= 0.90`), và mở bán demo cả 24 sản phẩm (OTC & Rx) cho 2 luồng mua hàng. |

### 1.2. Kết quả kiểm thử tự động & End-to-End toàn hệ thống

Tất cả các bộ kiểm thử ở cả 3 tầng kiến trúc đều đã chạy xác minh sau các chỉnh sửa cuối cùng:

| Tầng kiểm thử | Lệnh thực thi | Kết quả thực tế | Phạm vi kiểm chứng |
|---|---|---|---|
| **AI Service (`Python`)** | `PYTHONPATH=. .venv/bin/pytest tests -q -o addopts=''` | **74 passed, 5 warnings** (`43.15s`) | Hợp đồng AI v2 (`schema_version: "2.0"`), nạp model thật `YOLOv8n + VietOCR`, parser tên/hàm lượng/số lượng/đơn vị, bảo vệ `QUANTITY_UNCERTAIN`, `synthetic.py`, endpoint `GET /health` & `POST /ai/prescription/scan`. |
| **Core Backend (`Dart Frog`)** | `dart test` & `dart_frog build` | **42 passed, 1 skipped** *(mặc định skip test DB tích hợp rời `V5_DB_INTEGRATION`)* | Đọc cấu hình môi trường `MYSQL_DATABASE`, chuẩn hóa hợp đồng AI v2, băm mật khẩu/token bảo mật, build server production `build/bin/server.dart` thành công. |
| **Frontend (`Flutter Web`)** | `flutter analyze` & `flutter test` & `flutter build web` | `flutter analyze`: **0 lỗi** · `flutter test`: **31 passed** · Build Web: **PASS** | Model `Medicine`, `Order`, `Prescription`, `PurchaseEligibility`, `CartProvider`, `PrescriptionProvider`, formatter tiếng Việt và rule mở bán demo trên `canPurchaseOnline`. |
| **E2E Trình duyệt (`Playwright`)** | Kịch bản Playwright Chromium (`1440×900`) trên `http://127.0.0.1:8765/` | **100% PASS** *(Luồng A & Luồng B)* | Đăng nhập, kiểm tra chi tiết thuốc OTC/Rx có đủ nút **Thêm vào giỏ hàng** & **Mua ngay**, checkout giỏ hàng, quét đơn [01_demo_tong_hop_otc_rx.jpg](file:///home/dat/Documents/TestDANC/flashflow/dataIMGTest/01_demo_tong_hop_otc_rx.jpg) khớp **4/4 dòng**, nhập tay SL thiếu, tạo đơn nháp `DRAFT`, thanh toán giả lập `MOCK` → `PAID`, hiển thị trong **Đơn hàng của tôi**, sau đó dọn sạch về `orders = 0`, `cart_items = 0`. |

---

## 2. Các chức năng đã hoàn thành & Điểm nhấn AI / Kỹ thuật đặc biệt

### 2.1. Danh mục chức năng đã hoàn thành

- **Phân hệ Khách hàng (`USER`):**
  - **Xác thực (`SCR-01`, `SCR-02`, `SCR-15`):** Đăng ký, đăng nhập JWT + Refresh Token tự động, quản lý hồ sơ cá nhân & địa chỉ giao hàng mặc định.
  - **Trang chủ, Danh mục & Chi tiết thuốc (`SCR-03`, `SCR-04`, `SCR-05`):** Tìm kiếm, lọc theo 6 danh mục thuốc và trạng thái còn hàng; hiển thị **24 sản phẩm** kèm ảnh thật chuẩn hóa `600×600`, giá bán, tồn kho, nhãn phân loại OTC/Rx, preview giới hạn mua từ Backend và **mô tả chi tiết 4 mục** (*Công dụng chính, Cách dùng tham khảo, Lưu ý & Chống chỉ định, Bảo quản*). Hỗ trợ cả 2 nút **Thêm vào giỏ hàng** và **Mua ngay**.
  - **Quét đơn thuốc AI & Rà soát (`SCR-06`, `SCR-07`, `SCR-08`, `SCR-09`, `SCR-10`):** Tải ảnh đơn thuốc từ máy tính/điện thoại (tương thích `XFile.readAsBytes` trên Web), chờ AI phân tích thời gian thực, hiển thị màn hình đối chiếu từng dòng với ảnh/văn bản gốc OCR, cảnh báo `QUANTITY_UNCERTAIN` với ô nhập tay, danh sách gợi ý sản phẩm thay thế khi chưa khớp tuyệt đối, thao tác bỏ chọn thuốc không mua và lưu lịch sử quét đơn thuốc.
  - **Giỏ hàng, Đơn nháp & Thanh toán giả lập (`SCR-11`, `SCR-12`, `SCR-13`, `SCR-14`):** Thêm/sửa/xóa sản phẩm trong giỏ, tạo đơn từ giỏ hoặc từ đơn thuốc AI (`DRAFT`), kiểm tra lại điều kiện trước khi chuyển thanh toán, thanh toán giả lập `MOCK` (không thu tiền thật), theo dõi trạng thái đơn hàng theo tab (`Nháp`, `Chờ thanh toán`, `Đã thanh toán`, `Đang xử lý`, `Hoàn thành`, `Đã hủy`) và hủy đơn hợp lệ.
- **Phân hệ Quản trị viên (`ADMIN` — `SCR-16` đến `SCR-20`):**
  - **Tổng quan & Quản lý thuốc (`SCR-16`, `SCR-17`):** Tạo mới, chỉnh sửa thông tin thuốc, phân loại `OTC`/`RX`/`UNKNOWN`, bật/tắt bán trực tuyến và cấu hình giới hạn mua động (`max_purchase_quantity`, `purchase_limit_days`).
  - **Danh mục & Tồn kho (`SCR-18`):** Quản lý nhóm danh mục và cập nhật số lượng tồn kho an toàn.
  - **Quản lý đơn hàng & Giám sát AI (`SCR-19`, `SCR-20`):** Cập nhật tiến trình xử lý đơn đã thanh toán (`PAID` → `PROCESSING` → `COMPLETED`), theo dõi thống kê tổng lượt quét AI, tỷ lệ thành công/thất bại và kiểm tra chi tiết văn bản OCR từng đơn để cải thiện dữ liệu.

### 2.2. Điểm nhấn Trí tuệ nhân tạo (AI Computer Vision & OCR) & Kỹ thuật đặc biệt

> **Phạm vi công nghệ:** Hệ thống tập trung chuyên sâu vào **Thị giác máy tính & Nhận dạng ký tự quang học (AI Computer Vision + OCR)** kết hợp kiến trúc web/mobile đa nền tảng và CSDL quan hệ giao dịch; **không sử dụng phần cứng IoT**.

1. **Pipeline AI 2 giai đoạn tối ưu cho đơn thuốc tiếng Việt (`ai_service/app/`):**
   - **Giai đoạn 1 — Phát hiện vùng dòng thuốc (`YOLOv8n`):** Mô hình `ai_service/models/yolov8n_medicine.pt` (train sạch từ đầu trên `dataset_v3_mixed` gồm `2.700` ảnh train và `400` ảnh val từ `dataset_v1` + đơn bệnh viện `hospital_rx`) phát hiện chính xác 1 class duy nhất `medicine_row`, đạt **`mAP50 = 99,51%`**, **`mAP50-95 = 95,08%`** và **`detect_rows F1 = 98,68%`** (`TP = 1.343, FP = 17, FN = 19`) trên tập kiểm thử độc lập `dataset_v1/test` (300 ảnh / 1.362 GT rows).
   - **Tiền xử lý thông minh cho ảnh chụp điện thoại ([engines.py](file:///home/dat/Documents/TestDANC/flashflow/ai_service/app/engines.py)):**
     - **Auto Document Crop (`auto_crop_document` & `_expand_paper_margin`):** Khi ảnh chụp có nền ngoài (bàn, chăn hoa văn) khiến vùng tờ giấy chiếm dưới `80%` khung hình, hệ thống dùng `MORPH_BLACKHAT` kết hợp gradient ngang (`Sobel`) để khoanh vùng chữ trên tờ đơn, tự động cắt gọn nền nhiễu và đệm lề giấy đồng màu trước khi đưa vào `YOLOv8n`, sau đó quy đổi tọa độ bbox về lại ảnh gốc.
     - **Khử box trùng & lồng nhau:** Lọc bỏ các box có chiều cao nhiễu (`< min_crop_height`), áp dụng NMS `iou = 0.45`, `conf = 0.15` và triệt tiêu box con lọt trong box lớn (`intersection / min_area >= 0.65`), sắp xếp đúng thứ tự đọc từ trên xuống dưới.
     - **Tách nền cục bộ & phân cột/dòng (`segment_row_lines`):** Dùng `cv2.MORPH_CLOSE` với kernel chữ nhật `(25, 15)` ước lượng nền giấy cục bộ (giúp chịu được bóng đổ góc và nếp gấp giấy khi ngưỡng mực `local_bg - gray >= 22`), thực hiện **X-split cột trước → Y-split dòng trong từng cột** và bỏ qua các đường kẻ bảng mảnh `1–2px` xoay nghiêng.
   - **Giai đoạn 2 — Nhận diện tiếng Việt có dấu (`VietOCR 0.3.13`):** Sử dụng kiến trúc `vgg19_bn` + Transformer (`vgg_transformer`, cấu hình `image_max_width >= 1024`) gom toàn bộ vùng chữ đã tách trong một ảnh để chạy **`predict_batch` một lượt trên CPU**, cải thiện mạnh độ chính xác dấu tiếng Việt so với PP-OCR/RapidOCR mặc định và tăng tốc xử lý CPU **2,45×** (`~5,0s/ảnh` bộ test chuẩn, `~6–9s/ảnh` full HTTP E2E).
   - **Hậu xử lý trích xuất cấu trúc (`ai_service/app/parsing.py`):** Tách sạch hàm lượng dính chữ (`Cefixim200mg` → `200mg`), nhận diện chuẩn các đơn vị cấp phát tiếng Việt (`Viên`, `Vỉ`, `Hộp`, `Chai`, `Lọ`, `Tuýp`, `Gói`, `Ống`, `Bình`), xử lý mẫu đơn bệnh viện (`1/`, `2/`, `x 10 ống`), và tách riêng dòng hướng dẫn sử dụng để không lấy nhầm liều uống hàng ngày thành số lượng mua.

2. **Cơ chế an toàn Fail-closed (`QUANTITY_UNCERTAIN`) & Human-in-the-loop:**
   - Khi đơn thuốc khuyết số lượng cấp phát hoặc chỉ có chỉ dẫn liều dùng (ví dụ *"Ngày uống 2 lần, mỗi lần 1 viên"*), Parser chủ động trả về **`quantity: null`** kèm cảnh báo **`QUANTITY_UNCERTAIN`** — tuyệt đối **không tự suy đoán hoặc quy đổi liều dùng thành số lượng**.
   - Áp dụng triết lý **Human-in-the-loop**: AI chỉ làm nhiệm vụ đọc thô (`status: "review_required"`), màn hình `SCR-08` buộc người dùng kiểm tra lại từng dòng, tự nhập số lượng cho ô bị khuyết hoặc chọn sản phẩm thay thế trước khi xác nhận sang đơn hàng.

3. **Thuật toán đối chiếu danh mục thông minh & Kiểm soát tồn kho / Rolling Window:**
   - Tại Backend ([medicine_matcher.dart](file:///home/dat/Documents/TestDANC/flashflow/backend/lib/src/utils/medicine_matcher.dart) & [prescription_service.dart](file:///home/dat/Documents/TestDANC/flashflow/backend/lib/src/services/prescription_service.dart)), hệ thống chuẩn hóa chuỗi (bỏ dấu tiếng Việt, tách liều dính chữ, lọc ký tự nhiễu) và chấm điểm lai giữa **tập token (Jaccard)**, **Bigram (Dice)** và **Levenshtein**, đồng thời lọc nghiêm ngặt sự khớp nhau của **hàm lượng (`dosage`)** và **đơn vị bán (`unit`)**. Khi tên thuốc trên đơn khớp trực tiếp `medicines.name` (`nameScore >= 0.90`) và đã qua lọc hàm lượng/đơn vị, Backend bảo toàn điểm khớp thay vì hạ điểm do đơn không in tên hãng/hoạt chất tiếng Anh.
   - Cơ chế **Rolling Window** trong [purchase_policy.dart](file:///home/dat/Documents/TestDANC/flashflow/backend/lib/src/services/purchase_policy.dart) tính tổng số lượng đã thanh toán thành công (`PAID`, `PROCESSING`, `COMPLETED` có `payments.status = 'SUCCESS'`) trong `N` ngày gần nhất (không tính đơn nháp hoặc thanh toán thất bại), khóa dòng người mua (`FOR UPDATE`) trong transaction khi checkout/thanh toán để chặn vượt hạn mức qua thao tác đồng thời.
   - *Lưu ý cấu hình bản Demo bảo vệ hiện tại:* Theo yêu cầu thuận tiện khi thuyết trình đa luồng, workspace hiện kích hoạt chế độ **mở bán trực tuyến cho toàn bộ 24 sản phẩm còn hàng (cả 15 OTC và 9 Rx) mà không bắt buộc kiểm định phê duyệt trước**, trong khi vẫn giữ nguyên nhãn phân loại (`OTC`/`RX`), kiểm tra tồn kho, transaction trừ kho/hoàn tác an toàn và cơ chế kiểm tra giới hạn mua theo kỳ hạn.

---

## 3. Luồng hoạt động chính của hệ thống (End-to-End Workflows)

### 3.1. Sơ đồ luồng tổng quát (Mermaid Flowchart)

```mermaid
flowchart TD
    Start(["Khách hàng đăng nhập trên Flutter Web / Mobile"]) --> Choice{"Chọn phương thức mua"}

    %% Luồng 1: Quét đơn thuốc AI
    Choice -->|"Luồng 1: Quét đơn thuốc AI"| Upload["Upload ảnh đơn thuốc từ máy / camera (SCR-06)"]
    Upload --> BackendPre["Backend lưu prescription & ảnh tĩnh, gọi POST /ai/prescription/scan"]
    BackendPre --> AutoCrop["AI Service: Auto Document Crop & đệm lề giấy nếu nền rộng"]
    AutoCrop --> YOLO["Stage 1: YOLOv8n detect từng vùng medicine_row (mAP50 = 99.51%)"]
    YOLO --> Seg["Tách nền cục bộ (morphological closing) & chia cột/dòng đọc"]
    Seg --> VietOCR["Stage 2: VietOCR vgg_transformer đọc batch tiếng Việt có dấu"]
    VietOCR --> Parse["Parser trích xuất name, strength, quantity, unit & cảnh báo QUANTITY_UNCERTAIN"]
    Parse --> Match["Backend đối chiếu 24 thuốc DB (MedicineMatcher + lọc dosage/unit)"]
    Match --> Review["Màn hình Review (SCR-08): kiểm tra, nhập tay SL thiếu, bỏ hoặc đổi thuốc"]
    Review --> ConfirmRx["Bấm Xác nhận -> Lưu CONFIRMED -> Tạo đơn nháp (DRAFT)"]
    ConfirmRx --> CheckoutRx["Tiếp tục mua (DRAFT -> PENDING_PAYMENT)"]

    %% Luồng 2: Mua trực tiếp từ danh mục
    Choice -->|"Luồng 2: Mua từ danh mục"| Browse["Xem 24 sản phẩm ảnh thật & mô tả 4 mục (SCR-03..05)"]
    Browse --> ActionCart["Bấm 'Thêm vào giỏ hàng' hoặc 'Mua ngay'"]
    ActionCart --> PolicyCart["Backend PurchasePolicy kiểm tra active, tồn kho & Rolling Window"]
    PolicyCart --> CartScreen["Màn hình Giỏ hàng (SCR-11) -> Bấm 'Tiếp tục tạo đơn'"]
    CartScreen --> OrderPending["Tạo Order (PENDING_PAYMENT)"]

    %% Nhánh thanh toán & quản trị dùng chung
    CheckoutRx --> MockPay["Thanh toán giả lập MOCK (Transaction FOR UPDATE + trừ tồn kho)"]
    OrderPending --> MockPay
    MockPay -->|"Thành công"| PaidOrder["Order -> PAID & Payment -> SUCCESS (hiển thị tại 'Đơn hàng của tôi')"]
    MockPay -->|"Lỗi / Hết tồn / Vượt hạn mức"| Rollback["Rollback Transaction, hoàn tồn kho & báo lỗi chi tiết"]
    PaidOrder --> AdminFlow["Admin (SCR-16..20): xử lý đơn (PROCESSING -> COMPLETED) & Giám sát AI"]
```

### 3.2. Giải thích chi tiết hai luồng nghiệp vụ cốt lõi

1. **Luồng 1 — Nhận diện đơn thuốc AI → Rà soát → Tạo đơn & Thanh toán:**
   - **Bước 1 (Tải ảnh & Lưu hồ sơ đơn):** Khách hàng chọn ảnh đơn thuốc tại `SCR-06`, Flutter gửi multipart bytes lên Backend (`POST /api/v1/prescriptions/scan`). Backend lưu file ảnh gốc cục bộ, tạo bản ghi `prescriptions` (`UPLOADED` → `PROCESSING`) và chuyển tiếp ảnh sang AI Service (`POST /ai/prescription/scan`).
   - **Bước 2 (Suy luận AI 2 giai đoạn):** AI Service chuẩn hóa hướng EXIF, chạy `auto_crop_document` (nếu ảnh chụp có viền nền lớn), chạy `YOLOv8n` phát hiện các bbox `medicine_row`, chạy `segment_row_lines` tách từng ô/dòng và gọi `VietOCR` đọc batch. Parser trích xuất từng trường; nếu khuyết số lượng thì gán `quantity = null` kèm `["QUANTITY_UNCERTAIN"]`.
   - **Bước 3 (Đối chiếu danh mục tại Backend):** Backend chạy `MedicineMatcher` + lọc `dosage`/`unit` trên bảng `medicines`, lưu kết quả vào `prescription_items` (`MATCHED`, `PARTIAL_MATCH`, `NOT_FOUND`) kèm danh sách gợi ý tối đa 5 ứng viên (`suggestions`).
   - **Bước 4 (Rà soát Human-in-the-loop & Tạo đơn):** Tại `SCR-08`, khách hàng đối chiếu với văn bản OCR gốc, nhập số lượng cho dòng `QUANTITY_UNCERTAIN` hoặc chọn sản phẩm thay thế/bỏ chọn dòng không mua, sau đó bấm **Xác nhận** (`POST /api/v1/prescriptions/{id}/confirm`). Khách có thể chọn **Lưu vào đơn hàng của tôi** (`DRAFT`) hoặc **Mua ngay** (`DRAFT` → `PENDING_PAYMENT`) rồi thực hiện thanh toán giả lập `MOCK` tại `SCR-14`.

2. **Luồng 2 — Mua trực tiếp từ Danh mục → Giỏ hàng → Thanh toán & Quản trị giám sát:**
   - **Bước 1 (Tra cứu & Preview điều kiện mua):** Từ Trang chủ hoặc Danh mục (`SCR-03`, `SCR-04`), khách hàng mở Chi tiết sản phẩm (`SCR-05`). Nếu đã đăng nhập, UI gọi `GET /api/v1/medicines/{id}/eligibility` để hiển thị số lượng đã mua và hạn mức còn lại theo `Rolling Window`.
   - **Bước 2 (Giỏ hàng & Khởi tạo đơn hàng):** Khi bấm **Thêm vào giỏ hàng** hoặc **Mua ngay**, Backend kiểm tra `PurchasePolicy.ensure` và tồn kho trong `inventory` trước khi ghi vào `cart_items`. Tại Giỏ hàng (`SCR-11`), bấm **Tiếp tục tạo đơn** sẽ chạy transaction kiểm tra lại giá/tồn kho/hạn mức để tạo `orders` ở trạng thái `PENDING_PAYMENT` và dọn giỏ hàng.
   - **Bước 3 (Thanh toán giả lập & Hậu kiểm quản trị):** Khi bấm **Thanh toán** (`POST /api/v1/orders/{id}/pay`), Backend khóa dòng user (`FOR UPDATE`), tái kiểm tra `PurchasePolicy.ensure`, ghi bảng `payments` (`MOCK`, `SUCCESS`), trừ `inventory.quantity` và cập nhật `orders.status = 'PAID'`. Nếu bất kỳ bước nào lỗi (kể cả lỗi INSERT payment), toàn bộ transaction rollback tự động. Sau đó Admin đăng nhập vào `SCR-16`..`SCR-20` để xử lý đơn hàng sang `PROCESSING`/`COMPLETED`, điều chỉnh tồn kho và giám sát lịch sử quét AI.

---

## 4. Kiến trúc Cơ sở dữ liệu & Sơ đồ quan hệ (ERD)

### 4.1. Công nghệ lưu trữ & Tổ chức dữ liệu
- **Hệ quản trị CSDL:** **MySQL** (database chính thức **`ai_pharmacy`**, chạy tách biệt hoàn toàn với database kiểm thử `ai_pharmacy_test`). Hệ thống **không sử dụng Firebase**.
- **Lưu trữ hình ảnh & static assets:** Toàn bộ 24 ảnh sản phẩm được lưu cục bộ tại [backend/assets/medicines/](file:///home/dat/Documents/TestDANC/flashflow/backend/assets/medicines) và phục vụ qua HTTP endpoint `/files/medicines/{name}` (có cấu hình CORS); ảnh đơn thuốc tải lên được lưu cục bộ trên server backend và truy xuất bảo mật theo quyền sở hữu qua `/api/v1/prescriptions/{id}/image`.

### 4.2. Danh sách đầy đủ 14 bảng trong database `ai_pharmacy`

| STT | Tên bảng | Mô tả vai trò trong hệ thống |
|---:|---|---|
| 1 | `roles` | Định nghĩa các vai trò truy cập hệ thống (`USER`, `ADMIN`, và vai trò lịch sử `PHARMACIST`). |
| 2 | `users` | Lưu thông tin tài khoản người dùng (`full_name`, `email`, `password_hash`, `phone`, `address`, `role_id`, `is_active`). |
| 3 | `refresh_tokens` | Quản lý hash của refresh token JWT phục vụ làm mới phiên đăng nhập và thu hồi token khi đăng xuất. |
| 4 | `medicine_categories` | Danh mục phân loại nhóm thuốc (Giảm đau - Hạ sốt, Kháng sinh, Vitamin & Khoáng chất, Hô hấp, Tiêu hóa...). |
| 5 | `medicines` | Bảng danh mục 24 sản phẩm thuốc kèm giá, đơn vị bán, `image_url`, `search_key`, mô tả chi tiết, phân loại `sale_classification` (`UNKNOWN`/`OTC`/`RX`) và cấu hình giới hạn mua V5.0 (`purchase_limit_enabled`, `max_purchase_quantity`, `purchase_limit_days`). |
| 6 | `inventory` | Quản lý số lượng tồn kho hiện có (`quantity`) tương ứng 1-1 với từng thuốc (`medicine_id`). |
| 7 | `carts` | Lưu giỏ hàng đại diện cho từng khách hàng (`1:1` theo `user_id`). |
| 8 | `cart_items` | Chi tiết các sản phẩm thuốc, số lượng và đơn giá tạm lưu trong giỏ hàng. |
| 9 | `prescriptions` | Lưu thông tin mỗi lần quét đơn thuốc AI (`user_id`, `image_url`, `status`, `ai_schema_version`, `ai_engine`, `ai_warnings`, trạng thái review & phiên bản nội dung). |
| 10 | `prescription_items` | Lưu từng dòng thuốc AI đọc được (`detected_name`, `detected_strength`, `detected_quantity`, `detected_unit`, `raw_text`, `bbox_json`, `warnings_json`) kèm kết quả khớp danh mục (`medicine_id`, `match_score`, `match_status`) và số lượng người dùng chốt (`confirmed_quantity`). |
| 11 | `prescription_review_audit` | Bảng nhật ký kiểm toán lịch sử review đơn thuốc (giữ nguyên tính toàn vẹn dữ liệu lịch sử). |
| 12 | `orders` | Lưu đơn hàng mua thuốc từ giỏ hàng hoặc từ đơn thuốc AI (`user_id`, `prescription_id`, `status`, `total_amount`, `shipping_address`). |
| 13 | `order_items` | Lưu chi tiết các dòng hàng trong đơn kèm snapshot đơn vị bán (`unit_snapshot`) và phân loại (`classification_snapshot`) tại thời điểm tạo đơn. |
| 14 | `payments` | Lưu giao dịch thanh toán giả lập (`method = 'MOCK'`, `amount`, `status`, `transaction_code`) gắn với từng đơn hàng. |

### 4.3. Sơ đồ quan hệ thực thể (ERD — Các bảng cốt lõi)

```mermaid
erDiagram
    users {
        int id PK
        int role_id FK
        varchar full_name
        varchar email UK
        varchar password_hash
        varchar phone
        text address
        tinyint is_active
    }

    medicines {
        int id PK
        int category_id FK
        int classified_by FK
        int policy_updated_by FK
        varchar name
        varchar generic_name
        varchar brand_name
        varchar dosage
        varchar unit
        decimal price
        varchar image_url
        enum sale_classification
        tinyint online_sale_allowed
        tinyint purchase_limit_enabled
        int max_purchase_quantity
        int purchase_limit_days
    }

    prescriptions {
        int id PK
        int user_id FK
        int reviewed_by FK
        varchar image_url
        enum status
        varchar ai_schema_version
        varchar ai_engine
        json ai_warnings
        enum review_status
    }

    prescription_items {
        int id PK
        int prescription_id FK
        int medicine_id FK
        varchar detected_name
        int detected_quantity
        varchar detected_strength
        varchar detected_unit
        int confirmed_quantity
        decimal match_score
        enum match_status
        enum status
        json bbox_json
        json warnings_json
    }

    orders {
        int id PK
        int user_id FK
        int prescription_id FK
        enum status
        decimal total_amount
        text shipping_address
    }

    order_items {
        int id PK
        int order_id FK
        int medicine_id FK
        varchar medicine_name
        int quantity
        decimal unit_price
        decimal total_price
        varchar unit_snapshot
        enum classification_snapshot
    }

    users ||--o{ prescriptions : "uploads and scans (user_id)"
    users ||--o{ orders : "places orders (user_id)"
    users ||--o{ medicines : "classifies / updates policy"
    prescriptions ||--|{ prescription_items : "contains detected rows (prescription_id)"
    medicines ||--o{ prescription_items : "matched product (medicine_id)"
    prescriptions ||--o| orders : "converts to optional order (prescription_id UK)"
    orders ||--|{ order_items : "contains line items (order_id)"
    medicines ||--o{ order_items : "purchased item (medicine_id)"
```

**Giải thích khóa chính (PK), khóa ngoại (FK) và mối quan hệ cốt lõi:**
- **`users` (`PK: id`):** Liên kết **`1:N`** tới `prescriptions` qua `prescriptions.user_id` (`FK`) và **`1:N`** tới `orders` qua `orders.user_id` (`FK`). Ngoài ra có FK tùy chọn `medicines.classified_by` và `medicines.policy_updated_by` ghi nhận quản trị viên cập nhật chính sách thuốc.
- **`medicines` (`PK: id`):** Liên kết **`1:N`** tới `prescription_items` qua `prescription_items.medicine_id` (`FK`, cho phép `NULL` khi AI chưa đối chiếu được sản phẩm phù hợp) và **`1:N`** tới `order_items` qua `order_items.medicine_id` (`FK`).
- **`prescriptions` (`PK: id`, `FK: user_id`):** Mỗi đơn thuốc có nhiều dòng thuốc nhận diện trong `prescription_items` (`1:N` qua `prescription_items.prescription_id`) và có thể chuyển đổi thành tối đa 1 đơn hàng trong `orders` (`1:0..1` thông qua ràng buộc duy nhất `orders.prescription_id` vừa là `FK` vừa là `UNIQUE`, giá trị `NULL` nếu đơn hàng tạo từ giỏ hàng).
- **`prescription_items` (`PK: id`, `FK: prescription_id, medicine_id`):** Cầu nối giữa kết quả AI thô (`detected_*`, `bbox_json`, `warnings_json`) và sản phẩm chuẩn hóa trong kho trước khi khách hàng xác nhận số lượng (`confirmed_quantity`).
- **`orders` (`PK: id`, `FK: user_id, prescription_id`) & `order_items` (`PK: id`, `FK: order_id, medicine_id`):** Lưu đầu đơn hàng và chi tiết từng dòng hàng đặt mua kèm snapshot đơn vị (`unit_snapshot`) và phân loại (`classification_snapshot`) nhằm bảo toàn tính lịch sử khi chính sách hoặc giá sản phẩm thay đổi về sau.

---

## 5. Phân công công việc cho 2 thành viên trong nhóm

Bảng phân chia nhiệm vụ được tổ chức bám sát 2 khối kỹ thuật trọng tâm của dự án (**Khối Hệ thống – Dữ liệu – AI Pipeline** và **Khối Giao diện – Dữ liệu sản phẩm – Kiểm thử QA & Tài liệu**):

| Thành viên | Vai trò chính | Các hạng mục & Module phụ trách | Sản phẩm bàn giao cụ thể |
|---|---|---|---|
| **Thành viên 1: Trương Công Tiến Đạt** | Kiến trúc hệ thống, AI Pipeline, Core Backend & CSDL | • Thiết kế kiến trúc 3 tầng (Flutter – Dart Frog – FastAPI) và CSDL MySQL (`ai_pharmacy`, `db/schema.sql`, các migration V5.0).<br>• Xây dựng Core Backend API (Dart Frog): Auth/JWT, Catalog, Cart, Order, Payment giả lập `MOCK`, `PurchasePolicy` (Rolling Window), `MedicineMatcher` & Admin APIs.<br>• Phát triển AI Service (FastAPI): bộ sinh dữ liệu tổng hợp chống rò rỉ (`synthetic.py`), huấn luyện mô hình `YOLOv8n` trên Colab GPU (`dataset_v1`, `dataset_v3_mixed`), tích hợp `VietOCR`, Auto Document Crop, `segment_row_lines` & `parsing.py`.<br>• Thiết lập bảo vệ DB test/chính, chạy kiểm thử tích hợp (`pytest`, `dart test`, Playwright E2E) và chuẩn bị bộ ảnh demo `dataIMGTest/`. | • Thư mục `backend/`, `ai_service/`, `db/`, `scripts/`<br>• Weights `yolov8n_medicine.pt` (`mAP50 = 99,51%`) + `VietOCR`<br>• Bộ 5 ảnh demo `dataIMGTest/` & `HUONG_DAN_DEMO.md`<br>• Báo cáo thực nghiệm AI & Backend (`PHASE4`–`PHASE6`). |
| **Thành viên 2: [Tên thành viên 2]** | Giao diện UI/UX, Chuẩn hóa dữ liệu thuốc, QA & Báo cáo | • Thiết kế giao diện & luồng trải nghiệm UI/UX trên Figma (hệ thống token Medical Blue, font `Be Vietnam Pro`, bố cục Desktop/Tablet/Mobile).<br>• Tham gia phát triển & hoàn thiện các màn hình Flutter Web/Mobile (`SCR-01` đến `SCR-20`): Khách hàng (Trang chủ, Danh mục, Chi tiết thuốc, Quét đơn, Review đối chiếu, Giỏ hàng, Đơn hàng, Hồ sơ) và Quản trị viên.<br>• Thu thập, chuẩn hóa bộ dữ liệu **24 sản phẩm thuốc** (ảnh chụp packshot `600×600` nền trắng & biên soạn nội dung mô tả chi tiết 4 mục cho từng thuốc).<br>• Thực hiện kiểm thử giao diện đa kích thước màn hình (`flutter test`, responsive 360px/390px/768px/1440px, Manual QA các luồng mua hàng) và tổng hợp, trình bày báo cáo khóa luận. | • Hệ thiết kế Figma & mã nguồn giao diện trong `app/`<br>• Bộ ảnh & mô tả 24 sản phẩm trong `backend/assets/medicines/` & `seed.sql`<br>• Ảnh chụp kiểm tra trực quan `docs/screenshots/`<br>• Tài liệu thuyết trình, `Final.md` & kịch bản demo bảo vệ đồ án. |

---

## 6. Thông tin vận hành nhanh khi bảo vệ đồ án

- **Flutter Web:** `http://127.0.0.1:8765`
- **Core Backend (Dart Frog):** `http://127.0.0.1:8081` (`MYSQL_DATABASE=ai_pharmacy`)
- **AI Service (FastAPI + YOLOv8n + VietOCR):** `http://127.0.0.1:8000` (`mode: "model"`)
- **Tài khoản demo (mật khẩu chung `Password123`):**
  - Khách hàng: `user@aipharmacy.vn`
  - Quản trị viên: `admin@aipharmacy.vn`
- **Bộ ảnh đơn thuốc chuẩn dùng thuyết trình:** [dataIMGTest/](file:///home/dat/Documents/TestDANC/flashflow/dataIMGTest) (xem chi tiết kịch bản từng ảnh tại [HUONG_DAN_DEMO.md](file:///home/dat/Documents/TestDANC/flashflow/dataIMGTest/HUONG_DAN_DEMO.md)).
