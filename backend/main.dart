/// Điểm vào của Core Backend API.
///
/// `dart_frog dev` / `dart_frog build` sinh server riêng và gọi hàm [run]
/// được export từ file này. Vì vậy file gốc chỉ cần:
///   1. Cung cấp hàm `run` mà CLI gọi.
///   2. Export `build()` để CLI ghép toàn bộ route vào một handler.
library;

import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/middleware/middleware.dart';
import 'package:dart_frog/dart_frog.dart';

/// Handler gốc cho toàn bộ route.
///
/// CLI bọc handler này vào router theo cấu trúc thư mục `routes/`.
Handler build() {
  // Kiểm tra cấu hình sớm: lỗi thiếu JWT_SECRET lộ ra ngay khi khởi động
  // thay vì chỉ khi có request đầu tiên.
  AppConfig.instance.validate();
  setupLogging();

  return middleware(_notFound);
}

/// Được `dart_frog dev` / `dart_frog build` gọi để mở server.
///
/// Tham số `handler` là router do CLI dựng từ các file trong `routes/`;
/// middleware của ứng dụng được gắn ở đây nên áp dụng cho mọi request.
Future<HttpServer> run(
  Handler handler,
  InternetAddress address,
  int port,
) {
  AppConfig.instance.validate();
  setupLogging();

  // Luôn lắng nghe trên 0.0.0.0 (tất cả IPv4 interfaces) hoặc dual-stack anyIPv6
  // để thiết bị di động cùng mạng LAN truy cập được API & trang quét QR.
  final bindAddress = address.isLoopback ? InternetAddress.anyIPv4 : address;
  return serve(
    middleware(handler),
    bindAddress,
    port,
  );
}

/// Handler mặc định khi không route nào khớp.
Response _notFound(RequestContext context) => Response(
      statusCode: HttpStatus.notFound,
      body: '{"error":{"code":"NOT_FOUND","message":"Không tìm thấy đường dẫn"}}',
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
