import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/admin/inventory — danh sách tồn kho kèm thông tin và ảnh thuốc.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final query = context.request.uri.queryParameters;
  final page = Validator.pageParam(context);
  final limit = Validator.limitParam(context, fallback: 50, max: 100);
  final search = (query['q'] ?? query['search'])?.trim();

  final result = await app.medicineRepository.listInventory(
    search: (search == null || search.isEmpty) ? null : search,
    activeOnly: false,
    page: page,
    limit: limit,
  );

  return paginatedResponse(
    items: result.items
        .map(
          (m) => {
            ...m.toJson(),
            'medicine_id': m.id,
            'medicine_name': m.name,
            'quantity': m.stock,
          },
        )
        .toList(),
    total: result.total,
    page: page,
    limit: limit,
  );
}
