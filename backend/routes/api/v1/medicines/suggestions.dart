import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/medicines/suggestions?q=...&limit=6 — gợi ý tìm kiếm tức thì cho khách hàng.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return methodNotAllowed();
  }

  final app = context.app;
  final query = context.request.uri.queryParameters;
  final limit = Validator.limitParam(context, fallback: 6, max: 20);
  final search = (query['q'] ?? query['search'])?.trim() ?? '';

  if (search.isEmpty) {
    return paginatedResponse(
      items: const [],
      total: 0,
      page: 1,
      limit: limit,
    );
  }

  final result = await app.medicineRepository.list(
    search: search,
    activeOnly: true,
    page: 1,
    limit: limit,
  );

  return paginatedResponse(
    items: result.items.map((e) => e.toJson()).toList(),
    total: result.total,
    page: 1,
    limit: limit,
  );
}
