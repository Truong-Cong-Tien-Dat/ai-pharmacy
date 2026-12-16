import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/admin/orders — admin xem toàn bộ đơn hàng + lọc trạng thái / sự cố.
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
  final issueStatus = query['issue_status']?.trim().toUpperCase();

  final statusFilter = (status == null || status.isEmpty) ? null : status;
  final issueFilter = (issueStatus == null || issueStatus.isEmpty)
      ? null
      : issueStatus;

  final orders = await app.orderService.listAll(
    status: statusFilter,
    issueStatus: issueFilter,
    page: page,
    limit: limit,
  );
  final total = await app.orderService.countAll(
    status: statusFilter,
    issueStatus: issueFilter,
  );

  return paginatedResponse(
    items: orders.map((e) => e.toJson()).toList(),
    total: total,
    page: page,
    limit: limit,
  );
}
