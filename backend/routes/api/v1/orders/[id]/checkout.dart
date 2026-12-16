import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/orders/{id}/checkout — xác nhận phương thức thanh toán (QR / COD)
/// cho đơn nháp hoặc đơn chờ thanh toán.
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
  final paymentMethod = Validator.optionalString(body, 'payment_method', max: 16);
  final recipientName =
      Validator.optionalString(body, 'recipient_name', max: 120);
  final recipientPhone = Validator.optionalPhone(body, 'recipient_phone');
  final shippingAddress =
      Validator.optionalString(body, 'shipping_address', max: 255);

  final order = await app.orderService.checkoutDraft(
    orderId,
    claims.userId,
    paymentMethod: paymentMethod,
    recipientName: recipientName,
    recipientPhone: recipientPhone,
    shippingAddress: shippingAddress,
  );
  return okResponse(order.toJson());
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    final raw = await context.request.json();
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
  } catch (_) {
    // Cho phép body rỗng để tương thích mặc định QR.
  }
  return <String, dynamic>{};
}
