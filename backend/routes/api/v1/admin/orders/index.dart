import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/admin/orders — admin xem toàn bộ đơn hàng (mục 57).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final query = context.request.uri.queryParameters;
  final page = Validator.pageParam(context);
  final limit = Validator.limitParam(context, fallback: 20, max: 100);
  final status = query['status']?.trim();

  final orders = await app.orderService.listAll(
    status: (status == null || status.isEmpty) ? null : status,
    page: page,
    limit: limit,
  );

  return paginatedResponse(
    items: orders.map((e) => e.toJson()).toList(),
    total: orders.length,
    page: page,
    limit: limit,
  );
}
