# Cấu hình iOS cho AI Pharmacy

Thêm vào `ios/Runner/Info.plist` các quyền sau **trước khi build iOS**:

```xml
<!-- Bắt buộc: app gọi REST API tới Core Backend -->
<key>NSAppTransportSecurity</key>
<dict>
  <!-- Cho phép gọi HTTP tới backend ở môi trường phát triển.
       KHI ĐƯA LÊN PRODUCTION: xoá khối này và dùng HTTPS. -->
  <key>NSAllowsArbitraryLoads</key>
  <true/>
</dict>

<!-- Mô tả khi app hỏi quyền dùng camera (chụp đơn thuốc, mục 6.4) -->
<key>NSCameraUsageDescription</key>
<string>Cần dùng camera để chụp ảnh đơn thuốc.</string>

<!-- Mô tả khi app hỏi quyền đọc ảnh (chọn ảnh đơn thuốc từ thư viện) -->
<key>NSPhotoLibraryUsageDescription</key>
<string>Cần truy cập thư viện ảnh để chọn ảnh đơn thuốc.</string>
```

## Chạy trên simulator

```bash
flutter run
```

Mặc định `API_BASE_URL` là `http://localhost:8080`, simulator dùng được luôn.

## Chạy trên thiết bị thật

Lấy IP LAN của máy tính rồi truyền vào:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.100:8080
```

Backend cũng phải listen trên `0.0.0.0` (mặc định `dart_frog dev` đã listen
mọi interface).