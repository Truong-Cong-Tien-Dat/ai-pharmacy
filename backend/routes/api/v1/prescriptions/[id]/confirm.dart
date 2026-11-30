import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/services/prescription_service.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/prescriptions/{id}/confirm — xác nhận kết quả AI (mục 48).
///
/// Bắt buộc có bước này dù match_score = 1.0: AI chỉ đọc đơn, người dùng
/// mới là người quyết định sản phẩm nào được đưa vào đơn.
///
/// Body:
/// ```json
/// {
///   "items": [
///     { "item_id": 1, "medicine_id": 15, "quantity": 20 },
///     { "item_id": 2, "medicine_id": null, "quantity": 0 }
///   ]
/// }
/// ```
/// `medicine_id = null` nghĩa là người dùng bỏ dòng thuốc đó.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final claims = await context.requireCustomer();

  final prescriptionId = int.tryParse(id);
  if (prescriptionId == null || prescriptionId <= 0) {
    throw AppException.badRequest('Id đơn thuốc không hợp lệ');
  }

  final body = await Validator.jsonBody(context);
  final rawItems = body['items'];
  if (rawItems is! List || rawItems.isEmpty) {
    throw AppException.badRequest(
      'Danh sách items không được để trống',
      code: 'EMPTY_CONFIRMATION',
    );
  }

  final inputs = <ConfirmItemInput>[];
  for (final raw in rawItems) {
    if (raw is! Map) {
      throw AppException.badRequest('Mỗi item phải là một object');
    }
    final item = Map<String, dynamic>.from(raw);

    final itemId = item['item_id'];
    final parsedItemId = itemId is int
        ? itemId
        : int.tryParse(itemId?.toString() ?? '');
    if (parsedItemId == null || parsedItemId <= 0) {
      throw AppException.badRequest('item_id không hợp lệ');
    }

    final medicineIdRaw = item['medicine_id'];
    final medicineId = medicineIdRaw == null
        ? null
        : (medicineIdRaw is int
            ? medicineIdRaw
            : int.tryParse(medicineIdRaw.toString()));
    if (medicineIdRaw != null && medicineId == null) {
      throw AppException.badRequest('medicine_id không hợp lệ');
    }

    final quantityRaw = item['quantity'];
    final quantity = quantityRaw is int
        ? quantityRaw
        : (quantityRaw == null ? 0 : int.tryParse(quantityRaw.toString()) ?? 0);

    inputs.add(
      ConfirmItemInput(
        itemId: parsedItemId,
        medicineId: medicineId,
        quantity: medicineId == null ? 0 : quantity,
      ),
    );
  }

  final detail = await app.prescriptionService.confirm(
    prescriptionId: prescriptionId,
    userId: claims.userId,
    items: inputs,
  );

  return okResponse(detail.toJson());
}
