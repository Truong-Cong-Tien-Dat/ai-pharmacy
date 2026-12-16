import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/orders/{id}/report-issue — khách báo cáo chưa nhận hàng / thất thoát.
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

  final body = await Validator.jsonBody(context);
  final reportText = Validator.requireString(
    body,
    'issue_report_text',
    min: 3,
    max: 2000,
  );

  final order = await app.orderService.reportIssue(
    orderId: orderId,
    userId: claims.userId,
    reportText: reportText,
  );
  return okResponse(order.toJson());
}
