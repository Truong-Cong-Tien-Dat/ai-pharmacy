import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// PUT /api/v1/admin/orders/{id}/status — admin cập nhật trạng thái (mục 57).
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.put) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final orderId = int.tryParse(id);
  if (orderId == null || orderId <= 0) {
    throw AppException.badRequest('Id đơn hàng không hợp lệ');
  }

  final body = await Validator.jsonBody(context);
  final status = Validator.requireString(
    body,
    'status',
    max: 32,
  ).toUpperCase();

  // Chặn status không thuộc enum để trả lỗi rõ ràng thay vì nuốt im lặng.
  final valid = OrderStatus.values.map((e) => e.value).toList();
  if (!valid.contains(status)) {
    throw AppException.badRequest(
      'Trạng thái không hợp lệ. Chỉ nhận: ${valid.join(', ')}',
      code: 'INVALID_STATUS',
    );
  }

  final order = await app.orderService.updateStatus(
    orderId: orderId,
    status: status,
  );
  return okResponse(order.toJson());
}
