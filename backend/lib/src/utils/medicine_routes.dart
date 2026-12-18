/// Shared request handlers for medicine & admin medicine CRUD routes.
library;

import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

import '../middleware/context.dart';
import 'response.dart';
import 'validator.dart';

/// Shared handler for `GET`/`POST` on `/api/v1/medicines` and `/api/v1/admin/medicines`.
Future<Response> handleMedicinesCollection(
  RequestContext context, {
  bool requireAdminOnGet = false,
}) async {
  final app = context.app;

  switch (context.request.method) {
    case HttpMethod.get:
      if (requireAdminOnGet) {
        await context.requireAdmin();
      }
      final query = context.request.uri.queryParameters;
      final page = Validator.pageParam(context);
      final limit = Validator.limitParam(context, fallback: 20, max: 100);
      final search = (query['q'] ?? query['search'])?.trim();
      final categoryId = int.tryParse(query['category_id'] ?? '');

      if (query['category_id'] != null && categoryId == null) {
        throw AppException.badRequest('category_id không hợp lệ');
      }

      final result = await app.medicineRepository.list(
        search: (search == null || search.isEmpty) ? null : search,
        categoryId: categoryId,
        inStockOnly: query['in_stock'] == 'true' || query['in_stock'] == '1',
        activeOnly: !requireAdminOnGet,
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
        packagingSpec: Validator.optionalString(body, 'packaging_spec', max: 120),
        unitsPerPack: Validator.optionalInt(body, 'units_per_pack', min: 1),
        blistersPerPack:
            Validator.optionalInt(body, 'blisters_per_pack', min: 1),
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

/// Shared handler for `GET`/`PUT`/`PATCH`/`DELETE` on single medicine endpoints.
Future<Response> handleMedicineItem(
  RequestContext context,
  String id, {
  bool requireAdminOnGet = false,
}) async {
  final app = context.app;
  final medicineId = int.tryParse(id);
  if (medicineId == null || medicineId <= 0) {
    throw AppException.badRequest('Id thuốc không hợp lệ');
  }

  switch (context.request.method) {
    case HttpMethod.get:
      if (requireAdminOnGet) {
        await context.requireAdmin();
      }
      final medicine = await app.medicineRepository.findById(
        medicineId,
        activeOnly: !requireAdminOnGet,
      );
      if (medicine == null) {
        throw AppException.notFound('Không tìm thấy thuốc');
      }
      return okResponse(medicine.toJson());

    case HttpMethod.put:
    case HttpMethod.patch:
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

      final hasPackagingSpec = body.containsKey('packaging_spec');
      final packagingSpec = Validator.optionalString(
        body,
        'packaging_spec',
        max: 120,
      );
      final hasUnitsPerPack = body.containsKey('units_per_pack');
      final unitsPerPack = Validator.optionalInt(body, 'units_per_pack', min: 1);
      final hasBlistersPerPack = body.containsKey('blisters_per_pack');
      final blistersPerPack = Validator.optionalInt(
        body,
        'blisters_per_pack',
        min: 1,
      );
      final hasImageUrl = body.containsKey('image_url');
      final imageUrl = Validator.optionalString(body, 'image_url', max: 500);

      final updated = await app.medicineRepository.update(
        medicineId,
        categoryId: Validator.optionalInt(body, 'category_id'),
        name: Validator.optionalString(body, 'name', max: 200),
        genericName: Validator.optionalString(body, 'generic_name', max: 160),
        brandName: Validator.optionalString(body, 'brand_name', max: 120),
        dosage: Validator.optionalString(body, 'dosage', max: 60),
        unit: Validator.optionalString(body, 'unit', max: 30),
        packagingSpec: packagingSpec,
        clearPackagingSpec: hasPackagingSpec && packagingSpec == null,
        unitsPerPack: unitsPerPack,
        clearUnitsPerPack: hasUnitsPerPack && unitsPerPack == null,
        blistersPerPack: blistersPerPack,
        clearBlistersPerPack: hasBlistersPerPack && blistersPerPack == null,
        description: Validator.optionalString(body, 'description'),
        price: Validator.optionalDouble(body, 'price'),
        imageUrl: imageUrl,
        clearImageUrl: hasImageUrl && imageUrl == null,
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
  } catch (_) {}
  return <String, dynamic>{};
}
