import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/orders/{id}/pay — thanh toán giả lập (mục 38)
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final claims = await context.requireCustomer();

  final orderId = int.tryParse(id);
  if (orderId == null || orderId <= 0) {
    throw AppException.badRequest('Id đơn hàng không hợp lệ');
  }

  final body = await _safeJson(context);
  final method =
      (Validator.optionalString(body, 'method', max: 32) ?? 'QR').toUpperCase();
  if (method != 'QR' && method != 'MOCK') {
    throw AppException.badRequest(
      'Phương thức thanh toán chưa được hỗ trợ',
      code: 'UNSUPPORTED_PAYMENT_METHOD',
    );
  }

  final result = await app.orderService.pay(
    orderId: orderId,
    userId: claims.userId,
    method: method,
  );

  return okResponse({
    'status': 'SUCCESS',
    'order': result.order.toJson(),
    'payment': result.payment.toJson(),
  });
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    final raw = await context.request.json();
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
  } catch (_) {
    // Cho phép body rỗng khi gọi xác nhận nhanh.
  }
  return <String, dynamic>{};
}
