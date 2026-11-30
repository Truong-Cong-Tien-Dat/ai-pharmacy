import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/categories/{id}
/// PUT    /api/v1/categories/{id}  (admin)
/// DELETE /api/v1/categories/{id}  (admin, mục 57)
Future<Response> onRequest(RequestContext context, String id) async {
  final app = context.app;
  final categoryId = int.tryParse(id);
  if (categoryId == null || categoryId <= 0) {
    throw AppException.badRequest('Id danh mục không hợp lệ');
  }

  switch (context.request.method) {
    case HttpMethod.get:
      final category = await app.categoryRepository.findById(categoryId);
      if (category == null) {
        throw AppException.notFound('Không tìm thấy danh mục');
      }
      return okResponse(category.toJson());

    case HttpMethod.put:
      await context.requireAdmin();
      final body = await Validator.jsonBody(context);

      final updated = await app.categoryRepository.update(
        categoryId,
        name: Validator.optionalString(body, 'name', max: 120),
        description: Validator.optionalString(body, 'description', max: 255),
      );
      return okResponse(updated.toJson());

    case HttpMethod.delete:
      await context.requireAdmin();
      // Repository ném AppException 409 nếu còn thuốc thuộc danh mục.
      await app.categoryRepository.delete(categoryId);
      return okResponse({'message': 'Đã xoá danh mục'});

    default:
      return methodNotAllowed();
  }
}
