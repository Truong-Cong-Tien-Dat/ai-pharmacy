import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET  /api/v1/medicines — danh sách + search + filter (mục 31).
/// POST /api/v1/medicines — tạo thuốc (admin, mục 57).
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;

  switch (context.request.method) {
    case HttpMethod.get:
      final query = context.request.uri.queryParameters;
      final page = Validator.pageParam(context);
      final limit = Validator.limitParam(context, fallback: 20, max: 100);
      final search = query['search']?.trim();
      final categoryId = int.tryParse(query['category_id'] ?? '');

      if (query['category_id'] != null && categoryId == null) {
        throw AppException.badRequest('category_id không hợp lệ');
      }

      final result = await app.medicineRepository.list(
        search: (search == null || search.isEmpty) ? null : search,
        categoryId: categoryId,
        inStockOnly: query['in_stock'] == 'true' || query['in_stock'] == '1',
        page: page,
        limit: limit,
      );

      return paginatedResponse(
        items: result.items.map((e) => e.toJson()).toList(),
        total: result.total,
        page: page,
        limit: limit,
      );

    case HttpMethod.post:
      // Chỉ admin/pharmacist được thêm thuốc.
      final claims = await context.requireAdmin();
      final body = await Validator.jsonBody(context);
      final classification = (body['sale_classification'] ?? 'UNKNOWN')
          .toString()
          .toUpperCase();
      if (!const ['UNKNOWN', 'OTC', 'RX'].contains(classification)) {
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
      if (classification != 'UNKNOWN' && (source == null || source.isEmpty)) {
        throw AppException.badRequest(
          'Cần nguồn phân loại đã kiểm chứng',
          code: 'CLASSIFICATION_SOURCE_REQUIRED',
        );
      }
      final onlineAllowed = body['online_sale_allowed'];
      final limitEnabled = body['purchase_limit_enabled'];
      if ((onlineAllowed != null && onlineAllowed is! bool) ||
          (limitEnabled != null && limitEnabled is! bool) ||
          (onlineAllowed == true && classification != 'OTC')) {
        throw AppException.badRequest(
          'Chính sách bán trực tuyến không hợp lệ',
          code: 'INVALID_PURCHASE_POLICY',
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
      if (limitEnabled == true && (maxPurchase == null || limitDays == null)) {
        throw AppException.badRequest(
          'Cần số lượng và chu kỳ giới hạn',
          code: 'INVALID_PURCHASE_POLICY',
        );
      }

      final medicine = await app.medicineRepository.create(
        categoryId: Validator.optionalInt(body, 'category_id'),
        name: Validator.requireString(body, 'name', min: 2, max: 200),
        genericName: Validator.optionalString(body, 'generic_name', max: 160),
        brandName: Validator.optionalString(body, 'brand_name', max: 120),
        dosage: Validator.optionalString(body, 'dosage', max: 60),
        unit: Validator.optionalString(body, 'unit', max: 30) ?? 'Hộp',
        description: Validator.optionalString(body, 'description'),
        price: Validator.requireDouble(body, 'price'),
        imageUrl: Validator.optionalString(body, 'image_url', max: 500),
        stock: Validator.optionalInt(body, 'stock', min: 0) ?? 0,
        saleClassification: classification,
        classificationSource: source,
        classifiedBy: classification == 'UNKNOWN' ? null : claims.userId,
        dosageForm: Validator.optionalString(body, 'dosage_form', max: 80),
        onlineSaleAllowed: onlineAllowed == true,
        purchaseLimitEnabled: limitEnabled == true,
        maxPurchaseQuantity: maxPurchase,
        purchaseLimitDays: limitDays,
        restrictionReason: Validator.optionalString(
          body,
          'restriction_reason',
          max: 500,
        ),
      );

      return okResponse(medicine.toJson(), statusCode: HttpStatus.created);

    default:
      return methodNotAllowed();
  }
}
