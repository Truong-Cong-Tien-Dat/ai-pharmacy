import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/orders/{id} — chi tiết đơn (mục 6.6)
/// PUT    /api/v1/orders/{id} — cập nhật trạng thái (admin hoặc huỷ)
/// DELETE /api/v1/orders/{id} — huỷ đơn
Future<Response> onRequest(RequestContext context, String id) async {
  final app = context.app;
  final claims = await context.requireAuth();

  final orderId = int.tryParse(id);
  if (orderId == null || orderId <= 0) {
    throw AppException.badRequest('Id đơn hàng không hợp lệ');
  }

  final isAdmin = UserRole.fromValue(claims.role).canManage;

  switch (context.request.method) {
    case HttpMethod.get:
      final order = await app.orderService.findById(
        orderId,
        // Admin xem được mọi đơn, user chỉ xem đơn của mình.
        userId: isAdmin ? null : claims.userId,
      );
      if (order == null) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      return okResponse(order.toJson());

    case HttpMethod.put:
      final body = await _safeJson(context);
      final status = (body['status'] as String?)?.trim();

      if (isAdmin && status != null) {
        final order = await app.orderService.updateStatus(
          orderId: orderId,
          status: status,
        );
        return okResponse(order.toJson());
      }

      // User chỉ được huỷ đơn của mình.
      if (status != null && status != OrderStatus.cancelled.value) {
        throw AppException.forbidden('Bạn không có quyền đổi trạng thái đơn');
      }
      final order = await app.orderService.cancel(orderId, claims.userId);
      return okResponse(order.toJson());

    case HttpMethod.delete:
      final order = await app.orderService.cancel(orderId, claims.userId);
      return okResponse(order.toJson());

    default:
      return methodNotAllowed();
  }
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    final raw = await context.request.json();
    if (raw is Map) return Map<String, dynamic>.from(raw);
  } catch (_) {
    // Body rỗng -> huỷ đơn.
  }
  return <String, dynamic>{};
}
