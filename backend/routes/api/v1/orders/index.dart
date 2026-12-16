import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/orders — tạo đơn từ giỏ hàng (mục 37)
/// GET  /api/v1/orders — đơn của tôi (mục 14, mục 6.6)
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;
  final claims = await context.requireCustomer();

  switch (context.request.method) {
    case HttpMethod.post:
      final body = await Validator.jsonBody(context);
      final order = await app.orderService.createFromCart(
        userId: claims.userId,
        recipientName:
            Validator.optionalString(body, 'recipient_name', max: 120),
        recipientPhone: Validator.optionalPhone(body, 'recipient_phone'),
        shippingAddress:
            Validator.optionalString(body, 'shipping_address', max: 255),
        paymentMethod: Validator.optionalString(body, 'payment_method', max: 16),
      );
      return okResponse(order.toJson(), statusCode: HttpStatus.created);

    case HttpMethod.get:
      final query = context.request.uri.queryParameters;
      final page = Validator.pageParam(context);
      final limit = Validator.limitParam(context, fallback: 20, max: 100);
      final status = query['status']?.trim();

      final orders = await app.orderService.listOf(
        claims.userId,
        status: (status == null || status.isEmpty) ? null : status,
        page: page,
        limit: limit,
      );
      final total = await app.orderService.countOf(
        claims.userId,
        status: (status == null || status.isEmpty) ? null : status,
      );

      return paginatedResponse(
        items: orders.map((e) => e.toJson()).toList(),
        total: total,
        page: page,
        limit: limit,
      );

    default:
      return methodNotAllowed();
  }
}
