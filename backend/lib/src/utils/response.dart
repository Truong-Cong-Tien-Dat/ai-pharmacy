/// Lỗi nghiệp vụ và helper trả JSON thống nhất.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:logging/logging.dart';

/// Lỗi có mã HTTP + mã nghiệp vụ để frontend xử lý (mục 50 – error handling).
class AppException implements Exception {
  AppException(
    this.statusCode,
    this.code,
    this.message, {
    this.details,
  });

  factory AppException.badRequest(String message, {String code = 'BAD_REQUEST'}) =>
      AppException(400, code, message);

  factory AppException.unauthorized([String message = 'Chưa đăng nhập']) =>
      AppException(401, 'UNAUTHORIZED', message);

  factory AppException.forbidden([String message = 'Không có quyền truy cập']) =>
      AppException(403, 'FORBIDDEN', message);

  factory AppException.notFound([String message = 'Không tìm thấy dữ liệu']) =>
      AppException(404, 'NOT_FOUND', message);

  factory AppException.conflict(String message, {String code = 'CONFLICT'}) =>
      AppException(409, code, message);

  factory AppException.unprocessable(
    String message, {
    String code = 'UNPROCESSABLE',
    Map<String, dynamic>? details,
  }) => AppException(422, code, message, details: details);

  final int statusCode;

  /// Mã ổn định để client xử lý theo logic, ví dụ `MEDICINE_OUT_OF_STOCK`.
  final String code;
  final String message;
  final Map<String, dynamic>? details;
}

/// Response JSON chuẩn cho toàn bộ API.
Response jsonResponse(
  Object? body, {
  int statusCode = HttpStatus.ok,
  Map<String, String> headers = const {},
}) {
  return Response(
    statusCode: statusCode,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json; charset=utf-8', ...headers},
  );
}

/// Response thành công có envelope `data`.
Response okResponse(Object? data, {int statusCode = HttpStatus.ok}) =>
    jsonResponse({'success': true, 'data': data}, statusCode: statusCode);

/// Response có phân trang (mục 31 – search/filter danh sách thuốc).
Response paginatedResponse({
  required List<Object?> items,
  required int total,
  required int page,
  required int limit,
}) =>
    jsonResponse({
      'success': true,
      'data': items,
      'meta': {
        'total': total,
        'page': page,
        'limit': limit,
        'total_pages': limit <= 0 ? 0 : (total / limit).ceil(),
      },
    });

Response errorResponse(
  int statusCode,
  String code,
  String message, {
  Map<String, dynamic>? details,
}) =>
    jsonResponse(
      {
        'success': false,
        'error': {'code': code, 'message': message, if (details != null) 'details': details},
      },
      statusCode: statusCode,
    );

/// Bọc handler để mọi lỗi trả về đúng format JSON thay vì stack trace.
Future<Response> handleErrors(Future<Response> Function() action) async {
  try {
    return await action();
  } on AppException catch (e) {
    return errorResponse(
      e.statusCode,
      e.code,
      e.message,
      details: e.details,
    );
  } on FormatException {
    return errorResponse(400, 'INVALID_JSON', 'Dữ liệu gửi lên không hợp lệ');
  } on FileSystemException {
    return errorResponse(500, 'STORAGE_ERROR', 'Lỗi khi lưu trữ tệp');
  } on TimeoutException {
    return errorResponse(504, 'TIMEOUT', 'Yêu cầu quá thời gian chờ');
  } catch (e, stack) {
    // Ghi thẳng ra stderr thay vì chỉ qua Logger: nếu logging chưa được khởi
    // tạo (server chạy đường không qua build()), Logger sẽ im lặng và lỗi bị
    // bỏ sót — rất khó chẩn đoán trên server thật.
    stderr.writeln('[api] Lỗi không xác định: $e');
    stderr.writeln(stack);
    Logger('ai_pharmacy').severe('Lỗi không xác định: $e', e, stack);

    return errorResponse(500, 'INTERNAL_ERROR', 'Lỗi máy chủ, vui lòng thử lại');
  }
}

/// Middleware bắt lỗi cho toàn bộ request.
///
/// Đặt ở tầng middleware (thay vì bọc tay từng route) để không route nào
/// có thể vô tình trả về stack trace hoặc HTML thay vì JSON — frontend luôn
/// cần parse được body để hiển thị thông báo lỗi (mục 50).
Handler errorHandler(Handler handler) {
  // `handler(context)` trả FutureOr<Response>; await để ép về Future<Response>
  // rồi đưa vào handleErrors để mọi lỗi đều ra JSON.
  return (context) => handleErrors(() async => await handler(context));
}

/// 405 cho sai HTTP method.
Response methodNotAllowed([String message = 'Phương thức không được hỗ trợ']) =>
    errorResponse(405, 'METHOD_NOT_ALLOWED', message);
