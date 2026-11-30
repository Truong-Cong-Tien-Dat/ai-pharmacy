import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/medicines/{id} — chi tiết thuốc (mục 6.3)
/// PUT    /api/v1/medicines/{id} — cập nhật (admin)
/// DELETE /api/v1/medicines/{id} — xoá (admin)
Future<Response> onRequest(RequestContext context, String id) async {
  final app = context.app;
  final medicineId = int.tryParse(id);
  if (medicineId == null || medicineId <= 0) {
    throw AppException.badRequest('Id thuốc không hợp lệ');
  }

  switch (context.request.method) {
    case HttpMethod.get:
      final medicine = await app.medicineRepository.findById(
        medicineId,
        activeOnly: true,
      );
      if (medicine == null) {
        throw AppException.notFound('Không tìm thấy thuốc');
      }
      return okResponse(medicine.toJson());

    case HttpMethod.put:
      final claims = await context.requireAdmin();
      final body = await Validator.jsonBody(context);
      final classification = body['sale_classification']
          ?.toString()
          .toUpperCase();
      if (classification != null &&
          !const ['UNKNOWN', 'OTC', 'RX'].contains(classification)) {
        throw AppException.badRequest(
          'Phân loại thuốc không hợp lệ',
          code: 'INVALID_CLASSIFICATION',
        );
      }
      final source = Validator.optionalString(
        body,
        'classification_source',
        max: 255,
      );
      if (classification != null &&
          classification != 'UNKNOWN' &&
          (source == null || source.isEmpty)) {
        throw AppException.badRequest(
          'Cần nguồn phân loại đã kiểm chứng',
          code: 'CLASSIFICATION_SOURCE_REQUIRED',
        );
      }

      final exists = await app.medicineRepository.findById(medicineId);
      if (exists == null) {
        throw AppException.notFound('Không tìm thấy thuốc');
      }
      final onlineAllowed = body['online_sale_allowed'];
      final limitEnabled = body['purchase_limit_enabled'];
      if ((onlineAllowed != null && onlineAllowed is! bool) ||
          (limitEnabled != null && limitEnabled is! bool)) {
        throw AppException.badRequest(
          'Chính sách bán trực tuyến không hợp lệ',
          code: 'INVALID_PURCHASE_POLICY',
        );
      }
      if (onlineAllowed == true &&
          (classification ?? exists.saleClassification) != 'OTC') {
        throw AppException.badRequest(
          'Chỉ OTC mới có thể bán trực tuyến',
          code: 'RX_ONLINE_PURCHASE_PROHIBITED',
        );
      }
      final maxPurchase = Validator.optionalInt(
        body,
        'max_purchase_quantity',
        min: 1,
      );
      final limitDays = Validator.optionalInt(
        body,
        'purchase_limit_days',
        min: 1,
      );
      if (limitEnabled == true &&
          ((maxPurchase ?? exists.maxPurchaseQuantity) == null ||
              (limitDays ?? exists.purchaseLimitDays) == null)) {
        throw AppException.badRequest(
          'Cần số lượng và chu kỳ giới hạn',
          code: 'INVALID_PURCHASE_POLICY',
        );
      }

      final updated = await app.medicineRepository.update(
        medicineId,
        categoryId: Validator.optionalInt(body, 'category_id'),
        name: Validator.optionalString(body, 'name', max: 200),
        genericName: Validator.optionalString(body, 'generic_name', max: 160),
        brandName: Validator.optionalString(body, 'brand_name', max: 120),
        dosage: Validator.optionalString(body, 'dosage', max: 60),
        unit: Validator.optionalString(body, 'unit', max: 30),
        description: Validator.optionalString(body, 'description'),
        price: Validator.optionalDouble(body, 'price'),
        imageUrl: Validator.optionalString(body, 'image_url', max: 500),
        isActive: body['is_active'] is bool ? body['is_active'] as bool : null,
        saleClassification: classification,
        classificationSource: source,
        classifiedBy: classification == null || classification == 'UNKNOWN'
            ? null
            : claims.userId,
        dosageForm: Validator.optionalString(body, 'dosage_form', max: 80),
        onlineSaleAllowed: onlineAllowed as bool?,
        purchaseLimitEnabled: limitEnabled as bool?,
        maxPurchaseQuantity: maxPurchase,
        purchaseLimitDays: limitDays,
        restrictionReason: Validator.optionalString(
          body,
          'restriction_reason',
          max: 500,
        ),
        policyUpdatedBy: claims.userId,
      );
      return okResponse(updated.toJson());

    case HttpMethod.delete:
      await context.requireAdmin();
      final body = await _safeJson(context);

      // `hard=true` xoá cứng, mặc định xoá mềm (mục 57: Delete/Disable).
      final hard = body['hard'] == true;
      if (hard) {
        await app.medicineRepository.delete(medicineId);
      } else {
        await app.medicineRepository.deactivate(medicineId);
      }
      return okResponse({
        'message': hard ? 'Đã xoá thuốc' : 'Đã ngừng kinh doanh',
      });

    default:
      return methodNotAllowed();
  }
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    final raw = await context.request.json();
    if (raw is Map) return Map<String, dynamic>.from(raw);
  } catch (_) {
    // DELETE thường không có body -> dùng xoá mềm.
  }
  return <String, dynamic>{};
}
