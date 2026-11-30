import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/services/purchase_policy.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// Buyer-specific read-only hint. All purchase writes recheck independently.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed();
  final claims = await context.requireCustomer();
  final medicineId = int.tryParse(id);
  final quantity = int.tryParse(
    context.request.uri.queryParameters['quantity'] ?? '1',
  );
  if (medicineId == null || medicineId <= 0 ||
      quantity == null || quantity <= 0 || quantity > 999) {
    throw AppException.badRequest(
      'Id thuốc hoặc số lượng không hợp lệ',
      code: 'INVALID_QUANTITY',
    );
  }
  final result = await PurchasePolicy.inspect(
    context.app.db,
    userId: claims.userId,
    medicineId: medicineId,
    quantity: quantity,
  );
  return okResponse(result);
}
