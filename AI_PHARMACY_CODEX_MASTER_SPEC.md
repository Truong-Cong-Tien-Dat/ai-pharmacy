# AI Pharmacy — Master Specification & Implementation Handoff for Codex

**Phiên bản:** 2.0 — MVP đơn thuốc in máy  
**Tên đề tài:** Xây dựng hệ thống bán thuốc đa nền tảng tích hợp trí tuệ nhân tạo nhận diện đơn thuốc  
**Tên sản phẩm:** AI Pharmacy

## 0. Chỉ thị dành cho Codex

Bạn là kỹ sư full-stack/AI tiếp quản repository AI Pharmacy do OpenCode xây dựng. Đây là dự án prototype đã có code, không phải greenfield. Nhiệm vụ là đọc, kiểm chứng, nâng cấp toàn diện UI/UX và cập nhật nghiệp vụ, AI, database, API, kiểm thử theo tài liệu này. Không chỉ tạo mockup hoặc giao diện tĩnh.

Nguồn tham chiếu: `README.md` (bản được cung cấp có tên `README(1).md`), `FRONTEND_REQUIREMENTS.md`, tài liệu bàn giao cũ `AI_Pharmacy_Project_Handoff.md` nếu có. Tài liệu master này ưu tiên đối với phạm vi mới; hai tài liệu cũ cung cấp baseline chức năng/API. Source và test thực tế là căn cứ xác minh hiện trạng, không phải lý do bỏ yêu cầu mới. Khi mâu thuẫn, ghi rõ vào báo cáo, không âm thầm thay đổi nghiệp vụ.

Phân biệt: **CHỐT** = phạm vi người dùng đã xác nhận; **YÊU CẦU** = chức năng/quy tắc cần giữ hoặc nâng cấp; **ĐỀ XUẤT** = lựa chọn kỹ thuật/UX có thể điều chỉnh sau audit; **CHƯA XÁC MINH** = thông tin báo cáo trong tài liệu, chưa kiểm chứng bằng source chạy thật.

### Quy tắc làm việc
- Đọc `AGENTS.md` nếu có, kiểm tra `git status`, cấu trúc repo, dependency, schema, migration, route, model, provider, test và script. Không xóa công việc chưa commit của người dùng.
- Không viết lại toàn bộ backend/database hoặc đổi stack khi chưa chứng minh cần thiết. UI được phép thiết kế lại hoàn toàn, ưu tiên tái sử dụng service/model/provider còn tốt.
- Không chạy reset DB mặc định, không dùng `git reset --hard`, không xóa dữ liệu, không tự commit/push/merge/deploy; chỉ thực hiện khi được người dùng yêu cầu. Không in secret, token, mật khẩu hoặc dữ liệu bệnh nhân. Dùng DB test riêng và migration có kiểm soát.
- Làm từng phase, kiểm thử sau mỗi phase, ghi kết quả thực tế (PASS/FAIL/NOT RUN) và nguyên nhân. Không bịa metrics, không biến mock thành AI thật.
- Nếu thiếu dependency/GPU/model/ảnh thật, hoàn thành các phần không bị chặn và ghi blocker rõ ràng. Khi gần hết context/token, cập nhật handover trước khi dừng.

## 1. Mục tiêu và phạm vi

**CHỐT:** AI MVP chỉ xử lý **đơn thuốc in máy**, không nhận diện chữ viết tay. Hai hành trình khách hàng: (A) chọn thuốc thủ công, (B) quét đơn in máy, rà soát kết quả và tạo đơn mua. AI hỗ trợ trích xuất, không chẩn đoán, kê đơn, tư vấn liều dùng, tự thay thế thuốc hay tự thanh toán. Người mua phải xác nhận; thuốc kê đơn phải qua dược sĩ và không được coi việc phê duyệt nội bộ là đủ để bán hợp pháp.

Đối tượng demo: Flutter Android và Web là mục tiêu ưu tiên đề xuất dựa trên kế hoạch dự án; README có Android/iOS/Web, scaffold có Linux. Không xóa scaffold iOS/Linux; xác nhận nền tảng phát hành cuối cùng với chủ dự án. iOS không được báo đã chạy nếu chưa kiểm thử. UI tiếng Việt, giá VND.

Ngoài MVP: đơn viết tay, PDF/HEIC, nhiều đơn trong một ảnh, chatbot, recommendation, thanh toán tiền thật, logistics, voucher, wishlist, cloud storage nâng cao. Không triển khai các phần này thay cho chức năng cốt lõi.

## 2. Kiến trúc và hiện trạng cần xác minh

```mermaid
flowchart LR
  U[Flutter Web / Android] -->|REST + JWT| B[Dart Frog Backend]
  B --> M[(MySQL)]
  B -->|Private API| A[FastAPI Python]
  A --> P[Image validation and preprocessing]
  P --> Y[YOLOv8 medicine_row]
  Y --> L[Text line segmentation]
  L --> O[VietOCR]
  O --> R[Parser and warnings]
  R --> B
  B -->|Matching and review| U
  D[Pharmacist workspace] --> B
```

Stack giữ nguyên: Flutter/Dart + Provider (xác minh implementation), Dart Frog REST, MySQL, Python FastAPI, YOLOv8n, VietOCR, JWT/access-refresh token. Không cho Flutter kết nối DB hoặc AI Service trực tiếp. Không thay MySQL bằng PostgreSQL hay Dart Frog bằng Node.js.

Theo README mới nhất: `mysql_dart` đã thay `mysql1` do lỗi đọc kết quả/prepare trên MySQL 8.0.46 làm POST orders sập. Đây là cập nhật so với handoff cũ; không mặc định lỗi HTTP 500 còn tồn tại, hãy chạy repro/smoke trên môi trường test và kiểm tra driver thực tế. README mô tả 10 bảng ở phần kiến trúc nhưng liệt kê 13 bảng ở phần database; lấy schema thật làm chuẩn. README báo 35 backend, 44 AI, 22 Flutter tests (101 tổng theo tài liệu cũ), không coi đó là kết quả chạy hiện tại.

Cấu trúc được mô tả:
- `app/lib/core`, `features`, `shared`: Flutter API, storage, theme, auth, catalog, cart, order, prescription, profile, admin.
- `backend/lib/src/{config,db,models,repositories,services,middleware,utils}`, `backend/routes/api/v1/`: nghiệp vụ và API.
- `ai_service/app/{main,pipeline,engines,parsing,synthetic}.py`, `tests/`: AI và generator.
- `db/schema.sql`, `seed.sql`, `setup.sh`, `scripts/{dev,smoke_test,load_test,repro_orders}.sh`.

Dữ liệu mẫu báo cáo: 24 thuốc, 8 danh mục, tài khoản USER/ADMIN/PHARMACIST. Không hiển thị credential demo trên UI. README cho biết fallback OCR có thể chạy không cần YOLO/VietOCR; phải kiểm tra `ocr_ready`, engine thực, không kết luận AI đã được train.

## 3. Phân quyền và nguyên tắc an toàn mới

| Vai trò | Quyền đích |
|---|---|
| Guest | Đăng nhập/đăng ký; duyệt catalog public nếu phù hợp UX (đề xuất) |
| USER | Giỏ, đơn thuốc/đơn mua của mình, rà soát và gửi yêu cầu kiểm tra |
| ADMIN | Quản lý thuốc, danh mục, kho, vận hành đơn, giám sát lỗi, quản trị hệ thống |
| PHARMACIST | Kiểm tra đơn thuốc kê đơn, xác minh ảnh và lựa chọn, phê duyệt/từ chối có lý do |

Prototype hiện ADMIN/PHARMACIST có quyền quản lý gần như nhau; cần tách quyền chuyên môn. Không cho ADMIN mặc nhiên thay dược sĩ, không cho USER tự nâng role. Backend kiểm RBAC và ownership mọi route, UI guard chỉ là lớp bổ sung.

Bổ sung phân loại catalog `OTC`, `RX`, `UNKNOWN` (tên field/enum đề xuất, kiểm schema trước). Nguồn phân loại phải được xác minh bởi người có chuyên môn, không do model suy đoán. UNKNOWN không được checkout như OTC. Thuốc kê đơn ở catalog/cart/manual cũng bị chặn checkout nếu chưa có quy trình kiểm tra hợp lệ; không cho bypass qua giỏ hoặc endpoint trực tiếp.

Đề xuất trạng thái review độc lập `NOT_REQUIRED`, `PENDING_REVIEW`, `APPROVED`, `REJECTED`, `NEEDS_CLARIFICATION`. Lưu reviewer, thời điểm, lý do, phiên bản nội dung được duyệt; thay thuốc/hàm lượng/đơn vị/số lượng phải vô hiệu approval khi cần. Dược sĩ đối chiếu đơn gốc, thuốc, hàm lượng, dạng bào chế, đơn vị và lượng; không tự thay thuốc dựa trên điểm tương đồng. Đơn hỗn hợp RX/OTC: đề xuất chặn toàn bộ checkout cho tới khi phần RX được giải quyết hoặc khách chủ động bỏ phần đó và xác nhận lại. Chỉ hỗ trợ mô phỏng trong đồ án; trước triển khai bán thật phải kiểm chứng quy định Việt Nam hiện hành, phạm vi được phép bán online, điều kiện nhà thuốc, bảo mật và quy trình chuyên môn. Nếu chưa xác minh, không bật giao dịch RX thật.

## 4. Chức năng phải giữ và nâng cấp

Giữ định danh F01–F32 của FRONTEND_REQUIREMENTS.md để trace test. Mức ưu tiên kế thừa P0/P1/P2; nghiệp vụ an toàn mới là P0, không phải tính năng tùy chọn.

| ID | Chức năng | Priority |
|---|---|---|
| F01 | Đăng ký USER, không tự cấp quyền cao | P0 |
| F02 | Đăng nhập email/password | P0 |
| F03 | Khôi phục/gia hạn phiên | P0 |
| F04 | Logout, xóa cache tài khoản | P0 |
| F05 | Xem hồ sơ chỉ đọc | P1 |
| F06 | Duyệt catalog/danh mục/phân trang | P0 |
| F07 | Tìm theo tên/hoạt chất/hãng | P0 |
| F08 | Lọc danh mục/còn hàng, xóa lọc | P1 |
| F09 | Chi tiết thuốc, hàm lượng, giá, đơn vị, kho, phân loại | P0 |
| F10 | Thêm giỏ, cộng dồn, kiểm kho và RX | P0 |
| F11 | Xem giỏ, sửa lượng, tổng tiền | P0 |
| F12 | Xóa dòng giỏ | P0 |
| F13 | Xóa toàn giỏ có xác nhận | P1 |
| F14 | Tạo đơn từ giỏ, chốt giá, chỉ xóa giỏ sau thành công | P0 |
| F15 | Chụp/chọn ảnh đơn in máy, preview, scan | P0 |
| F16 | Rà soát/sửa dữ liệu trích xuất/bỏ dòng | P0 |
| F17 | Chọn ứng viên đúng thuốc, không gợi ý thay thế điều trị | P0 |
| F18 | Người dùng chủ động xác nhận | P0 |
| F19 | Tạo/lưu draft từ đơn thuốc | P0 |
| F20 | Mua tiếp draft | P0 |
| F21 | Thanh toán giả lập, trừ kho đúng một lần | P0 |
| F22 | Danh sách/lọc đơn cá nhân | P0 |
| F23 | Chi tiết đơn, snapshot giá/tên | P0 |
| F24 | Hủy draft/chờ thanh toán, không hủy đơn đã trả | P0 |
| F25 | Lịch sử scan và lỗi | P1 |
| F26 | Xóa đơn thuốc, chỉ sau khi giải quyết lịch sử/retention | P2 |
| F27 | Quản lý danh sách đơn mua | P1 |
| F28 | Đổi trạng thái vận hành hợp lệ | P1 |
| F29 | Giám sát scan, lỗi/engine | P1 |
| F30 | CRUD thuốc, ngừng bán | P1 |
| F31 | CRUD danh mục | P1 |
| F32 | Quản lý tồn tuyệt đối | P1 |
| N01 | Phân loại RX/OTC/UNKNOWN, gate backend cả hai luồng mua | P0 |
| N02 | Workspace dược sĩ, review và audit | P0 |
| N03 | Phạm vi ảnh in máy, warnings, trường nullable, nguồn OCR | P0 |
| N04 | Chống trùng draft/payment, ownership, atomic confirm, kiểm giá/kho | P0 |
| N05 | Dataset, train, đánh giá thật và tích hợp model | P0 AI |

Không tạo UI sửa profile/đổi mật khẩu khi API chưa có. Không thêm nút vô tác dụng. F17 thay đổi có chủ đích so với văn bản cũ: chỉ đối chiếu ứng viên cùng danh tính thuốc; sản phẩm khác hàm lượng/dạng bào chế không phải lựa chọn thay thế tự động.

## 5. Luồng nghiệp vụ và trạng thái

### A. Mua thủ công
Catalog → search/filter → detail → chọn lượng → cart → kiểm quyền, phân loại và kho → nếu RX/UNKNOWN chưa giải quyết thì chặn hoặc gửi quy trình xác minh → tạo đơn với giá backend → PENDING_PAYMENT → payment giả lập → PAID → PROCESSING → COMPLETED. Nếu cần liên kết đơn thuốc cho giỏ RX, triển khai sau audit; trong lúc chưa có liên kết an toàn, chặn mua RX từ giỏ, không tạo bypass.

### B. Quét đơn thuốc in máy
1. S06 hướng dẫn chụp đơn in máy, ảnh rõ, đủ dòng và số lượng; cho camera/gallery/file theo nền tảng.
2. Preview, kiểm ảnh và giới hạn, upload đến Dart Frog; backend lưu theo owner, gọi FastAPI.
3. AI trả các mục thuốc và warnings; backend lưu kết quả gốc, đối chiếu catalog, kiểm stock và unit. Không tự xác nhận.
4. S07 hiển thị ảnh/vùng nguồn khi được phép, từng dòng AI riêng khỏi sản phẩm catalog; sửa transcription có audit, sửa lượng, chọn ứng viên đúng thuốc hoặc bỏ dòng.
5. Người dùng xác nhận rõ ràng. Backend kiểm tất cả dòng thuộc prescription và user, xử lý nguyên khối; lỗi một dòng không ghi dở.
6. Tạo đơn `DRAFT` một lần cho nội dung xác nhận; draft lưu DB, không đụng giỏ thủ công, không trừ kho. RX/UNKNOWN cần review độc lập trước checkout; lưu draft không đồng nghĩa đủ điều kiện bán.
7. `Lưu vào đơn hàng của tôi` → S09; `Mua ngay` → S10, nếu cần review thì hiện đang chờ, không mở pay.
8. Khi checkout, kiểm approval, giá, kho, sản phẩm active, unit và lượng. Nếu thay đổi, báo rõ và yêu cầu xác nhận lại, không âm thầm giảm/bỏ dòng. Chỉ sau đủ điều kiện chuyển PENDING_PAYMENT.
9. Pay giả lập, transactional stock deduction, idempotent/guard status. Timeout phải fetch trạng thái trước retry. Không thu tiền thật.

### Trạng thái
- Prescription baseline: `UPLOADED → PROCESSING → PROCESSED → CONFIRMED`, hoặc `FAILED`. PROCESSED không phải đã xác nhận.
- Items baseline: `MATCHED`, `PARTIAL_MATCH`, `NOT_FOUND`, `CONFIRMED`, `REJECTED`. Lưu match status riêng nếu cần giữ bằng chứng sau confirm. Không trộn review chuyên môn với match status.
- Order: `DRAFT → PENDING_PAYMENT → PAID → PROCESSING → COMPLETED`; `CANCELLED` chỉ trước PAID. Review status độc lập; không tự đổi PAID bằng route quản lý.
- Không tạo đơn rỗng. Confirm, create draft, checkout và pay là bước riêng, có thể resume. Chống duplicate bằng unique constraint/idempotency và transaction phù hợp.
- Scan failure/timeout: giữ lịch sử, cho thử lại có kiểm tra kết quả đã lưu; không fake progress hoặc fake success.

## 6. Đặc tả AI pipeline (MVP in máy)

### 6.1 Input/Output

Hỗ trợ đơn in máy tiếng Việt/Anh, danh sách/bảng, một hoặc nhiều dòng chữ cho mỗi mục thuốc, ảnh scan/điện thoại. JPG/JPEG/PNG là tập định dạng ưu tiên đã thảo luận; prototype hỗ trợ thêm WEBP/BMP, có thể giữ nếu được kiểm thử an toàn. Giới hạn hiện tại 8 MiB, kiểm magic bytes, kích thước pixel/decompression bomb, ảnh rỗng/hỏng, orientation. Không PDF/HEIC. Không hứa nhận diện mọi layout. Ảnh viết tay/không phải đơn thuốc/không rõ phải cảnh báo hoặc từ chối khi phát hiện; nếu chưa có classifier đáng tin, nêu giới hạn, không tuyên bố phát hiện viết tay tuyệt đối.

### 6.2 Pipeline chính

```mermaid
flowchart TD
  I[Ảnh đơn thuốc in máy] --> V[Validate image and scope]
  V --> P[EXIF orientation, deskew, quality check]
  P --> Y[YOLOv8n detect medicine_row]
  Y --> C[Crop from original high resolution image]
  C --> L[Detect or segment text lines and reading order]
  L --> O[VietOCR pretrained per text line]
  O --> R[Group lines per medication and parse fields]
  R --> Q[Validation and uncertainty warnings]
  Q --> J[Structured JSON to Dart Frog]
  J --> M[Catalog matching and human review]
```

- Preprocess bằng Pillow/OpenCV; giữ tỷ lệ, dùng deskew/contrast có điều kiện; giữ ảnh gốc, ánh xạ bbox về ảnh gốc. Không làm mất chữ nhỏ do resize hoặc filter quá mạnh.
- YOLOv8n fine-tune từ `yolov8n.pt`, một class `medicine_row`. Một bbox là **một mục thuốc hoàn chỉnh**, không phải một text line; bao gồm tên, hàm lượng, cột số lượng và hướng dẫn thuộc mục đó nếu có. Không bao gồm header/chẩn đoán/thuốc khác. Xử lý reading order và bảng nhiều cột. Đánh giá layout khó trước khi quyết định thêm class.
- Crop ở độ phân giải gốc; VietOCR dùng recognition theo dòng chữ, không giả định đọc được block nhiều dòng. Dùng line segmentation hoặc text detector phù hợp; lưu liên kết row/line/bbox; nhóm các text line theo mục thuốc và vị trí cột.
- VietOCR pretrained trước; đo hiệu năng trên chữ in tiếng Việt/Anh, thuốc dài, ký tự số và dấu. Fine-tune chỉ khi lỗi đã được đo và có dataset text-line đủ tốt. Không train OCR ngay từ đầu nếu pretrained đạt yêu cầu.
- Parser deterministic, có test. Phân biệt tên, strength/hàm lượng, dạng bào chế nếu ghi rõ, quantity cấp phát, unit. Ưu tiên `SL`, `Số lượng`, cột có header rõ; không nhầm `500mg`, `2 lần/ngày`, `1 viên/lần` thành lượng cấp. Không nhân liều × ngày để đoán quantity. Không tự quy đổi viên/hộp/vỉ. Không sửa OCR thành tên thuốc gần đúng mà mất dữ liệu gốc.
- Nếu thiếu hoặc mơ hồ, trả null + warning; không mặc định 1, không tự bịa. Dòng lỗi không được lặng lẽ loại khỏi kết quả. Cảnh báo ảnh mờ, detection thấp, OCR lỗi, số lượng mơ hồ, unit không rõ, không khớp catalog. Confidence detection/OCR/match phải tách biệt, không giả định là xác suất đúng toàn bộ.

### 6.3 Contract AI đề xuất (version hóa, tương thích baseline name/quantity)

```json
{
  "schema_version": "2.0",
  "engine": {"detector": "yolov8n", "ocr": "vietocr", "mode": "model"},
  "status": "review_required",
  "medicines": [
    {
      "row_id": "row_001",
      "raw_text": "Paracetamol 500mg | SL: 10 viên",
      "name": "Paracetamol",
      "strength": "500mg",
      "quantity": 10,
      "unit": "viên",
      "dosage_form": null,
      "bbox": [100, 200, 900, 280],
      "detection_confidence": 0.92,
      "ocr_confidence": null,
      "warnings": []
    }
  ],
  "warnings": []
}
```

Ví dụ giả lập contract, không phải output model thực hoặc chỉ định thuốc. Bbox trên ảnh gốc theo xyxy pixel; validate và document. OCR confidence nullable nếu engine không cung cấp đáng tin. `status` AI nội bộ khác enum prescription DB. Khi không có quantity: null + `QUANTITY_UNCERTAIN`; UI yêu cầu đối chiếu. Không đưa giá, stock, medicine_id hoặc quyết định bán vào AI response. Backend là nơi mapping và lưu DB. Kiểm contract cũ trước khi triển khai adapter/migration đồng bộ.

### 6.4 Baseline và fallback

- Baseline A: OCR toàn trang có text detection + recognition + parser, có giữ tọa độ; không đưa cả trang nhiều dòng thẳng vào VietOCR như một dòng.
- Baseline B: YOLOv8 + line segmentation + VietOCR + parser; pipeline chính để thử nghiệm.
- So sánh cùng tập test độc lập và điều kiện ảnh, không chọn chỉ dựa trên mAP. Fallback EasyOCR hoặc engine sẵn có chỉ khi được cấu hình; báo engine và mode rõ ràng. Mock chỉ dev/test có label rõ; thiếu OCR thật phải báo not ready, không trả thuốc bịa. Health phân biệt service liveness, detector_ready, ocr_ready, model/fallback/mock mode.

## 7. Dataset và huấn luyện

### 7.1 Kế hoạch dữ liệu (đề xuất đã thảo luận)

1. Audit `app.synthetic`, chạy thử 5–20 ảnh, overlay bbox và xem crop/label.
2. Khảo sát layout đơn in máy được phép sử dụng, chốt annotation guideline, tạo 100–200 ảnh pilot, rà bằng mắt trước khi mở rộng.
3. Synthetic mục tiêu ban đầu: 2.000 train + 300 validation + 300 test; không coi số này là tối ưu. Layout tỷ lệ khởi điểm 35% một dòng, 30% nhiều dòng, 25% bảng, 10% khác. Điều chỉnh sau pilot. Có cả ảnh không chứa mục thuốc/ảnh xấu để test false positives, từ chối và failure; nhãn đúng theo phạm vi.
4. Thu thập ảnh thật được phép, loại bỏ thông tin nhận dạng (tên, địa chỉ, mã bệnh nhân, QR/barcode, metadata...); mục tiêu đề xuất 100–200 ảnh test thật độc lập. Không scrape/commit đơn bệnh nhân nhạy cảm. Nếu có fine-tune ảnh thật, dùng tập riêng, không đụng test cuối.
5. Tên/strength/unit lấy từ dữ liệu catalog hoặc nguồn được phép; không tạo đơn mang tính chỉ định lâm sàng thật. Header/footer giả, bệnh nhân giả. Giữ các mẫu số lượng/đơn vị rõ và mơ hồ có ground truth thích hợp.

### 7.2 Generator và annotation

Pillow/OpenCV, font Unicode tiếng Việt; layout templates, font/size, margin, line wrap, header cột, dấu phân cách, số thứ tự, số thuốc mỗi trang, khoảng trắng, góc nghiêng, perspective, độ sáng, shadow, blur, JPEG noise. Biến đổi hình phải biến đổi bbox tương ứng; clip và loại mẫu hỏng đúng quy tắc. Không để augmentation phá nghĩa ground truth.

Mỗi prescription có ID, template family, original group, split, seed và version. Một bbox YOLO class 0 `medicine_row` bao toàn mục, bao cả dòng tiếp theo/cột quantity đúng mục. Text-line bbox và transcription dùng cho OCR, structured ground truth theo từng row. Không dùng bbox toàn mục nhiều dòng như sample OCR một dòng.

```text
prescription_dataset/
  images/{train,val,test}/
  labels/{train,val,test}/
  ocr/crops/{train,val,test}/
  ocr/ground_truth.jsonl
  annotations/prescriptions.jsonl
  manifests/splits.jsonl
  data.yaml
```

YOLO label: `0 cx cy w h` normalized [0,1]. OCR JSONL: split, prescription_id, row_id, line_id, crop path, bbox, text. Structured JSONL: row_id, name, strength, quantity, unit, raw_text, optional form, warnings. Split theo nhóm template/đơn gốc trước augmentation; các biến thể cùng nguồn không được rơi vào split khác nhau. Dùng template family holdout để đánh giá generalization; báo riêng layout quen và layout mới nếu có. Kiểm duplicate/hash, bbox hợp lệ, ảnh/nhãn đồng bộ, text dấu tiếng Việt, seed tái lập.

### 7.3 Training

- Kiểm môi trường Python, torch/CUDA, ultralytics, VietOCR và GPU thực; dùng venv riêng. Google Colab GPU là lựa chọn nếu máy không đủ, không giả định có GPU.
- Audit CLI `python -m app.synthetic --count 200 --out data/synthetic` từ README trước khi thêm tham số split/seed. Không ghi đè dataset cũ.
- Khởi điểm đề xuất YOLOv8n, imgsz=640, epochs=50, batch=16 nếu đủ VRAM, patience=10; README cũ ví dụ 100 epochs, đây không phải yêu cầu cố định. So sánh imgsz lớn hơn khi chữ nhỏ, batch theo VRAM. Lưu config, seed, versions, best.pt, log, plots; test chỉ sau chọn checkpoint bằng validation.
- Model path tham chiếu `ai_service/models/yolov8n_medicine.pt`, `models/vietocr/{config.yml,weights.pth}`; xác minh config thực, tải weights từ nguồn hợp lệ, không commit file lớn/ảnh thật vào Git mặc định.
- OCR pretrained chạy benchmark trước; fine-tune chỉ nếu cần, sử dụng text-line samples và split độc lập.

### 7.4 Đánh giá

| Thành phần | Metrics / test |
|---|---|
| Detection | Precision, Recall, mAP50, mAP50-95, miss/merge/split row |
| OCR | CER, WER, exact name/strength/quantity transcription |
| Parser | Exact field accuracy, precision/recall/F1 từng trường, null/warning khi mơ hồ |
| Matching | Top-1/top-k đúng catalog, sai hàm lượng/dạng/unit, false match |
| End-to-end | Exact item accuracy (tên + strength + quantity + unit), item recall, tỷ lệ đơn đúng toàn bộ |
| Runtime | Latency p50/p95, failure rate, engine/mode, máy chạy |

Đánh giá parser trên ground truth text và text OCR thực riêng biệt. Test detection crop chuẩn và crop dự đoán. Báo synthetic và real riêng; so sánh baseline A/B trên cùng test. Không đặt hoặc công bố độ chính xác như kết quả thật trước khi đo. Nếu không có ảnh thật, ghi rõ chưa đánh giá thực tế, không nghiệm thu khả năng triển khai thực tế. Phân tích lỗi, đặc biệt sai số lượng/strength; các lỗi nguy hiểm phải được flag/kiểm tra thủ công.

## 8. Backend, matching và database

- Giữ `/api/v1` và route đang dùng; đối chiếu tên/method/payload thực trước khi sửa. README mô tả `POST /prescriptions/{id}/confirm`, `POST /prescriptions/{id}/create-order`, `POST /orders/{id}/pay`, FastAPI `/ai/prescription/scan`, `/health`. Không suy diễn các route còn lại; lập API inventory và cập nhật OpenAPI/tài liệu contract.
- Catalog matching chạy ở Dart Frog. Normalize Unicode/case/spacing, token, strength/unit nhưng giữ nguyên raw text; truy vấn candidate bằng tên/hoạt chất/hãng, tính similarity. README ghi score trọng số hoạt chất 0.35, tên 0.30, trường gọi là “liều dùng” 0.20, hãng 0.15; kiểm `medicine_matcher.dart` để xác định ý nghĩa thật. Không dùng hướng dẫn liều như bằng chứng tương đương thuốc. Strength/form/unit là điều kiện đối chiếu, không chỉ điểm mềm.
- Ngưỡng thử nghiệm: >=0.90 MATCHED; [0.70,0.90) PARTIAL_MATCH; <0.70 NOT_FOUND. High score chỉ là ứng viên khớp, không tự phê duyệt. Nếu sai strength/dạng/unit hoặc thiếu dữ liệu quan trọng, buộc review, không auto-select. Không gợi ý thuốc thay thế khi NOT_FOUND; cho tìm đúng thuốc hoặc bỏ dòng.
- Kiểm schema thực: users, roles, medicine_categories, medicines, inventory, prescriptions, prescription_items, carts, cart_items, orders, order_items, payments, refresh_tokens. Bổ sung migration cần thiết cho prescription classification, raw OCR/field nullable/bbox/engine/warnings, selected product và confirmed fields, review/audit/version, idempotency và liên kết nguồn. Tên bảng/cột cụ thể sau audit; không bắt buộc thêm bảng nếu thiết kế hiện tại hỗ trợ an toàn.
- Lưu snapshot tên, giá, lượng, đơn vị và thông tin cần thiết khi chốt đơn. Giá tiền decimal/integer nhất quán, không tin giá do client gửi. Đơn đã thanh toán giữ lịch sử ngay cả khi thuốc ngừng bán.
- Checkout và pay kiểm quyền, owner, trạng thái, stock, approval, active và giá theo chính sách đã document. Stock deduction trong transaction với điều kiện `quantity >= requested`, rollback toàn bộ nếu thất bại; xử lý concurrent pay và retry không trừ hai lần. Không cho admin set PAID thay payment. Xác nhận các dòng cùng transaction; unique/idempotency draft và pay; kiểm IDOR cross-account.
- Không âm thầm thay đổi số lượng khi kho thay đổi; trả lỗi chi tiết và cho sửa/xác nhận lại. Fix pagination totals, không lấy page count làm tổng. Soft delete thuốc mặc định; không bật hard delete nếu phá lịch sử. P2 xóa prescription chỉ sau khi có retention policy và bảo toàn nguồn đơn mua.
- Ảnh đơn thuốc là dữ liệu nhạy cảm: private storage, owner/pharmacist authorized retrieval (signed URL thời hạn ngắn hoặc authenticated endpoint), không public URL, không log ảnh/raw text nhạy cảm; giới hạn upload, rate limit, retention/xóa, TLS khi deploy. Không dùng local path làm URL Flutter. Không đưa secret vào frontend. AI service chỉ backend gọi được; timeout, lỗi có mã rõ, tránh trả stack trace. Nếu xử lý đồng bộ hiện tại đủ demo thì giữ; queue/worker/polling là nâng cấp có điều kiện, không fake tiến độ.

## 9. Thiết kế lại Flutter UI/UX

### 9.1 Định hướng thiết kế (đề xuất, không phải Figma đã duyệt)

Tạo giao diện nhà thuốc hiện đại, sạch, đáng tin cậy, không sao chép prototype. Ưu tiên tiếng Việt, dễ đọc trên điện thoại, desktop không chỉ kéo giãn mobile. Gợi ý màu primary teal/xanh y tế `#087F72`, nền `#F5F8FA`, chữ `#172B35`, surface trắng; cảnh báo amber, lỗi đỏ, thành công xanh; kiểm tương phản WCAG, status có chữ/icon không chỉ màu. Material 3, theme tokens, typography hỗ trợ dấu Việt, spacing 4/8/12/16/24/32, radius 12–16, component nhất quán. Đây là creative default; Codex có thể chọn palette tốt hơn và ghi lý do, không tuyên bố đã được chủ dự án duyệt.

Mobile: bottom navigation Thuốc / Quét đơn / Giỏ / Đơn hàng / Tài khoản; nút quét dễ thấy, badge giỏ thật. Web: header/sidebar hoặc navigation rail, content width hợp lý, catalog grid responsive, trang review hai panel ảnh–kết quả khi đủ rộng, admin table/filter; màn nhỏ chuyển card/stack. Breakpoints đề xuất 600 và 1024, test 360/390/768/1024/1440px, không overflow. Không tạo quảng cáo/yêu cầu thuốc không phù hợp; không thiết kế AI như bác sĩ.

Component dùng chung: AppShell, search bar/filter chips, medicine card, quantity stepper, status chip, image fallback, loading/skeleton, empty/error/retry, form field, confirm dialog, order summary, prescription row review, RX warning, responsive table. Accessibility: keyboard/tab/focus cho web, semantic labels, touch target ~48dp, text scaling, không phụ thuộc hover. Animation nhẹ, không cản thao tác.

### 9.2 Screen map — giữ S01–S15, thêm S16 cho dược sĩ

| ID | Màn hình | Thiết kế và hành vi bắt buộc |
|---|---|---|
| S01 | Login/session | Brand, email/password hiện ẩn, validation, loading, retry, register link; không điền credential demo |
| S02 | Register | Tên/email/password/confirm, phone/address tùy chọn, lỗi từng trường, auto login sau thành công |
| S03 | Home/catalog | Hero nhỏ giới thiệu quét đơn in máy, search, danh mục/filter còn hàng, grid/list thuốc, giá/unit/stock/RX, pagination, quick add khi được phép |
| S04 | Medicine detail | Ảnh/fallback, tên/hoạt chất/hãng/strength/unit/mô tả, phân loại, stock, quantity, CTA phù hợp quyền mua |
| S05 | Cart | Từng dòng, quantity/remove/clear, địa chỉ tùy chọn, tổng, RX gate, lỗi kho/giá, CTA tạo đơn |
| S06 | Scan prescription | Chỉ dẫn rõ chỉ đơn in máy, chọn camera/file, preview/đổi ảnh, upload, chờ thực, retry hoặc mua thủ công, lịch sử |
| S07 | AI review | Ảnh nguồn nếu authorized, từng mục raw text/bbox/name/strength/quantity/unit, dữ liệu catalog riêng, match status, warnings, sửa/chọn/bỏ; xác nhận rõ, lưu draft/mua ngay, trạng thái dược sĩ |
| S08 | Scan history | ID/ngày/status/engine/lỗi, refresh, mở lại, scan mới; delete P2 |
| S09 | My orders | Tabs nháp/chờ kiểm tra/chờ thanh toán/đã trả/xử lý/hoàn tất/hủy (map review + order status), mã/nguồn/ngày/tổng, mua tiếp |
| S10 | Order detail & pay | Snapshot dòng/giá/lượng, địa chỉ, review status, tổng thật, mua tiếp/pay giả lập/cancel theo quyền; không nhập thẻ |
| S11 | Profile | Thông tin chỉ đọc, role, liên kết history/orders/workspace, logout, fallback dữ liệu thiếu |
| S12 | Admin orders | Table/cards, lọc trạng thái, detail, PAID→PROCESSING→COMPLETED; không pay thay |
| S13 | Scan monitoring | Filter/status/lỗi/engine, xem dữ liệu được phép, không sửa kết quả cá nhân tùy tiện |
| S14 | Medicine & stock admin | CRUD, URL ảnh preview (không giả có upload), classification RX/OTC/UNKNOWN, category, stock tuyệt đối, soft delete |
| S15 | Category admin | CRUD, count đúng phạm vi, chặn xóa nếu còn thuốc, refresh |
| S16 | Pharmacist review (mới) | Queue, ảnh gốc authorized, lựa chọn/strength/form/unit/quantity, đối chiếu từng mục, approve/reject/clarify có lý do, audit; chỉ role có quyền |

S06/S07 là điểm khác biệt của đề tài, cần đầu tư UX. Hiển thị “AI đọc được” và “Sản phẩm đối chiếu” tách rõ; không dùng từ “AI kê đơn”. Ví dụ nhãn `Cần kiểm tra số lượng`, `Chưa tìm thấy đúng thuốc`, `Chờ dược sĩ xác minh`, `Thanh toán giả lập`. Tạm tính khác tổng cuối. Không hiển thị match score như accuracy y tế. Dòng bỏ không nằm trong order. Dữ liệu thiếu hiện “Chưa xác định”, không hiện null/0 giả.

### 9.3 UI state, validation và tích hợp

- Mọi màn gọi API có loading/loaded/empty/error/retry, phân biệt 401/403/404/timeout/validation/out-of-stock. Không biến lỗi mạng thành empty list. Submit disabled khi busy; giữ dữ liệu form không nhạy cảm. Reload state từ server sau timeout create/pay/confirm, không tự gửi lại vô hạn.
- Login email max160/password không trim; register tên 2–120, password 8–128 và confirm UI; phone/address tùy chọn theo API. Qty integer 1–999 theo baseline, không vượt kho, không tự đổi đơn vị. Image max 8 MiB. Medicine name 2–200, price >=0, stock integer >=0, category name 2–120; các giới hạn khác xem mục 8 FRONTEND_REQUIREMENTS và source validator. Không thêm field bắt buộc giả nếu API chưa hỗ trợ.
- Provider/session refresh đồng bộ, ngăn request loop; lưu token phù hợp từng nền tảng, logout xóa state user cũ. Không lộ token trong URL/log. API_BASE_URL từ config/dart-define. Web picker bytes, không phụ thuộc dart:io; Android camera permission; hỗ trợ lỗi quyền/chọn ảnh, browser CORS đúng origin. Deep link và route guard theo ID/role. Giữ filter khi back.
- Sửa UI thật nối API, không hardcode thuốc/đơn/stock/counters. Nếu mock cần dùng trong widget test hoặc chế độ dev ghi rõ. Test responsive, screenshot các màn chính với dữ liệu demo hợp lệ, không chứa thông tin bệnh nhân thật.

## 10. Roadmap thực hiện — làm theo thứ tự

| Phase | Công việc | Gate hoàn thành |
|---|---|---|
| 0 | Audit repo, tài liệu, driver/schema/routes, UI, AI readiness, test baseline | Báo cáo source và danh sách blocker, file thực tế, plan theo diff |
| 1 | Ổn định auth/cart/orders/payment, fix lỗi thực nếu tái hiện, ownership/transaction/idempotency | Smoke + test concurrency/duplicate/cross-account pass trên DB test |
| 2 | Migration/contract mới, RX gate, pharmacist review, pipeline mock/stub có nhãn dev, scan→confirm→draft→review→checkout | End-to-end nghiệp vụ đúng cả hai đường mua, không bypass |
| 3 | Redesign Flutter design system, app shell, auth/catalog/cart/order, scan/review/history, admin/pharmacist | S01–S16 theo quyền, API thật, responsive và state đầy đủ |
| 4 | Audit generator, annotation guideline, pilot dataset, baseline OCR | Overlay đúng, dữ liệu/nhãn hợp lệ, split và baseline report |
| 5 | Sinh dataset chính, fine-tune YOLOv8n, VietOCR benchmark, parser improvements | Checkpoint/log/metrics thật hoặc blocker rõ; không bịa số liệu |
| 6 | FastAPI model integration, contract/backward compatibility, E2E ảnh in máy | Model mode thật, warnings, failure cases, UI/backend tương thích |
| 7 | QA, security, docs, demo rehearsal, handoff | Tests/builds đã chạy có kết quả; README mới, demo steps và giới hạn |

Phase 3 có thể phát triển song song thiết kế component với Phase 1–2, nhưng không nghiệm thu màn checkout/AI trước khi nghiệp vụ backend đúng. Không trì hoãn sửa lỗi cốt lõi để chỉ polish giao diện. Không buộc train model trước khi hoàn thiện hệ thống demo bằng stub. Không chạy toàn bộ roadmap mù quáng nếu audit phát hiện thay đổi cần quyết định của chủ dự án.

## 11. Acceptance tests tối thiểu

| ID | Kịch bản | Kết quả mong đợi |
|---|---|---|
| T01 | Register/login/refresh/logout, USER truy cập admin | Phiên đúng; 403; logout không rò cache |
| T02 | Search/filter/pagination/detail, thuốc ngừng/hết kho | Dữ liệu thật; không thêm vượt kho |
| T03 | Cart create order OTC, giá đổi hoặc kho thiếu | Giá chốt từ backend; báo thay đổi; không mất giỏ khi lỗi |
| T04 | Pay thành công, double pay, concurrent stock | Trừ đúng một lần; không oversell, rollback lỗi |
| T05 | Scan ảnh in máy một dòng/nhiều dòng/bảng | Row đúng; field/warning đúng; không claim kết quả chưa đo |
| T06 | `500mg`, `2 lần/ngày`, thiếu SL, sai OCR/unit | Không suy luận lượng; null/cảnh báo; không tự quy đổi |
| T07 | Ảnh hỏng/quá lớn/mờ/viết tay/không phải đơn | Từ chối hoặc cảnh báo phạm vi thích hợp; không fake success |
| T08 | Model thiếu/AI timeout | Health/engine đúng; lỗi rõ, resume/retry an toàn |
| T09 | Match sai strength/form/không tìm thấy | Không tự thay thuốc; bắt review hoặc bỏ |
| T10 | Confirm của user khác, dòng sai owner, partial failure | 403/404 phù hợp, không ghi dở hoặc lộ dữ liệu |
| T11 | Confirm + draft retry, lưu draft rồi login lại | Một draft đúng nội dung, lưu DB, không sửa giỏ |
| T12 | Checkout RX/UNKNOWN qua UI và gọi API trực tiếp | Chặn nếu chưa đủ điều kiện; approval không bị bypass |
| T13 | Pharmacist approve/reject/clarify, sửa sau approve | Audit đúng; invalidate approval khi đổi nội dung; không pay khi chưa hợp lệ |
| T14 | Cancel draft/pending, cancel PAID | Chỉ cho phép trước trả; không tạo hoàn tiền giả |
| T15 | Admin CRUD/category/stock, quyền pharmacist | Quyền đúng, không xóa phá lịch sử, dữ liệu refresh |
| T16 | Web/mobile upload, 360–1440px, keyboard, lỗi ảnh | Không overflow, quyền/bytes đúng, fallback/loading/error |
| T17 | Privacy: ảnh đơn của user khác, public URL/log | Không truy cập trái quyền, không lộ dữ liệu nhạy cảm |
| T18 | Dataset bbox/split/metrics | Không leak nhóm, report synthetic/real tách biệt |

Lệnh tham chiếu (kiểm dependency và môi trường trước): `./scripts/dev.sh status`, `./scripts/smoke_test.sh`, `./scripts/repro_orders.sh`, `cd backend && dart test`, `cd ai_service && python3 -m pytest tests/ -v`, `cd app && flutter analyze && flutter test`, `flutter build web`, `flutter build apk` nếu Android SDK sẵn. `./scripts/load_test.sh 20` chỉ chạy trên môi trường test phù hợp. **`db/setup.sh` mặc định xóa/tạo lại DB**, không chạy vào DB hiện hữu nếu chưa được phép. `KEEP_DATA=1` cũng không thay thế migration/backup.

## 12. Deliverables và cách báo cáo cho chủ dự án

Tạo/cập nhật các file sau trong repo (tên có thể thích nghi với cấu trúc docs hiện có):
- `docs/AUDIT_REPORT.md`: hiện trạng verified, driver/schema/API, screens, AI readiness, test baseline, gap/risks.
- `docs/IMPLEMENTATION_PLAN.md`: phase/task, dependencies, acceptance criteria, file dự kiến và trạng thái.
- `docs/AI_PIPELINE.md`, `docs/DATASET_GUIDELINES.md`, `docs/AI_EVALUATION.md`: pipeline, annotation, reproducibility, kết quả thật, lỗi/giới hạn.
- `docs/API_CONTRACT.md`, migration và test: contract/version, auth/RBAC, states, errors, idempotency.
- `docs/UI_DESIGN.md`: theme tokens, screen map, responsive, component, screenshot khi có môi trường render.
- `README.md`, `FRONTEND_REQUIREMENTS.md`: đồng bộ sau khi thay đổi được kiểm thử; không giữ nguyên văn những quy tắc cũ mâu thuẫn (đơn thuốc mọi loại, tự gợi ý thay thế, quyền dược sĩ, giảm lượng ngầm).
- `docs/HANDOVER.md`: phase đã hoàn thành/chưa, branch/status, file thay đổi, commands, test PASS/FAIL/NOT RUN, blocker, việc tiếp theo cụ thể, quyết định còn chờ; không chứa secret. Cập nhật cuối mỗi phase và trước khi gần hết token để người khác tiếp quản.

### Lệnh giao việc đầu tiên cho Codex

> Đọc toàn bộ AI_PHARMACY_CODEX_MASTER_SPEC.md, README.md và FRONTEND_REQUIREMENTS.md, sau đó audit repository hiện tại. Đây là prototype OpenCode, không cần giữ UI cũ. Giữ Flutter/Dart Frog/MySQL/FastAPI; cập nhật MVP chỉ nhận diện đơn thuốc in máy và quy trình RX/dược sĩ. Bắt đầu Phase 0: kiểm chứng source, driver DB, schema, routes, test, OCR readiness và UI; tạo AUDIT_REPORT.md + IMPLEMENTATION_PLAN.md. Đừng tự reset database, đổi stack, commit/push/deploy hoặc báo test/model thành công khi chưa chạy. Sau audit, triển khai Phase 1 theo plan trên môi trường test; dừng trước thao tác phá dữ liệu hoặc quyết định lớn chưa được duyệt. Cập nhật HANDOVER.md khi hoàn thành từng phase hoặc gần hết token. Ưu tiên hệ thống thật hoạt động, không mock UI hay bịa kết quả AI.

## 13. Những quyết định còn cần xác nhận trong quá trình phát triển

- Palette/branding cuối cùng và có Figma mới hay không: thiết kế mặc định trong mục 9 chưa được duyệt.
- Phạm vi phát hành iOS/Linux, hosting/API public, lưu ảnh/retention cụ thể: chưa chốt.
- Nguồn phân loại thuốc, quy trình pháp lý thực tế, quyền review dược sĩ chi tiết: cần chuyên môn và xác minh trước dùng thực tế; demo không thu tiền thật.
- Dataset thực, GPU, mức metric chấp nhận và lựa chọn cuối giữa OCR toàn trang và pipeline YOLO: phụ thuộc thử nghiệm.
- Không có source repository đầy đủ trong tài liệu đầu vào lần này; trạng thái OpenCode chỉ là báo cáo README/FRONTEND_REQUIREMENTS, chưa được tác giả master spec chạy xác minh. Codex phải audit trước khi sửa.
