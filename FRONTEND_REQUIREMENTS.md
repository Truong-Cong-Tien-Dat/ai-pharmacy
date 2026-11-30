# Frontend & UX/UI Requirements

> **Bản giao việc rút gọn — AI Pharmacy**
>
> Xây lại frontend bằng **Flutter/Dart**. Project hiện tại chỉ là **TEST/PROTOTYPE**, không phải thiết kế tham khảo bắt buộc. Được thay hoàn toàn UX/UI, miễn giữ chức năng và nghiệp vụ dưới đây. Hệ thống dùng **MySQL**, frontend lấy dữ liệu qua **backend/API**, không kết nối database trực tiếp.

Tài liệu dựa trên chức năng/dữ liệu thực trong project. **Đề xuất UX/UI mới** là cách chia màn hình, navigation và cách trình bày; không phải chức năng backend mới. Một số chức năng quản lý đã có API nhưng UI prototype chưa đầy đủ, được ghi rõ. Nền tảng phát hành cuối cùng và URL API triển khai: **Chưa xác định được từ project hiện tại.**

## 1. Tổng quan ứng dụng

**AI Pharmacy** giúp người dùng tìm và mua thuốc theo hai cách: chọn thuốc thủ công vào giỏ, hoặc chụp/chọn ảnh đơn thuốc để AI đọc tên và số lượng, đối chiếu sản phẩm trong danh mục. Người dùng phải kiểm tra, sửa/chọn/bỏ từng dòng rồi xác nhận trước khi tạo đơn mua.

Ứng dụng có danh mục, tìm kiếm/lọc thuốc, giỏ hàng, quét đơn thuốc, đơn mua nháp, thanh toán **giả lập**, lịch sử và hồ sơ. Người quản lý theo dõi đơn mua, kết quả quét và quản lý thuốc/danh mục/tồn kho.

| Nhóm người dùng | Phạm vi |
|---|---|
| Khách chưa đăng nhập | Đăng ký/đăng nhập. API danh mục/thuốc là public; cho khách duyệt trước login là **Đề xuất UX/UI mới**, UI cũ yêu cầu login |
| USER — khách hàng | Giỏ, quét/xác nhận đơn thuốc, đơn mua và lịch sử của mình |
| ADMIN — quản trị viên | Quản lý mọi đơn mua/lượt quét, thuốc, danh mục và kho |
| PHARMACIST — dược sĩ | Hiện cùng quyền quản lý như ADMIN, chưa phân quyền chi tiết riêng |

Đăng ký luôn tạo USER; không có tự đăng ký quyền quản trị. AI chỉ hỗ trợ đọc ảnh/đối chiếu, không chẩn đoán, kê đơn hay tự quyết định mua. Trong tài liệu, **đơn thuốc** là ảnh/kết quả quét; **đơn mua** là đơn hàng có giá, trạng thái và thanh toán.

## 2. Danh sách chức năng

Mức độ dưới đây là ưu tiên bàn giao đề xuất, không phải yêu cầu giữ layout cũ.

| # | Chức năng | Mô tả | Mức độ |
|---|---|---|---|
| F01 | Đăng ký | Họ tên/email/mật khẩu; liên hệ tùy chọn; tạo USER và đăng nhập ngay | Bắt buộc |
| F02 | Đăng nhập | Email/mật khẩu, nhận phiên và thông tin tài khoản | Bắt buộc |
| F03 | Giữ/gia hạn phiên | Mở lại app không phải login khi phiên còn hợp lệ; hết phiên yêu cầu login | Bắt buộc |
| F04 | Đăng xuất | Xóa phiên và dữ liệu tài khoản đang lưu trên app | Bắt buộc |
| F05 | Xem hồ sơ | Họ tên/email/điện thoại/địa chỉ/role; chưa có API sửa hồ sơ | Quan trọng |
| F06 | Duyệt thuốc/danh mục | Danh sách thuốc đang bán, giá/đơn vị/kho, tải thêm | Bắt buộc |
| F07 | Tìm thuốc | Theo tên, hoạt chất hoặc hãng | Bắt buộc |
| F08 | Lọc/bỏ lọc | Theo danh mục, chỉ còn hàng; kết hợp tìm kiếm | Quan trọng |
| F09 | Chi tiết thuốc | Ảnh, hoạt chất/hãng/hàm lượng, mô tả, giá và kho | Bắt buộc |
| F10 | Thêm giỏ | Chọn số lượng; cùng thuốc cộng dồn, không vượt kho | Bắt buộc |
| F11 | Xem giỏ/đổi lượng | Từng dòng, tổng số lượng/tổng tiền, cảnh báo thiếu kho | Bắt buộc |
| F12 | Xóa dòng giỏ | Bỏ sản phẩm khỏi giỏ | Bắt buộc |
| F13 | Xóa toàn giỏ | Làm rỗng giỏ, có xác nhận thao tác | Quan trọng |
| F14 | Tạo đơn mua từ giỏ | Chốt giá hiện tại, chuyển chờ thanh toán, xóa giỏ sau thành công | Bắt buộc |
| F15 | Chụp/chọn/quét đơn thuốc | Xem trước ảnh, gửi nhận diện tên và số lượng | Bắt buộc |
| F16 | Kiểm tra/chỉnh/bỏ dòng | Phân biệt dữ liệu AI với sản phẩm bán; sửa lượng hoặc không mua | Bắt buộc |
| F17 | Chọn ứng viên tương tự | Chọn sản phẩm hệ thống gợi ý cho dòng chưa khớp | Bắt buộc |
| F18 | Xác nhận đơn thuốc | Người dùng chủ động xác nhận lựa chọn, kể cả khi điểm khớp cao | Bắt buộc |
| F19 | Tạo/lưu đơn mua nháp | Từ đơn thuốc đã xác nhận, lưu để mua sau | Bắt buộc |
| F20 | Mua tiếp đơn nháp | Chuyển nháp sang chờ thanh toán trước khi trả tiền | Bắt buộc |
| F21 | Thanh toán giả lập | Ghi nhận đã thanh toán/trừ kho; không trừ tiền thật | Bắt buộc trong phạm vi prototype |
| F22 | Danh sách/lọc đơn mua | Xem đơn cá nhân theo trạng thái, nguồn, ngày và tổng | Bắt buộc |
| F23 | Chi tiết đơn mua | Dòng hàng/giá đã chốt, địa chỉ, tổng, trạng thái | Bắt buộc |
| F24 | Hủy đơn chưa trả tiền | Chỉ đơn nháp hoặc chờ thanh toán | Bắt buộc |
| F25 | Lịch sử đơn thuốc | Xem lại kết quả, trạng thái và lỗi nhận diện | Quan trọng |
| F26 | Xóa đơn thuốc cá nhân | Có API, chưa UI đầy đủ; không đồng nghĩa hủy đơn mua | Phụ |
| F27 | Xem mọi đơn mua | ADMIN/PHARMACIST xem/lọc đơn hệ thống | Quan trọng |
| F28 | Cập nhật trạng thái đơn | Quản lý chuyển đơn đã trả sang xử lý/hoàn tất | Quan trọng |
| F29 | Giám sát lượt quét | Quản lý xem kết quả và lý do thất bại | Quan trọng |
| F30 | Quản lý thuốc | Tạo/sửa/ngừng bán/xóa; API có, UI chưa đầy đủ | Quan trọng |
| F31 | Quản lý danh mục | Tạo/sửa/xóa; chặn xóa khi còn thuốc đang bán; API có, UI chưa đầy đủ | Quan trọng |
| F32 | Quản lý tồn kho | Xem/đặt số tồn tuyệt đối; API có, UI chưa đầy đủ | Quan trọng |

**Tổng số chức năng: 32 nhóm; 21 nhóm P0, gồm thanh toán giả lập.** Không có thanh toán thật, chỉnh hồ sơ/đổi mật khẩu qua API, chatbot, wishlist, voucher hay theo dõi vận chuyển.

## 3. Các màn hình cần xây

**Đề xuất UX/UI mới: 15 màn hình/workspace.** Có thể gộp bằng tab/dialog/panel, miễn giữ thao tác. Splash kiểm tra phiên nằm trong S01, không đếm riêng. Tìm kiếm nằm trong S03; tạo đơn từ giỏ nằm trong S05; thanh toán nằm trong S10.

| # | Màn hình | Mục đích | Chức năng chính |
|---|---|---|---|
| S01 | Đăng nhập/kiểm tra phiên | Vào ứng dụng | Login, giữ/gia hạn phiên |
| S02 | Đăng ký | Tạo tài khoản | Register USER |
| S03 | Trang chủ/danh mục/tìm kiếm | Tìm thuốc | Search, lọc, tải thêm, thêm nhanh |
| S04 | Chi tiết thuốc | Kiểm tra trước mua | Thông tin, chọn lượng, thêm giỏ |
| S05 | Giỏ hàng/tạo đơn | Mua thủ công | Đổi/xóa, tổng tiền, địa chỉ tùy chọn, tạo đơn |
| S06 | Chụp/chọn đơn thuốc | Nhận diện ảnh | Chọn nguồn, preview, quét |
| S07 | Kết quả/xác nhận đơn thuốc | Rà soát AI | Sửa/chọn/bỏ, xác nhận, tạo nháp/mua ngay |
| S08 | Lịch sử đơn thuốc | Xem lại quét | Kết quả/lỗi, quét mới, xóa tùy chọn |
| S09 | Đơn mua của tôi | Theo dõi/mua tiếp | Lọc trạng thái, mở chi tiết |
| S10 | Chi tiết đơn/thanh toán | Hoàn tất hoặc hủy mua | Checkout nháp, pay giả lập, hủy chưa trả |
| S11 | Tài khoản | Xem hồ sơ | Liên hệ/role, lịch sử, logout |
| S12 | Quản lý đơn mua | Vận hành nhà thuốc | Xem/lọc, đổi trạng thái |
| S13 | Giám sát quét đơn thuốc | Theo dõi nhận diện | Xem kết quả/lỗi |
| S14 | Quản lý thuốc/tồn kho | Cập nhật nguồn hàng | Tạo/sửa/ngừng/xóa, đặt tồn |
| S15 | Quản lý danh mục | Tổ chức thuốc | Tạo/sửa/xóa |

S12–S15 chỉ dành ADMIN/PHARMACIST. S14–S15 là giao diện mới cho khả năng API đã có, không phải màn prototype đã hoàn thiện.

## 4. Mô tả chi tiết từng màn hình

### S01. Đăng nhập/kiểm tra phiên

- **Mục đích:** đăng nhập hoặc khôi phục phiên khi mở app.
- **UI:** tên sản phẩm, email, mật khẩu/hiện ẩn, nút đăng nhập, liên kết đăng ký, chỉ báo kiểm tra phiên. Không điền/hiện tài khoản demo.
- **Dữ liệu:** trạng thái phiên, lỗi nhập hoặc lỗi đăng nhập.
- **Thao tác:** nhập/submit; phiên hợp lệ vào ứng dụng; bị từ chối yêu cầu login lại.
- **Trạng thái:** kiểm tra phiên, mặc định, submit loading/disabled, lỗi, thành công; lỗi mạng không tự xóa phiên còn lưu.
- **Navigation:** mở app/hết phiên → S01; thành công → S03; đăng ký → S02.

### S02. Đăng ký

- **Mục đích:** tạo USER.
- **UI:** họ tên/email/mật khẩu/xác nhận mật khẩu; điện thoại/địa chỉ tùy chọn; hiện ẩn mật khẩu, đăng ký, về login.
- **Dữ liệu:** thông tin đang nhập, lỗi từng trường/email trùng.
- **Thao tác:** nhập, kiểm tra, gửi; thành công tự đăng nhập.
- **Trạng thái:** form rỗng, không hợp lệ, submit loading/disabled, lỗi, thành công; giữ thông tin không nhạy cảm khi cần sửa.
- **Navigation:** S01 → S02 → S03 sau thành công.

### S03. Trang chủ/danh mục/tìm kiếm

- **Mục đích:** khám phá thuốc đang bán.
- **UI:** tìm kiếm, bộ lọc danh mục/còn hàng/bỏ lọc, danh sách thuốc, tải thêm/làm mới, lối vào quét và giỏ/badge.
- **Dữ liệu:** tên/ảnh/hoạt chất/hàm lượng khi có, giá/đơn vị, tồn kho; danh mục và filter đang chọn.
- **Thao tác:** search theo tên/hoạt chất/hãng, lọc, mở chi tiết, thêm nhanh một sản phẩm.
- **Trạng thái:** loading, có dữ liệu, không tìm thấy, lỗi/thử lại, tải thêm; hết kho không cho thêm. Chưa có sort giá/bán chạy; thứ tự hiện theo tên.
- **Navigation:** trang chính → S04/S05/S06; đề xuất giữ filter khi quay lại.

### S04. Chi tiết thuốc

- **Mục đích:** kiểm tra thuốc và lượng trước khi mua.
- **UI:** ảnh/fallback, thông tin, giá theo đơn vị, trạng thái kho, ô chọn lượng, thêm giỏ.
- **Dữ liệu:** tên, hoạt chất, hãng, hàm lượng, danh mục, mô tả, giá, đơn vị, kho.
- **Thao tác:** chọn lượng, thêm giỏ, sang giỏ; không vượt tồn kho.
- **Trạng thái:** loading, có dữ liệu, không tìm thấy/ngừng bán, lỗi/thử lại, ảnh lỗi, thêm thành công; hết kho/busy disable.
- **Navigation:** S03 → S04 → S05 hoặc tiếp tục chọn thuốc.

### S05. Giỏ hàng/tạo đơn

- **Mục đích:** rà soát lựa chọn thủ công.
- **UI:** danh sách dòng, đổi lượng/xóa, xóa tất cả có xác nhận, tổng, nút tạo đơn. **Đề xuất UX/UI mới:** nhập địa chỉ tùy chọn trước tạo, vì dữ liệu này được API hỗ trợ.
- **Dữ liệu:** tên/ảnh/đơn vị/giá/lượng/tiền dòng/kho; tổng số lượng/tổng tiền; địa chỉ tài khoản nếu có.
- **Thao tác:** đổi/xóa, làm mới, tạo đơn; chỉ xóa giỏ local sau khi tạo thành công.
- **Trạng thái:** loading, giỏ rỗng có lối về thuốc, loaded, lỗi/thử lại, cập nhật/submit loading, thành công; thiếu kho cần giảm/bỏ trước mua.
- **Navigation:** S03/S04 → S05; thành công → S10 với đơn chờ thanh toán.

### S06. Chụp/chọn đơn thuốc

- **Mục đích:** gửi ảnh để nhận diện.
- **UI:** camera/thư viện ảnh, preview/đổi ảnh, hướng dẫn chụp rõ/đủ tên và số lượng, nút quét, lối vào lịch sử.
- **Dữ liệu:** ảnh đã chọn, giới hạn file, lỗi/quá thời gian.
- **Thao tác:** chọn/chụp, xem ảnh, gửi quét; lỗi có thể chụp lại hoặc tìm thuốc thủ công.
- **Trạng thái:** chưa ảnh/disabled, selected, loading chờ AI, lỗi quyền/chọn file/mạng/nhận diện, thành công. Không dựng phần trăm AI vì chưa có progress.
- **Navigation:** menu/S03 → S06 → S07 khi có kết quả; lịch sử → S08. Quá thời gian có thể đã lưu lượt quét, cần kiểm lịch sử trước gửi lại.

### S07. Kết quả/xác nhận đơn thuốc

- **Mục đích:** người dùng quyết định sản phẩm nào mua; AI không tự xác nhận.
- **UI:** mã/trạng thái đơn thuốc, từng dòng AI và sản phẩm đối chiếu, chọn ứng viên, sửa lượng, bỏ dòng, cảnh báo kho, tạm tính, xác nhận, lưu nháp/mua ngay.
- **Dữ liệu:** tên/lượng AI đọc; thuốc đã chọn, hàm lượng/giá/đơn vị/kho/điểm khớp và ứng viên. Ảnh gốc chỉ hiển thị khi có URL truy cập được.
- **Thao tác:** kiểm tra toàn bộ, sửa/chọn/bỏ, xác nhận rồi tạo nháp; mua ngay chuyển nháp sang chờ trả tiền. Dòng bỏ không được tính mua.
- **Trạng thái:** loading, đang xử lý, đã nhận diện, chưa khớp/thiếu kho, đã xác nhận, thất bại/rỗng, submit error/success. Đã xác nhận không gửi xác nhận lần hai; có thể tiếp tục tạo nháp.
- **Navigation:** S06/S08 → S07; lưu nháp → S09; mua → S10. Phải rà đơn mua thực tế vì hệ thống có thể giảm/bỏ dòng khi kho thay đổi.

### S08. Lịch sử đơn thuốc

- **Mục đích:** xem lại lượt quét cá nhân.
- **UI:** list, trạng thái/lỗi, refresh, mở kết quả, quét mới. **Đề xuất UX/UI mới:** xóa có xác nhận trên API đã có, triển khai P2.
- **Dữ liệu:** mã/ngày/trạng thái, số dòng nhận diện/khớp, tạm tính, lý do thất bại.
- **Thao tác:** mở kết quả hoặc xem lỗi/chụp mới; xóa không đồng nghĩa hủy đơn mua.
- **Trạng thái:** loading, empty, loaded, lỗi/thử lại, đang mở/xóa, thành công; không biến lỗi mạng thành list rỗng.
- **Navigation:** Quét/Tài khoản → S08 → S07/S06.

### S09. Đơn mua của tôi

- **Mục đích:** tìm đơn nháp/chờ trả tiền và theo dõi lịch sử.
- **UI:** list, lọc trạng thái, refresh/tải thêm, mở chi tiết; làm đơn nháp dễ thấy.
- **Dữ liệu:** mã đơn, nguồn giỏ/đơn thuốc AI, ngày, trạng thái, số dòng, tổng tiền.
- **Thao tác:** lọc/mở đơn, tiếp tục mua qua chi tiết.
- **Trạng thái:** loading, loaded, empty đúng filter, lỗi/thử lại, tải thêm. Không coi số lượng của trang đang tải là tổng toàn hệ thống.
- **Navigation:** menu/S07 sau lưu → S09 → S10.

### S10. Chi tiết đơn/thanh toán

- **Mục đích:** kiểm tra đơn đã chốt và hoàn tất/hủy mua.
- **UI:** mã/nguồn/trạng thái, dòng hàng, địa chỉ, tổng; nút mua tiếp nháp, pay giả lập hoặc hủy tùy trạng thái; xác nhận thao tác.
- **Dữ liệu:** tên/giá/lượng/tiền từng dòng đã chốt, tổng/ngày/địa chỉ, trạng thái đơn và thanh toán.
- **Thao tác:** nháp → chờ thanh toán → pay; chỉ hủy nháp/chờ trả. Nêu rõ giao dịch giả lập, không nhập thông tin thẻ. Người quản lý có thể xem đơn khác nhưng không thanh toán thay chủ bằng chức năng này.
- **Trạng thái:** loading, loaded, không thấy, lỗi/thử lại, submit loading/success/error, thiếu kho/đã trả/đã hủy; disable theo quyền/status. Pay timeout phải tải lại trạng thái trước thử lại.
- **Navigation:** S05/S07/S09/S12 → S10; sau thao tác cập nhật chi tiết/danh sách.

### S11. Tài khoản

- **Mục đích:** xem hồ sơ, điều hướng và logout.
- **UI:** tên/email/role/liên hệ; lối vào đơn mua, lịch sử quét, quản trị theo quyền; đăng xuất.
- **Dữ liệu:** họ tên/email/phone/address/role; thiếu dữ liệu ghi chưa có. Không có ảnh avatar thật; biểu tượng/chữ cái tên là đề xuất trình bày.
- **Thao tác:** xem, mở lịch sử/quản trị, logout. Không dựng nút lưu hồ sơ/đổi mật khẩu vì chưa API.
- **Trạng thái:** loading, loaded, dữ liệu liên hệ thiếu, lỗi/thử lại, logout loading/success. Logout xóa cả dữ liệu cá nhân trong bộ nhớ dù mạng lỗi.
- **Navigation:** menu → S11 → S08/S09/khu quản lý hoặc S01 sau logout.

### S12. Quản lý đơn mua

- **Mục đích:** ADMIN/PHARMACIST xử lý đơn hệ thống.
- **UI:** list/table, status filter, detail, hành động chuyển trạng thái.
- **Dữ liệu:** mã/chủ đơn theo ID/nguồn/ngày/status/dòng hàng/tổng; API hiện không trả tên khách. Counters nếu có chỉ ghi phạm vi đã tải.
- **Thao tác:** xem/lọc; luồng phục vụ chính đã thanh toán → đang xử lý → hoàn tất. Không đổi trạng thái “đã trả” để thay pay; không mở hủy sau trả như hoàn tiền thật.
- **Trạng thái:** kiểm quyền, loading, empty, loaded, lỗi/không quyền, cập nhật loading/error/success.
- **Navigation:** khu quản lý → S12 → S10 chế độ xem quản lý.

### S13. Giám sát quét đơn thuốc

- **Mục đích:** quản lý theo dõi kết quả/lỗi nhận diện.
- **UI:** list/table, filter trạng thái, xem kết quả trong panel/chi tiết từ dữ liệu list, refresh.
- **Dữ liệu:** mã/chủ theo ID/ngày/status, dòng nhận diện/đối chiếu, lỗi và tạm tính.
- **Thao tác:** xem/lọc/làm mới; không xác nhận hoặc chỉnh đơn thuốc của khách bằng chức năng cá nhân.
- **Trạng thái:** kiểm quyền, loading, empty, loaded, lỗi/thử lại/không quyền; đang xử lý không gọi là thành công.
- **Navigation:** khu quản lý → S13. List có giới hạn số bản ghi, không coi là toàn lịch sử.

### S14. Quản lý thuốc/tồn kho

- **Mục đích:** cập nhật thuốc và số tồn; UI mới cho API hiện có.
- **UI:** list/search, form tạo/sửa, danh mục chọn, URL ảnh/preview, ngừng bán/xóa có xác nhận, form đặt kho.
- **Dữ liệu:** thông tin thuốc, giá/đơn vị/danh mục/kho/trạng thái. Chưa có upload ảnh sản phẩm, chỉ URL ảnh.
- **Thao tác:** tạo/sửa, đặt số tồn tuyệt đối, ngừng bán; xóa cứng nếu đưa vào UI phải tách rõ khỏi ngừng bán. Danh sách hiện chỉ trả thuốc đang bán, chưa quản lý lại thuốc ngừng đầy đủ.
- **Trạng thái:** kiểm quyền, loading, empty, loaded, form invalid, lưu/xóa loading/error/success; thuốc lưu được nhưng kho lỗi cần báo riêng.
- **Navigation:** khu quản lý → S14; form dialog/trang con tùy thiết kế.

### S15. Quản lý danh mục

- **Mục đích:** tạo/sửa/xóa danh mục; UI mới cho API hiện có.
- **UI:** list, tên/mô tả/số thuốc, form, xóa có xác nhận.
- **Dữ liệu:** ID/tên/mô tả/số thuốc đang bán thuộc danh mục.
- **Thao tác:** tạo/sửa/xóa; không xóa khi còn thuốc đang bán; làm mới danh sách sau lưu.
- **Trạng thái:** kiểm quyền, loading, empty, loaded, form invalid, submit loading, lỗi/trùng hoặc còn thuốc, thành công.
- **Navigation:** khu quản lý → S15; cập nhật lựa chọn danh mục ở catalog/form thuốc.

## 5. User Flow / UX Flow

Giữ các nghiệp vụ sau; cách bố trí bước là **Đề xuất UX/UI mới**.

| Luồng | Các bước |
|---|---|
| Login/phiên | Mở app → kiểm phiên → login nếu cần → trang chủ. Register → tạo USER → vào trang chủ |
| Tìm/chọn thuốc | Trang chủ → search/category/còn hàng → kết quả → chi tiết → chọn lượng → thêm giỏ |
| Đặt từ giỏ | Giỏ → sửa/xóa/địa chỉ tùy chọn → tạo đơn chờ thanh toán → chi tiết → pay giả lập → đã thanh toán |
| AI | Quét → camera/thư viện → preview → chờ nhận diện → review → sửa/chọn/bỏ → xác nhận → tạo đơn nháp → lưu hoặc mua ngay |
| Mua tiếp nháp | Đơn của tôi → mở nháp → chuyển chờ thanh toán → pay → đã thanh toán |
| Lịch sử/hủy | Lịch sử quét → xem kết quả/lỗi; đơn của tôi → detail → hủy nếu chưa trả → đã hủy |
| Tài khoản | Tài khoản → xem liên hệ/role → lịch sử hoặc quản trị → logout → login |
| Quản lý | Đăng nhập quyền quản lý → đơn/lượt quét/thuốc/kho/danh mục; đơn đã trả → xử lý → hoàn tất |

Xác nhận đơn thuốc, tạo nháp, chuyển chờ thanh toán và pay là các bước riêng. Bước sau lỗi phải tiếp tục được từ trạng thái đã lưu, không bắt quét lại. Chọn “để sau” trước khi tạo nháp chỉ giữ đơn thuốc đã xác nhận, chưa có đơn mua. Không tự gửi lại thao tác tạo/pay sau timeout mà chưa kiểm tra kết quả.

## 6. Navigation đề xuất

**Đề xuất UX/UI mới:** app Flutter có 5 mục chính:

- **Thuốc:** trang chủ, tìm kiếm/danh mục, chi tiết.
- **Quét đơn:** chọn ảnh, kết quả và lịch sử quét.
- **Giỏ:** mua thủ công.
- **Đơn hàng:** đơn nháp/chờ thanh toán/lịch sử.
- **Tài khoản:** hồ sơ, logout và lối vào quản lý theo role.

Khu quản lý có Đơn mua, Quét đơn thuốc, Thuốc & kho, Danh mục. Mobile dùng bottom navigation; màn rộng có thể sidebar/tab. Có thể gộp/tách khác nếu UX tốt hơn. Mở detail theo ID, quay về đúng danh sách và giữ bộ lọc hợp lý; bảo vệ màn cá nhân/quản trị khi truy cập trực tiếp.

## 7. Dữ liệu frontend cần

Chỉ dùng dữ liệu thật dưới đây. Field thiếu cần placeholder/ẩn phù hợp, không hiện `null`. Không cần giữ tên field làm nhãn UI.

| Đối tượng | Dữ liệu cần có | Dùng ở đâu |
|---|---|---|
| Tài khoản | ID, họ tên, email, phone, address, role | Đăng nhập, tài khoản, địa chỉ mặc định |
| Thuốc | ID, tên, hoạt chất, hãng, hàm lượng, mô tả, ảnh URL, giá, đơn vị, danh mục, tồn kho, cờ đang bán | Catalog, detail, quản lý |
| Danh mục | ID, tên, mô tả, số thuốc đang bán | Bộ lọc, form thuốc, quản lý |
| Kho | ID thuốc, tên, số lượng tồn, còn hàng | Chi tiết, quản lý kho |
| Giỏ/dòng giỏ | ID dòng khác ID thuốc, tên/ảnh/đơn vị, lượng, giá, tồn, tiền dòng, tổng lượng/tổng tiền | Giỏ/badge |
| Đơn thuốc | ID/mã RX, chủ, ngày/status, ảnh nếu truy cập được, lỗi, số dòng/khớp, tạm tính | Review/history/giám sát |
| Dòng nhận diện | ID dòng, tên/lượng AI, thuốc đối chiếu, lượng xác nhận, giá/đơn vị/kho, score/trạng thái, ứng viên | Review |
| Ứng viên | ID/tên/hoạt chất/hãng/hàm lượng, giá, kho, điểm đối chiếu | Chọn sản phẩm; chưa có đơn vị/ảnh trong dữ liệu ứng viên |
| Đơn mua/dòng hàng | ID/mã HD/chủ/nguồn/ngày/địa chỉ/status, trạng thái payment; tên/giá/lượng/tiền từng dòng đã chốt và tổng | Orders/detail/quản lý |
| Kết quả payment | Đơn liên quan, method, amount, status, mã giao dịch, ngày | Sau pay; chưa có lịch sử giao dịch riêng |

Giá hiển thị VND; ngày giờ nhất quán. Đơn vị bán và hàm lượng phải rõ. Tổng tạm tính quét/giỏ không phải tiền cuối cùng: lấy đơn mua thực tế trước pay. Điểm đối chiếu không phải độ chính xác OCR hoặc bảo đảm thay thế điều trị. Chưa có quy đổi viên/hộp, avatar tài khoản thật hoặc trường phân loại thuốc kê đơn chuẩn.

## 8. Form & Validation

| Form | Field | Bắt buộc | Validation |
|---|---|---|---|
| Login | Email/mật khẩu | Có | Email hợp lệ, tối đa 160; mật khẩu không rỗng, không trim, API tối đa 255 |
| Register | Họ tên/email/mật khẩu | Có | Tên 2–120; email hợp lệ/max 160; mật khẩu 8–128, không trim |
| Register | Xác nhận mật khẩu | Có trên UI | Khớp mật khẩu; không gửi trường này |
| Register | Phone/address | Không | Backend phone max 32; UI cũ kiểm độ dài 8–15 khi nhập. Address max 5000; rỗng thành chưa có |
| Search/filter | Keyword/category/chỉ còn hàng | Không | Keyword rỗng bỏ tìm; chọn category có thật; đổi filter về trang đầu |
| Lượng mua/giỏ | Số lượng | Có | Số nguyên 1–999, không vượt kho; cùng thuốc thêm giỏ cộng dồn |
| Chọn ảnh | File ảnh | Có | JPG/JPEG/PNG/WEBP/BMP, không rỗng, mặc định ≤ 8 MiB; không HEIC/PDF |
| Review | Sản phẩm/lượng mỗi dòng | Có nếu giữ mua | Thuốc đang bán, lượng nguyên > 0; bỏ dòng gửi lựa chọn rỗng/lượng 0. **Đề xuất UX/UI mới:** giữ giới hạn 1–999 và cảnh báo stock |
| Tạo đơn | Địa chỉ | Không theo API | Max5000; bỏ trống lấy địa chỉ tài khoản, có thể chưa có. Không tự thêm phone/người nhận như dữ liệu giao hàng bắt buộc |
| Tạo thuốc | Tên/giá | Có | Tên 2–200, giá số ≥ 0 |
| Tạo/sửa thuốc | Danh mục/hoạt chất/hãng/hàm lượng/đơn vị/mô tả/URL ảnh | Không ở tạo | Chọn ID thật; max lần lượt160/120/60/30/5000/500 cho các trường chữ; đơn vị mặc định Hộp. Đề xuất kiểm URL ảnh để preview |
| Kho ban đầu/đặt kho | Số tồn | Tạo tùy chọn; đặt kho bắt buộc | Số nguyên ≥ 0; đặt tồn mới, không cộng thêm |
| Danh mục | Tên/mô tả | Tên bắt buộc tạo | Tên 2–120 khi tạo; mô tả ≤ 255; sửa đề xuất giữ min 2 dù API sửa chỉ kiểm max |
| Quản lý đơn | Trạng thái | Có | Chọn enum và chuyển hợp lệ, không nhập tự do |

Form cần lỗi từng trường, giữ dữ liệu phù hợp khi lỗi, loading/disable khi submit. Không xây form sửa hồ sơ/đổi mật khẩu vì chưa API. Sửa thuốc qua API cho phép trường tùy chọn nhưng chưa xóa sạch được nhiều trường bằng null/rỗng; giao diện phải phản ánh dữ liệu trả về, không báo đã xóa giả.

## 9. Những gì phải giữ

- Email/password auth, giữ/gia hạn phiên, logout và quyền USER/ADMIN/PHARMACIST; dữ liệu cá nhân đúng chủ.
- Tìm thuốc, danh mục/chi tiết, giá theo đơn vị và tồn kho, giỏ lưu trên hệ thống.
- Hai hành trình tạo đơn: giỏ thủ công và đơn thuốc AI có xác nhận người dùng.
- Review sửa lượng/chọn ứng viên/bỏ dòng; bỏ thật khỏi mua, không tự chọn thay.
- Tên/giá chốt lúc tạo đơn; tổng cuối theo đơn mua. Giỏ chỉ xóa khi tạo đơn thành công; draft từ quét không sửa giỏ.
- Nháp phải chuyển chờ thanh toán trước pay; chỉ trừ kho khi pay thành công. Chủ đơn không hủy sau trả tiền.
- Order status: **DRAFT → PENDING_PAYMENT → PAID → PROCESSING → COMPLETED**; **CANCELLED** cho đơn được hủy. Giao diện có thể dùng nhãn tiếng Việt nhưng giữ ý nghĩa này.
- Đơn thuốc: **UPLOADED, PROCESSING, PROCESSED, CONFIRMED, FAILED**. Dòng: **MATCHED, PARTIAL_MATCH, NOT_FOUND, CONFIRMED, REJECTED**. Không gộp “đã nhận diện” với “đã xác nhận”.
- Lịch sử, nguồn giỏ/AI, profile chỉ đọc, quyền quản lý và chức năng thuốc/danh mục/kho đã có API.
- Pay hiện chỉ giả lập: có thể thay hình thức UI nhưng không mô tả thành thu tiền thật.

**Các giới hạn cần biết trước tích hợp — không phải yêu cầu giữ lỗi prototype:**

- Scan cần engine OCR hoạt động; ảnh lịch sử chưa có URL phục vụ nhất quán. Không làm UI báo thành công giả hoặc dùng đường dẫn file server làm ảnh mạng.
- API xác nhận từng dòng còn thiếu kiểm sở hữu đầy đủ/ghi nguyên khối; tạo nháp từ quét chưa chống trùng. Cần backend xử lý trước nghiệm thu nhiều tài khoản/retry; frontend không thể sửa bằng layout.
- Khi tạo đơn từ quét, backend có thể giảm/bỏ dòng theo kho; phải hiển thị đơn cuối trước pay. Giá giỏ có thể khác giá chốt đơn.
- Phân trang đơn mua trả tổng chưa chính xác; thống kê chỉ theo dữ liệu đã tải. Thuốc ngừng chưa có danh sách quản lý đầy đủ; chưa upload ảnh thuốc/sửa địa chỉ đơn sau tạo.
- Đổi trạng thái quản lý sang PAID không thay thanh toán; hủy PAID chưa có hoàn tiền/kho. Không đưa các thao tác này vào luồng vận hành như giao dịch thật.
- Xóa đơn thuốc có thể làm mất liên kết nguồn AI trong đơn mua. Chốt cách bảo toàn lịch sử trước bật P2.

## 10. Những gì được thiết kế lại

**Đề xuất UX/UI mới:** toàn bộ layout, màu sắc, typography, icon, card/table, button, navigation, animation, component, responsive và cách sắp xếp/chia nội dung. Không cần copy widget/banner/theme/tab hoặc route prototype.

Designer được tự chọn phong cách nhất quán, dễ đọc và thao tác. Trạng thái cần có text rõ, không chỉ dựa màu; thông tin thiếu/ảnh lỗi có fallback; lỗi mạng khác empty/not-found; action ghi có loading/disabled. Không giữ tài khoản demo, lỗi mở detail, lỗi bỏ dòng hay lỗi nuốt API thành danh sách rỗng.

## 11. Công nghệ bắt buộc

- **Frontend: Flutter + Dart.** Không dùng framework khác để thay frontend này.
- **Database hệ thống: MySQL.** Frontend gọi **backend/API** để đọc/ghi; không mang thông tin kết nối MySQL vào app.
- Dùng dữ liệu và quyền thực; phiên qua access/refresh token. Không đưa password/token thật vào UI, log hoặc tài liệu.
- Project có scaffold Android/iOS/Web/Linux; phạm vi phát hành chưa xác định. Camera/picker/upload và responsive phải phù hợp nền tảng được chọn, không mặc định Web chạy được từ cách dùng file local của prototype.

Tài liệu này giao việc UX/UI và phạm vi chức năng; địa chỉ API/môi trường tích hợp được cấp riêng. Không cần nguồn giao diện cũ để thiết kế.

## 12. Ưu tiên triển khai

| Priority | Nhóm chức năng | Cần hoàn thành |
|---|---|---|
| **P0 — phải có (21)** | F01–F04, F06–F07, F09–F12, F14–F24 | Tài khoản/phiên/logout; catalog/search/detail; giỏ; quét/review/chọn/xác nhận; tạo/lưu/mua tiếp nháp; pay giả lập; list/detail/hủy chưa trả |
| **P1 — quan trọng (10)** | F05, F08, F13, F25, F27–F32 | Profile, filter, clear giỏ, lịch sử quét; đơn/scan quản lý, thuốc/category/kho |
| **P2 — làm sau (1)** | F26 | Xóa đơn thuốc sau khi chốt ảnh hưởng lịch sử/ảnh |

Thứ tự đề xuất: nền tảng UI/API/phiên → catalog/giỏ → quét/review → orders/pay → quản lý → hoàn thiện responsive/loading/empty/error. Trạng thái lỗi và kiểm quyền/kho thuộc nghiệm thu chức năng ngay từ đầu, không để tất cả tới bước polish.

## 13. Tóm tắt giao việc cho Frontend Developer

Bạn sẽ xây lại toàn bộ giao diện **AI Pharmacy bằng Flutter/Dart**. UI hiện tại chỉ là prototype, không cần giữ lại. Hãy thiết kế trải nghiệm mới, dễ dùng và nhất quán, nhưng bảo toàn hai đường mua: chọn thuốc vào giỏ và quét đơn thuốc rồi người dùng kiểm tra/xác nhận trước khi tạo đơn.

Các chức năng P0 gồm đăng ký/đăng nhập/giữ phiên/logout, catalog/tìm/chi tiết thuốc, giỏ, quét/review/chọn ứng viên/bỏ dòng/xác nhận, đơn nháp và mua tiếp, danh sách/chi tiết/hủy chưa trả tiền, thanh toán giả lập. Hỗ trợ tiếp hồ sơ, bộ lọc, lịch sử quét và vùng ADMIN/PHARMACIST cho đơn mua, scans, thuốc, danh mục, kho. Đề xuất 15 màn hình ở mục 3 có thể tổ chức lại nếu UX tốt hơn.

Hiển thị đúng tên/hoạt chất/hàm lượng/đơn vị/giá/kho, dữ liệu AI riêng với sản phẩm đã chọn, trạng thái/lịch sử và giá đã chốt của đơn mua. Không tự quy đổi viên/hộp, mua dòng đã bỏ hoặc coi điểm khớp là bảo đảm điều trị. Nháp phải chuyển chờ thanh toán trước pay; tiền cuối theo đơn mua thực, không theo tạm tính.

Hệ thống dùng **MySQL**; app lấy dữ liệu qua **backend/API**, không kết nối database trực tiếp. Pay hiện không thu tiền thật; profile chưa chỉnh được qua API. Những giới hạn tích hợp nêu ở mục 9 cần được phản ánh và phối hợp xử lý, không che bằng dữ liệu giả.

Bạn được tự do thiết kế lại layout, màu sắc, component và navigation. Hoàn thành khi hai hành trình mua và P0 hoạt động đúng dữ liệu/quyền/trạng thái, draft mua tiếp được, mọi màn API có loading/empty/error phù hợp, thao tác có kết quả trung thực, logout không để lại dữ liệu tài khoản cũ. Người nhận có thể bắt đầu UX/UI từ tài liệu này mà không cần source prototype.
