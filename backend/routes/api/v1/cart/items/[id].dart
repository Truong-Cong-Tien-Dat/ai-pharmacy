import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// PUT    /api/v1/cart/items/{id} — đổi số lượng (mục 6.5)
/// DELETE /api/v1/cart/items/{id} — xoá sản phẩm khỏi giỏ (mục 6.5)
Future<Response> onRequest(RequestContext context, String id) async {
  final app = context.app;
  final claims = await context.requireCustomer();

  final itemId = int.tryParse(id);
  if (itemId == null || itemId <= 0) {
    throw AppException.badRequest('Id sản phẩm không hợp lệ');
  }

  switch (context.request.method) {
    case HttpMethod.put:
      final body = await Validator.jsonBody(context);
      await app.cartRepository.updateItemQuantity(
        userId: claims.userId,
        itemId: itemId,
        quantity: Validator.requireInt(body, 'quantity', min: 1, max: 999),
      );
      return okResponse(await app.cartRepository.summaryOf(claims.userId));

    case HttpMethod.delete:
      await app.cartRepository.removeItem(
        userId: claims.userId,
        itemId: itemId,
      );
      return okResponse(await app.cartRepository.summaryOf(claims.userId));

    default:
      return methodNotAllowed();
  }
}
