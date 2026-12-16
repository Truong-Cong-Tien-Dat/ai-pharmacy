import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/prescriptions/{id}/create-order — tạo draft order (mục 13).
///
/// Đây là bước 11 trong luồng mục 54: sau khi user xác nhận, đơn được tạo
/// ở trạng thái DRAFT. Từ đó user chọn "Mua ngay" hoặc để trong My Orders.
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

  final body = await _safeJson(context);

  final order = await app.orderService.createFromPrescription(
    prescriptionId: prescriptionId,
    userId: claims.userId,
    recipientName: Validator.optionalString(body, 'recipient_name', max: 120),
    recipientPhone: Validator.optionalPhone(body, 'recipient_phone'),
    shippingAddress:
        Validator.optionalString(body, 'shipping_address', max: 255),
  );

  return okResponse(order.toJson(), statusCode: HttpStatus.created);
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    return await Validator.jsonBody(context);
  } on FormatException {
    return <String, dynamic>{};
  }
}
