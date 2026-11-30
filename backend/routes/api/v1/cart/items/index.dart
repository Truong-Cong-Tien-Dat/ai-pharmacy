import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/cart/items — thêm thuốc vào giỏ (mục 36, mục 6.5)
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final claims = await context.requireCustomer();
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
}
