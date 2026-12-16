import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/inventory/{medicine_id} — tồn kho của một thuốc (mục 33)
/// PUT /api/v1/inventory/{medicine_id} — cập nhật tồn kho (admin, mục 57)
Future<Response> onRequest(RequestContext context, String medicineId) async {
  final app = context.app;
  final id = int.tryParse(medicineId);
  if (id == null || id <= 0) {
    throw AppException.badRequest('Id thuốc không hợp lệ');
  }

  final medicine = await app.medicineRepository.findById(id);
  if (medicine == null) {
    throw AppException.notFound('Không tìm thấy thuốc');
  }

  switch (context.request.method) {
    case HttpMethod.get:
      return okResponse({
        'medicine_id': id,
        'medicine_name': medicine.name,
        'unit': medicine.unit,
        'packaging_spec': medicine.packagingSpec,
        'image_url': medicine.imageUrl,
        'quantity': medicine.stock,
        'in_stock': medicine.stock > 0,
      });

    case HttpMethod.put:
      await context.requireAdmin();
      final body = await Validator.jsonBody(context);
      final quantity = Validator.requireInt(body, 'quantity', min: 0);

      final updated = await app.medicineRepository.upsertStock(id, quantity);
      return okResponse({
        'medicine_id': id,
        'medicine_name': medicine.name,
        'unit': medicine.unit,
        'packaging_spec': medicine.packagingSpec,
        'image_url': medicine.imageUrl,
        'quantity': updated,
        'in_stock': updated > 0,
      });

    default:
      return methodNotAllowed();
  }
}
