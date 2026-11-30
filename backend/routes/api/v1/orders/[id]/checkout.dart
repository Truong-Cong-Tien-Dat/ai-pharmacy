import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/orders/{id}/checkout — chuyển draft -> PENDING_PAYMENT.
///
/// Tương đương nút "Mua ngay" trên màn hình kết quả AI (mục 55).
/// Không có trong tài liệu nhưng cần để tách rõ 2 bước:
/// tạo draft -> chuyển sang chờ thanh toán -> thanh toán.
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

  final order = await app.orderService.checkoutDraft(orderId, claims.userId);
  return okResponse(order.toJson());
}
