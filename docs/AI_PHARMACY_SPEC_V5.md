# AI PHARMACY — PHASE 3 REDESIGN & BUSINESS LOGIC UPDATE V5.0

## 1. BỐI CẢNH

Tiếp tục thực hiện project AI Pharmacy hiện tại.

Tên đề tài:

Xây dựng hệ thống bán thuốc đa nền tảng tích hợp trí tuệ nhân tạo nhận diện đơn thuốc.

Project đã trải qua Phase 0, Phase 1, Phase 2 và một phần Phase 3.

Tôi đã thiết kế lại toàn bộ giao diện bằng Google Stitch và chuyển sang Figma.

Bộ thiết kế mới sẽ thay thế định hướng giao diện cũ.

FIGMA DESIGN URL:

https://www.figma.com/design/qsQTOyclXJ2RJIcHL0U5Sg/Untitled?node-id=0-1

Đồng thời, tôi quyết định thay đổi một phần nghiệp vụ của hệ thống: loại bỏ giao diện và quy trình phê duyệt dành riêng cho dược sĩ, bổ sung kiểm tra điều kiện mua thuốc và giới hạn số lượng mua theo thời gian.

Specification V5.0 trong prompt này được ưu tiên hơn các yêu cầu cũ nếu có xung đột.

## 2. KIỂM TRA KẾT NỐI FIGMA MCP

Trước khi sửa source:

- Kiểm tra Figma Plugin và Figma MCP hiện tại.
- Kiểm tra quyền truy cập file Figma được cung cấp.
- Sử dụng các công cụ Figma MCP phù hợp để đọc metadata, frame, design context, screenshot, component và assets.
- Đọc toàn bộ các page chứa thiết kế.
- Kiểm tra Desktop và Mobile variants.
- Xác định danh sách frame thực tế.
- Không sử dụng file Figma cũ nếu không phải file được cung cấp trong prompt này.
- Không chỉnh sửa file Figma gốc nếu chưa được yêu cầu.

Nếu Figma MCP chưa được kết nối, chủ động kiểm tra và cấu hình trong phạm vi quyền hiện có.

Chỉ yêu cầu tôi can thiệp khi cần đăng nhập hoặc cấp quyền.

Không giả vờ đã đọc Figma nếu công cụ không truy cập được.

## 3. ĐỌC TOÀN BỘ NGỮ CẢNH PROJECT

Trước khi triển khai, đọc các tài liệu hiện có, bao gồm nếu tồn tại:

- AI_PHARMACY_CODEX_MASTER_SPEC.md.
- README.md.
- FRONTEND_REQUIREMENTS.md.
- docs/AUDIT_REPORT.md.
- docs/IMPLEMENTATION_PLAN.md.
- docs/HANDOVER.md.
- docs/PHASE1_DB_INCIDENT_REPORT.md.
- docs/PHASE2_ACCEPTANCE_REPORT.md.
- docs/PHASE3_PROGRESS.md.
- Các tài liệu API contract.
- Các migration database.
- Các tài liệu liên quan đến AI Service.

Kiểm tra source thực tế trong:

- app/
- backend/
- ai_service/
- db/
- scripts/
- docs/

Kiểm tra:

- Kiến trúc hiện tại.
- Git status.
- Branch hiện tại.
- Những thay đổi chưa commit.
- Frontend routes.
- Providers và services.
- API endpoints.
- Authentication và authorization.
- Database schema.
- Medicine classification.
- Cart workflow.
- Order workflow.
- Prescription workflow.
- Payment workflow.
- Pharmacist approval workflow.
- Existing tests.

Không thực hiện lại các phase đã hoàn thành nếu không cần thiết.

Không ghi đè hoặc làm mất các thay đổi hiện có.

## 4. NGUYÊN TẮC SỬ DỤNG FIGMA

Figma là nguồn chuẩn về thiết kế giao diện, nhưng không phải nguồn chuẩn tuyệt đối về logic nghiệp vụ.

Tôi không yêu cầu sao chép Figma một cách máy móc 100%.

Tôi muốn giao diện Flutter giống Figma nhất có thể về:

- Phong cách thiết kế.
- Màu sắc.
- Typography.
- Header.
- Sidebar.
- Bottom navigation.
- Product cards.
- Buttons.
- Inputs.
- Icons.
- Spacing.
- Border radius.
- Hình ảnh.
- Visual hierarchy.
- Bố cục tổng thể.

Tuy nhiên, Codex phải chủ động kiểm tra tính hợp lý của từng màn hình và luồng thao tác.

Google Stitch có thể tạo ra những màn hình riêng lẻ không hoàn toàn đồng nhất hoặc chứa các nút, thông tin và luồng không đúng nghiệp vụ thực tế.

Không được triển khai một chức năng chỉ vì nó xuất hiện trong Figma.

Nếu phát hiện Figma có điểm không hợp lý:

- Kiểm tra source code.
- Kiểm tra API contract.
- Kiểm tra nghiệp vụ V5.0.
- Kiểm tra màn hình trước và sau.
- Điều chỉnh giao diện và hành vi cho hợp lý.
- Giữ tối đa phong cách thiết kế gốc.
- Ghi lại lý do điều chỉnh.

Ví dụ:

- Nút không có chức năng thực tế.
- Navigation dẫn sai màn hình.
- Thứ tự các bước mua hàng không hợp lý.
- Trùng lặp chức năng.
- Trùng lặp thanh tìm kiếm.
- Tab bar không đồng nhất.
- Sidebar khác nhau giữa các màn hình.
- Form có trường backend không hỗ trợ.
- Các chức năng không tồn tại.
- Các trạng thái đơn hàng không chính xác.
- Các chức năng dược sĩ còn sót lại.

Chủ động sửa những vấn đề này trong Flutter thay vì sao chép nguyên lỗi thiết kế.

## 5. THỨ TỰ ƯU TIÊN KHI CÓ XUNG ĐỘT

Áp dụng thứ tự ưu tiên:

1. An toàn hệ thống, bảo mật, tính toàn vẹn dữ liệu và điều kiện mua thuốc.
2. Nghiệp vụ V5.0 được mô tả trong prompt này.
3. Các chức năng hiện có và API contract còn tương thích.
4. Figma Design System.
5. Bố cục từng Figma Frame.

Không lấy lý do bám sát Figma để triển khai sai nghiệp vụ.

Không lấy lý do điều chỉnh nghiệp vụ để tự ý đơn giản hóa giao diện thành Material Design mặc định hoặc CRUD UI sơ sài.

## 6. LOCKED DESIGN SYSTEM

Duy trì phong cách Medical Blue đã thống nhất.

Color tokens:

- Primary Blue: #2563EB.
- Dark Blue: #1E40AF.
- Light Blue: #60A5FA.
- Soft Blue: #EFF6FF.
- Background: #F8FAFC.
- Surface: #FFFFFF.
- Primary Text: #0F172A.
- Secondary Text: #64748B.
- Border: #E2E8F0.

Font: Be Vietnam Pro.

Semantic colors:

- Green: success.
- Amber: warning.
- Red: error or prohibited state.
- Neutral gray: unavailable or unknown state.

Preserve consistent:

- Logo.
- Typography.
- Header.
- App bar.
- Sidebar.
- Bottom navigation.
- Button styles.
- Input styles.
- Product cards.
- Order cards.
- Status badges.
- Icons.
- Spacing.
- Border radius.

Desktop reference width: 1440px.

Mobile reference viewport: 390 × 844px.

Triển khai responsive thực tế trên Desktop, Tablet và Mobile.

Không hardcode kích thước toàn màn hình khiến giao diện bị vỡ ở các độ phân giải khác.

## 7. CẬP NHẬT PHẠM VI VAI TRÒ

Nghiệp vụ mới chỉ sử dụng hai vai trò chính:

### USER

- Đăng ký.
- Đăng nhập.
- Xem danh mục thuốc.
- Tìm kiếm thuốc.
- Xem chi tiết thuốc.
- Mua thuốc đủ điều kiện.
- Quản lý giỏ hàng.
- Quét đơn thuốc in máy.
- Kiểm tra kết quả nhận diện.
- Xác nhận sản phẩm.
- Lưu đơn nháp.
- Thanh toán giả lập.
- Xem đơn hàng.
- Xem lịch sử đơn thuốc.
- Xem thông tin tài khoản.
- Đăng xuất.

### ADMIN

- Quản lý thuốc.
- Quản lý danh mục.
- Quản lý tồn kho.
- Quản lý đơn hàng.
- Giám sát nhận diện AI.
- Quản lý điều kiện bán trực tuyến.
- Cấu hình giới hạn mua thuốc.

Không cho phép người dùng đăng ký tài khoản ADMIN.

## 8. LOẠI BỎ QUY TRÌNH PHARMACIST

Loại bỏ PHARMACIST khỏi phạm vi giao diện và nghiệp vụ mua hàng mới.

Kiểm tra và xử lý các thành phần liên quan:

- Pharmacist dashboard.
- Pharmacist sidebar.
- Pharmacist routes.
- Pharmacist screens.
- Pending approval screens.
- Approval and rejection dialogs.
- Pharmacist providers.
- Pharmacist navigation entries.
- Pharmacist approval API dependencies.
- Các bước yêu cầu dược sĩ duyệt trước thanh toán.
- Các trạng thái chờ dược sĩ duyệt.
- Các thông báo dược sĩ đã duyệt hoặc từ chối.

Không thay thế dược sĩ bằng AI phê duyệt lâm sàng.

Không cấp quyền phê duyệt y khoa cho ADMIN.

Không xóa ngay các bảng, cột, records hoặc lịch sử kiểm tra cũ.

Trước tiên phải phân tích dependency và xây dựng kế hoạch migration tương thích.

Nếu dữ liệu hoặc endpoint cũ cần được giữ để đảm bảo tương thích, có thể đánh dấu deprecated và loại khỏi luồng hoạt động mới.

Không tự động chuyển tài khoản PHARMACIST cũ thành ADMIN.

Không làm mất dữ liệu hiện có.

Không bỏ điều kiện kiểm soát Rx chỉ vì không còn giao diện dược sĩ.

## 9. NGHIỆP VỤ PHÂN LOẠI VÀ ĐIỀU KIỆN MUA THUỐC

Giữ nguyên medicine classification:

- OTC.
- RX.
- UNKNOWN.

Phân loại thuốc và điều kiện mua trực tuyến là hai khái niệm riêng biệt.

### OTC đủ điều kiện

Cho phép mua khi:

- Sản phẩm còn hoạt động.
- Sản phẩm đủ điều kiện bán trực tuyến.
- Đủ tồn kho.
- Không vượt giới hạn mua.

### OTC có giới hạn mua

Cho phép mua trong giới hạn được cấu hình.

Backend phải xác định số lượng khách hàng còn được phép mua trong chu kỳ hiện tại.

### RX và thuốc không đủ điều kiện bán trực tuyến

Cho phép hiển thị thông tin thuốc và kết quả nhận diện khi phù hợp.

Không cho phép checkout trực tuyến trong phạm vi MVP mới.

Upload đơn thuốc hoặc xác nhận kết quả AI không phải là cơ chế cấp phép bán thuốc.

### UNKNOWN

Hiển thị Chưa phân loại.

Không cho phép mua khi chưa xác định được điều kiện bán.

Không tự động coi UNKNOWN là OTC.

Đây là đồ án mô phỏng, không phải hệ thống bán thuốc trực tuyến đã được cấp phép hoạt động.

## 10. PURCHASE RESTRICTION POLICY

Bổ sung chức năng giới hạn mua theo số lượng và thời gian đối với sản phẩm đủ điều kiện bán trực tuyến.

Ví dụ minh họa:

- Số lượng tối đa: 1 vỉ.
- Chu kỳ: 30 ngày.
- Nếu khách hàng đã mua đủ giới hạn trong 30 ngày gần nhất thì không được tiếp tục mua cho đến khi đủ điều kiện.

Không mặc định áp dụng giới hạn này cho tất cả thuốc ngủ hoặc các thuốc cụ thể.

Đây là chính sách ứng dụng có thể cấu hình, không phải khuyến nghị liều sử dụng hoặc quy định pháp luật áp dụng chung.

Đề xuất dữ liệu:

- online_sale_allowed.
- purchase_limit_enabled.
- max_purchase_quantity.
- purchase_limit_days.
- restriction_reason.

Đây chỉ là tên field đề xuất.

Hãy kiểm tra database schema hiện tại trước khi quyết định schema chính thức.

Cần xử lý đúng đơn vị bán.

Nếu sản phẩm bán theo hộp, vỉ hoặc viên, không được so sánh sai đơn vị giữa giới hạn mua và số lượng trong đơn hàng.

Backend phải tính được:

- Số lượng đã mua trong khoảng thời gian giới hạn.
- Số lượng tối đa được phép mua.
- Số lượng còn được phép mua.
- Thời điểm có thể mua lại.
- Lý do không đủ điều kiện.

Sử dụng rolling time window, không tự động reset vào đầu tháng nếu chính sách là 30 ngày.

Chỉ tính các giao dịch đã thanh toán hợp lệ theo chính sách đã xác định.

Không tính đơn nháp hoặc giao dịch thanh toán thất bại là giao dịch mua thành công.

Không tạo đơn giả để đặt lại giới hạn.

Cần xử lý thay đổi chính sách, dữ liệu đơn hàng cũ và các trường hợp biên một cách nhất quán.

## 11. BACKEND ENFORCEMENT

Không được chỉ giới hạn bằng giao diện Flutter.

Tạo hoặc tái sử dụng một service kiểm tra điều kiện mua thống nhất ở backend.

Áp dụng kiểm tra tại:

- Add-to-cart.
- Update cart quantity.
- Prescription-based order creation.
- Draft order continuation.
- Order creation.
- Checkout.
- Final payment transaction.

Phải kiểm tra lại ngay trước khi thanh toán.

Đảm bảo tính nguyên tử của:

- Purchase eligibility validation.
- Purchase restriction validation.
- Stock validation.
- Price validation.
- Payment creation.
- Stock deduction.
- Order status update.

Không cho phép vượt giới hạn bằng cách:

- Tạo nhiều đơn hàng nhỏ.
- Gửi nhiều yêu cầu đồng thời.
- Mua qua giỏ hàng rồi mua qua AI.
- Tiếp tục thanh toán đơn nháp cũ.
- Gửi request trực tiếp đến API.
- Thay đổi quantity từ phía client.

Thiết kế transaction hoặc locking phù hợp để tránh race condition.

Giữ nguyên các biện pháp ownership validation, idempotency và rollback đã được kiểm thử ở Phase 1 và Phase 2.

## 12. NGHIỆP VỤ MUA THUỐC MỚI

Luồng mua thủ công:

Trang chủ
→ Danh mục thuốc
→ Chi tiết thuốc
→ Chọn số lượng
→ Kiểm tra điều kiện mua
→ Thêm vào giỏ
→ Giỏ hàng
→ Xác nhận đơn
→ Backend kiểm tra lại giá, tồn kho và giới hạn
→ Thanh toán giả lập
→ Chi tiết đơn hàng.

Không có bước dược sĩ phê duyệt.

Các sản phẩm không đủ điều kiện phải bị chặn mua và hiển thị lý do.

## 13. NGHIỆP VỤ AI NHẬN DIỆN ĐƠN THUỐC

Giữ nguyên định hướng AI hiện tại:

- YOLOv8.
- VietOCR.
- Python FastAPI.
- Printed prescriptions only.
- Medicine row detection.
- OCR text recognition.
- Information extraction.
- Backend database matching.

AI chỉ nhận diện đơn thuốc in máy.

AI không:

- Chẩn đoán bệnh.
- Kê đơn.
- Tự động suy luận liều dùng.
- Tự động thay thế thuốc.
- Tư vấn điều trị.
- Kiểm tra tương tác thuốc.
- Phê duyệt thuốc kê đơn.

Luồng mới:

Quét đơn thuốc
→ Chụp hoặc tải ảnh
→ Xem trước
→ Nhận diện
→ Kiểm tra kết quả
→ Đối chiếu database
→ Kiểm tra điều kiện mua từng sản phẩm
→ Khách hàng xác nhận các sản phẩm hợp lệ
→ Lưu đơn nháp hoặc tiếp tục mua
→ Thanh toán giả lập.

Đối với dòng thuốc không đủ điều kiện:

- Vẫn hiển thị thông tin nhận diện.
- Hiển thị lý do không thể mua.
- Không âm thầm thay thế bằng thuốc khác.
- Không âm thầm xóa khỏi kết quả nhận diện.
- Không đưa vào đơn hàng có thể thanh toán.
- Yêu cầu người dùng xác nhận danh sách sản phẩm hợp lệ.

Không chỉnh sửa mô hình AI hoặc chuyển sang Phase 4 chỉ để phục vụ thiết kế UI.

## 14. UI PURCHASE RESTRICTION COMPONENT

Xây dựng reusable component:

PurchaseRestrictionNotice.

Sử dụng tại:

- Product Detail.
- Product Card khi cần.
- Cart.
- Checkout.
- Prescription Result.
- Prescription Confirmation.

Hỗ trợ các trạng thái:

- Đủ điều kiện mua.
- Có giới hạn mua.
- Đã đạt giới hạn mua.
- Không đủ tồn kho.
- Chưa phân loại.
- Không được bán trực tuyến.

Ví dụ hiển thị:

Giới hạn mua: 1 vỉ / 30 ngày.

Đã mua: 1 vỉ.

Số lượng còn được mua: 0.

Có thể mua lại từ: [ngày do backend trả về].

Không hardcode giá trị.

Không hardcode ngày được mua lại.

Không để frontend tự quyết định điều kiện mua.

## 15. DANH SÁCH MÀN HÌNH

Đọc danh sách frame thực tế trong Figma và mapping vào project.

Các nhóm màn hình dự kiến:

### Authentication

- SCR-01_Login.
- SCR-02_Register.

### Shopping

- SCR-03_Home.
- SCR-04_Catalog.
- SCR-05_ProductDetail.

### AI Prescription

- SCR-06_PrescriptionUpload.
- SCR-07_PrescriptionProcessing.
- SCR-08_PrescriptionResult.
- SCR-09_PrescriptionConfirmation.
- SCR-10_PrescriptionHistory.

### Cart and Orders

- SCR-11_Cart.
- SCR-12_Checkout.
- SCR-13_MyOrders.
- SCR-14_OrderDetail.
- SCR-15_Profile.

### Administration

- SCR-16_AdminDashboard.
- SCR-17_MedicineManagement.
- SCR-18_CategoryInventoryManagement.
- SCR-19_OrderManagement.
- SCR-20_AIScanMonitoring.

Category và Inventory có thể là hai subviews riêng biệt.

Không triển khai SCR-21_PharmacistWorkspace.

Nếu Figma đặt tên frame khác, lập mapping chính xác.

Không yêu cầu tôi phải tự đổi tên frame thủ công.

Không tạo screen dư thừa chỉ vì Figma có duplicate frame hoặc nhiều trạng thái của cùng một screen.

## 16. NAVIGATION VÀ APP SHELL

Customer Desktop:

Trang chủ | Danh mục thuốc | Quét đơn thuốc | Đơn hàng.

Giỏ hàng và tài khoản ở bên phải.

Customer Mobile:

Trang chủ | Danh mục | Quét đơn | Đơn hàng | Tài khoản.

Giữ Quét đơn ở vị trí trung tâm.

Giỏ hàng không thuộc bottom navigation.

Admin sidebar:

- Tổng quan.
- Quản lý thuốc.
- Danh mục.
- Tồn kho.
- Đơn hàng.
- Giám sát AI.
- Đăng xuất ở cuối.

Tạo reusable App Shell.

Không code header, sidebar và bottom navigation riêng biệt cho từng màn hình.

Các màn hình sử dụng chung navigation phải có vị trí, kích thước và hành vi nhất quán.

Kiểm tra:

- Active tab.
- Route transitions.
- Back navigation.
- Deep links.
- Browser refresh.
- Direct URL access.
- Authentication guard.
- Role guard.
- Unauthorized access.
- Responsive navigation.

Chỉ ẩn navigation trên các màn hình phù hợp như authentication hoặc focused checkout.

## 17. KIỂM TRA LOGIC VÀ USER EXPERIENCE

Trước khi code từng nhóm màn hình, kiểm tra:

- Người dùng đến màn hình này từ đâu?
- Người dùng muốn thực hiện nhiệm vụ gì?
- Các nút dẫn đến đâu?
- Khi thành công sẽ đi đâu?
- Khi thất bại sẽ xử lý thế nào?
- Khi không có dữ liệu sẽ hiển thị gì?
- Khi đang tải dữ liệu sẽ hiển thị gì?
- Khi hết phiên đăng nhập sẽ xử lý thế nào?
- Khi không đủ quyền sẽ xử lý thế nào?
- Khi bấm back có giữ dữ liệu cần thiết không?
- Khi refresh trình duyệt có mất trạng thái quan trọng không?
- Khi bấm nhiều lần có tạo giao dịch trùng lặp không?

Kiểm tra và điều chỉnh các luồng:

- Register → Login → Home.
- Home → Catalog → Product Detail.
- Product Detail → Cart → Checkout.
- Home → AI Upload → Processing → Result → Confirmation.
- Prescription Confirmation → Draft Order.
- Draft Order → Continue Checkout.
- Checkout → Payment Result → Order Detail.
- Profile → Order History.
- Profile → Prescription History.
- Admin → Medicine Management.
- Admin → Configure Purchase Restrictions.
- Admin → Inventory.
- Admin → Orders.
- Admin → AI Monitoring.

Nếu thứ tự trong Figma chưa hợp lý, chủ động điều chỉnh.

Mỗi hành động phải dẫn đến đúng chức năng.

Không để nút trang trí không hoạt động.

Không tạo chức năng giả chỉ để giao diện giống Figma.

## 18. ADMIN PURCHASE POLICY

Trong màn hình thêm hoặc sửa thuốc, bổ sung khu vực cấu hình chính sách mua.

Bao gồm:

- Phân loại thuốc.
- Điều kiện bán trực tuyến.
- Áp dụng giới hạn mua.
- Số lượng tối đa.
- Đơn vị bán.
- Chu kỳ giới hạn.
- Lý do hạn chế nếu cần.

Chỉ hiển thị các trường liên quan khi thích hợp.

Kiểm tra giá trị hợp lệ ở cả frontend và backend.

Không cho phép admin dùng giới hạn số lượng để bỏ qua quy tắc chặn bán trực tuyến của thuốc không đủ điều kiện.

Tích hợp vào Medicine Management hiện tại.

Không tự tạo thêm sidebar item nếu không cần thiết.

## 19. FRONTEND IMPLEMENTATION

Giữ nguyên Flutter/Dart.

Không chuyển sang React, Next.js hoặc HTML/CSS độc lập.

Không lấy code web do Stitch sinh ra làm frontend chính.

Figma chỉ là thiết kế tham chiếu.

Xây dựng bằng Flutter widgets thực tế.

Tái sử dụng kiến trúc frontend hiện có khi phù hợp.

Tạo hoặc cập nhật:

- Theme tokens.
- App Shell.
- Reusable widgets.
- Responsive utilities.
- Shared components.
- Models.
- Providers.
- Services.
- Error handling.

Không hardcode:

- User information.
- Product information.
- Product prices.
- Stock quantities.
- Order totals.
- Order statuses.
- Purchase limits.
- Next purchase dates.
- AI results.

Sử dụng dữ liệu API thật.

Dữ liệu minh họa trong Figma không phải dữ liệu production.

Sử dụng ảnh và assets hợp lệ.

Không sử dụng ảnh chụp toàn màn hình Figma làm giao diện Flutter.

Không dùng bao bì thuốc giả làm ảnh sản phẩm thật.

## 20. CONTENT MINIMALISM

Giữ giao diện đẹp nhưng tập trung vào chức năng thực tế.

Loại bỏ:

- Mô tả dài không cần thiết.
- Slogan dư thừa.
- Duplicate controls.
- Duplicate search bars.
- Unsupported marketing banners.
- Fake certifications.
- Unsupported analytics.
- Fake ratings.
- Discounts.
- Wishlist.
- Notifications.
- Chatbot.
- AI consultation.
- Unsupported filters.
- Unsupported payment methods.

Không thêm tính năng mới ngoài yêu cầu V5.0.

Giữ lại những cảnh báo và hướng dẫn an toàn cần thiết.

Tất cả giao diện sử dụng tiếng Việt tự nhiên.

## 21. DATABASE SAFETY — MANDATORY

Phase 1 từng xảy ra sự cố ghi dữ liệu kiểm thử vào database chính.

Tuyệt đối không lặp lại.

Các kiểm thử có ghi dữ liệu chỉ được chạy trên database:

ai_pharmacy_test.

Giữ nguyên và kiểm tra test database guards.

Phải xác minh database thực tế bằng SELECT DATABASE() trước khi chạy migration hoặc integration test có ghi dữ liệu.

Nếu database thực tế không phải ai_pharmacy_test, dừng thao tác ghi ngay.

Không:

- Reset database chính.
- Drop database chính.
- Truncate database chính.
- Chạy destructive setup script trên database chính.
- Ghi đè backend/.env.
- Thay đổi MySQL global settings.
- Cấp quyền SUPER.
- Xóa dữ liệu cũ.
- Chạy migration V5.0 trên database chính khi chưa được cho phép riêng.

Thiết kế migration có tính tương thích và khả năng rollback phù hợp.

Kiểm thử migration trên ai_pharmacy_test trước.

Giữ lại dữ liệu lịch sử liên quan đến pharmacist approval.

Không để secrets, credentials hoặc dữ liệu bệnh nhân xuất hiện trong log, Figma hoặc tài liệu bàn giao.

## 22. IMPLEMENTATION ROADMAP

Chia công việc thành các sub-phase sau:

### Phase 3.0 — Figma & Source Audit

- Xác minh Figma MCP.
- Đọc thiết kế.
- Đọc source và tài liệu.
- Mapping toàn bộ frame.
- Kiểm tra sự khác biệt giữa Figma và nghiệp vụ.
- Phân tích dependency của PHARMACIST.
- Lập kế hoạch migration.
- Cập nhật specification V5.0.

### Phase 3.1 — Business Logic V5.0

- Loại bỏ dependency vào pharmacist approval trong luồng mới.
- Cập nhật authorization.
- Cập nhật purchase eligibility.
- Implement purchase restriction policy.
- Cập nhật database migration.
- Cập nhật API contract.
- Chạy backend regression tests.

### Phase 3.2 — Design System & App Shell

- Implement locked design tokens.
- Shared components.
- Responsive layout.
- Customer navigation.
- Admin navigation.

### Phase 3.3 — Authentication & Shopping

- Login.
- Register.
- Home.
- Catalog.
- Product Detail.

### Phase 3.4 — Cart, Checkout, Orders & Profile

- Cart.
- Checkout.
- Payment result.
- Order history.
- Order detail.
- Profile.
- Purchase restriction states.

### Phase 3.5 — AI Prescription UI

- Upload.
- Processing.
- Result review.
- Confirmation.
- Draft order.
- Prescription history.
- Purchase eligibility states.

### Phase 3.6 — Admin Workspace

- Dashboard.
- Medicine management.
- Purchase policy configuration.
- Categories.
- Inventory.
- Orders.
- AI monitoring.

### Phase 3.7 — Integration, Responsive & Acceptance

- End-to-end tests.
- Responsive screenshots.
- Figma comparison.
- User flow validation.
- UI polish.
- Regression testing.
- Final acceptance report.

Không tiếp tục Phase 4 — Dataset Preparation cho đến khi Phase 3 V5.0 được nghiệm thu.

## 23. TEST REQUIREMENTS

Bổ sung hoặc cập nhật test cho:

- Eligible OTC purchase.
- Restricted eligible product purchase.
- Purchase limit reached.
- Purchase allowed after the restriction period.
- Purchase quantity beyond the allowed limit.
- Purchase unit consistency.
- Multiple orders within the restriction period.
- Concurrent checkout requests.
- Cart purchase followed by AI prescription purchase.
- Draft order revalidation.
- RX purchase blocked.
- UNKNOWN purchase blocked.
- Online sale prohibited.
- Out-of-stock purchase.
- Price changes.
- Duplicate payment.
- Payment rollback.
- Authorization.
- Order ownership.
- Prescription ownership.
- Old pharmacist account permissions.

Kiểm tra các mốc thời gian ngay trước, đúng tại và sau thời điểm hết giới hạn.

Chạy lại các regression tests của Phase 1 và Phase 2 còn tương thích.

Các test liên quan trực tiếp đến nghiệp vụ pharmacist cũ cần được cập nhật hoặc thay thế có lý do rõ ràng.

Không xóa test chỉ để đạt trạng thái PASS.

Frontend:

- flutter analyze.
- flutter test.
- flutter build web.

Backend:

- Unit tests.
- Integration tests.
- API contract tests.
- Database migration tests.
- Concurrency tests.
- End-to-end smoke tests.

AI Service:

- Existing regression tests.

Chỉ đánh dấu PASS đối với những test đã thực sự chạy thành công.

## 24. VISUAL VALIDATION

Sau khi triển khai mỗi nhóm màn hình:

- Khởi chạy ứng dụng.
- Sử dụng browser automation nếu khả dụng.
- Chụp screenshot thực tế Desktop 1440px.
- Chụp screenshot thực tế Mobile 390 × 844px.
- Kiểm tra Tablet và các breakpoint liên quan.
- So sánh với Figma.
- Kiểm tra sai lệch typography.
- Kiểm tra sai lệch spacing.
- Kiểm tra màu sắc.
- Kiểm tra navigation.
- Kiểm tra component alignment.
- Kiểm tra hình ảnh.
- Kiểm tra overflow.
- Kiểm tra loading, empty, error và disabled states.

Chủ động sửa cho đến khi đạt chất lượng phù hợp.

Không báo cáo giao diện giống Figma nếu chưa thực sự đối chiếu.

Nếu không có công cụ screenshot hoặc visual inspection, báo cáo giới hạn và không giả vờ đã kiểm tra.

## 25. AUTONOMOUS WORKFLOW

Tôi muốn bạn chủ động thực hiện công việc.

Không yêu cầu tôi:

- Tự thiết kế lại Figma.
- Tự viết code.
- Tự tạo widget.
- Tự sửa layout.
- Tự đổi màu.
- Tự sửa route.
- Tự mapping từng frame.
- Tự chạy từng test nếu bạn có khả năng chạy.
- Tự tải từng asset nếu bạn có công cụ thực hiện.
- Tự chỉnh database schema.

Chỉ yêu cầu tôi can thiệp khi:

- Cần đăng nhập hoặc OAuth.
- Cần cấp quyền.
- Gặp blocker thực sự.
- Có quyết định phá vỡ dữ liệu hoặc nghiệp vụ quan trọng.
- Cần triển khai migration trên database chính.

Không tự cấp quyền toàn hệ thống.

Không tự ý thay đổi các ràng buộc an toàn.

Không dừng sau mỗi bước nhỏ nếu có thể tiếp tục an toàn.

## 26. DOCUMENTATION & HANDOVER

Tạo hoặc cập nhật:

- docs/AI_PHARMACY_SPEC_V5.md.
- docs/FIGMA_SCREEN_MAPPING.md.
- docs/FIGMA_LOGIC_AUDIT.md.
- docs/V5_BUSINESS_MIGRATION_PLAN.md.
- docs/PHASE3_PROGRESS.md.
- docs/PHASE3_UI_DESIGN_GUIDE.md.
- docs/HANDOVER.md.
- docs/PHASE3_ACCEPTANCE_REPORT.md.

Cập nhật README và frontend requirements khi nghiệp vụ thay đổi.

FIGMA_SCREEN_MAPPING.md phải ghi rõ:

- Figma Frame.
- Flutter Screen.
- Route.
- Provider.
- Service.
- API endpoint.
- Implementation status.

FIGMA_LOGIC_AUDIT.md phải ghi rõ:

- Điểm không hợp lý trong Figma.
- Luồng hoặc màn hình liên quan.
- Cách điều chỉnh.
- Lý do điều chỉnh.
- Ảnh hưởng đến nghiệp vụ.
- Các chức năng không được triển khai vì ngoài phạm vi.

HANDOVER.md phải ghi rõ:

- Phase hiện tại.
- Công việc đã hoàn thành.
- Công việc đang làm.
- Công việc còn lại.
- File đã sửa.
- Migration status.
- Test results.
- Screenshot paths.
- Blockers.
- Quyết định kỹ thuật.
- Next steps.

Nếu gần hết context hoặc token, cập nhật HANDOVER.md trước khi kết thúc session.

## 27. GIT & DEPLOYMENT RULES

Không commit.

Không push.

Không merge.

Không deploy.

Không reset hoặc discard thay đổi của người dùng.

Không chạy destructive Git commands.

Không thay đổi database production.

Chỉ triển khai, kiểm thử và chuẩn bị bàn giao trong môi trường phát triển được cấp quyền.

## 28. START NOW

Bắt đầu ngay bằng Phase 3.0:

1. Xác minh kết nối Figma MCP.
2. Đọc toàn bộ Figma được cung cấp.
3. Đọc source và tài liệu project.
4. Lập mapping màn hình.
5. Audit logic và navigation.
6. Phân tích ảnh hưởng của việc loại bỏ PHARMACIST.
7. Xây dựng kế hoạch migration V5.0.
8. Cập nhật tài liệu nguồn chuẩn.

Sau đó chủ động tiếp tục các sub-phase tiếp theo trong phạm vi an toàn.

Không yêu cầu tôi thực hiện các thao tác thủ công mà bạn có thể tự thực hiện.

Mục tiêu cuối cùng:

Một ứng dụng AI Pharmacy đẹp, hiện đại, đồng nhất, bám sát Figma về thiết kế, hợp lý về luồng nghiệp vụ, sử dụng API thật, chỉ có USER và ADMIN trong luồng hoạt động mới, không phụ thuộc vào quy trình dược sĩ phê duyệt, có kiểm soát điều kiện mua và giới hạn mua, responsive trên Web và Mobile, được kiểm thử đầy đủ.

Không đánh đổi tính đúng đắn của nghiệp vụ để sao chép Figma 100%.

Không đánh đổi chất lượng giao diện để triển khai nhanh.

Hãy bắt đầu thực hiện.