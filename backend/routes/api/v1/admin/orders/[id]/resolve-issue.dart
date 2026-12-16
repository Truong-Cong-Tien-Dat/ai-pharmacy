import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// PATCH /api/v1/admin/orders/{id}/resolve-issue — admin xác nhận đã xử lý sự cố.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.patch) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final orderId = int.tryParse(id);
  if (orderId == null || orderId <= 0) {
    throw AppException.badRequest('Id đơn hàng không hợp lệ');
  }

  final order = await app.orderService.resolveIssue(orderId: orderId);
  return okResponse(order.toJson());
}
