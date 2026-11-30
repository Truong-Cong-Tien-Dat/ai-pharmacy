import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET  /api/v1/categories — danh sách danh mục (mục 32)
/// POST /api/v1/categories — tạo danh mục (admin, mục 57)
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;

  switch (context.request.method) {
    case HttpMethod.get:
      final categories = await app.categoryRepository.list();
      return okResponse(categories.map((e) => e.toJson()).toList());

    case HttpMethod.post:
      await context.requireAdmin();
      final body = await Validator.jsonBody(context);

      final category = await app.categoryRepository.create(
        name: Validator.requireString(body, 'name', min: 2, max: 120),
        description: Validator.optionalString(body, 'description', max: 255),
      );
      return okResponse(category.toJson(), statusCode: HttpStatus.created);

    default:
      return methodNotAllowed();
  }
}
