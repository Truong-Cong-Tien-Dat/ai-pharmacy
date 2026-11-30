import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/cart — giỏ hàng của user (mục 36)
/// POST   /api/v1/cart/items — thêm thuốc vào giỏ (mục 36)
/// DELETE /api/v1/cart — xoá toàn bộ giỏ
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;
  final claims = await context.requireCustomer();

  switch (context.request.method) {
    case HttpMethod.get:
      return okResponse(await app.cartRepository.summaryOf(claims.userId));

    case HttpMethod.post:
      final body = await Validator.jsonBody(context);
      await app.cartRepository.addItem(
        userId: claims.userId,
        medicineId: Validator.requireInt(body, 'medicine_id'),
        quantity: Validator.optionalInt(body, 'quantity', min: 1, max: 999) ?? 1,
      );
      return okResponse(
        await app.cartRepository.summaryOf(claims.userId),
        statusCode: HttpStatus.created,
      );

    case HttpMethod.delete:
      await app.cartRepository.clear(claims.userId);
      return okResponse({'message': 'Đã xoá giỏ hàng'});

    default:
      return methodNotAllowed();
  }
}
