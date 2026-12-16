import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// PATCH /api/v1/orders/{id}/recipient — cập nhật thông tin người nhận cho đơn DRAFT.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.patch) {
    return methodNotAllowed();
  }

  final app = context.app;
  final claims = await context.requireCustomer();

  final orderId = int.tryParse(id);
  if (orderId == null || orderId <= 0) {
    throw AppException.badRequest('Id đơn hàng không hợp lệ');
  }

  final body = await Validator.jsonBody(context);
  final recipientName =
      Validator.optionalString(body, 'recipient_name', max: 120);
  final recipientPhone = Validator.optionalPhone(body, 'recipient_phone');
  final shippingAddress =
      Validator.optionalString(body, 'shipping_address', max: 255);

  final order = await app.orderService.updateDraftRecipient(
    orderId: orderId,
    userId: claims.userId,
    recipientName: recipientName,
    hasRecipientName: body.containsKey('recipient_name'),
    recipientPhone: recipientPhone,
    hasRecipientPhone: body.containsKey('recipient_phone'),
    shippingAddress: shippingAddress,
    hasShippingAddress: body.containsKey('shipping_address'),
  );
  return okResponse(order.toJson());
}
