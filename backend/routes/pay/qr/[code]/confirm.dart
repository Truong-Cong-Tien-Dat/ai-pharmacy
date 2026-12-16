import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/utils/qr_payment_html.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /pay/qr/{code}/confirm — Xác nhận thanh toán QR từ điện thoại (public, idempotent).
Future<Response> onRequest(RequestContext context, String code) async {
  final txCode = Uri.decodeComponent(code).trim();

  if (context.request.method == HttpMethod.get) {
    final details = await context.app.orderService.findQrPaymentByCode(txCode);
    if (details != null && details.payment.status == PaymentStatus.success) {
      return htmlResponse(
        renderQrSuccessPage(
          transactionCode: txCode,
          orderNo: details.order.orderNo,
          amount: details.order.totalAmount,
          alreadyPaid: true,
        ),
      );
    }
    return Response(
      statusCode: HttpStatus.found,
      headers: {'location': '/pay/qr/${Uri.encodeComponent(txCode)}'},
    );
  }

  if (context.request.method != HttpMethod.post) {
    return htmlResponse(
      renderQrErrorPage(
        title: 'Phương thức không hợp lệ',
        message: 'Yêu cầu xác nhận phải sử dụng POST.',
        transactionCode: txCode,
      ),
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  try {
    final result = await context.app.orderService.payQrByCode(txCode);
    return htmlResponse(
      renderQrSuccessPage(
        transactionCode: txCode,
        orderNo: result.order.orderNo,
        amount: result.order.totalAmount,
        alreadyPaid: result.alreadyPaid,
      ),
    );
  } on AppException catch (e) {
    return htmlResponse(
      renderQrErrorPage(
        title: 'Không thể thanh toán',
        message: e.message,
        transactionCode: txCode,
      ),
      statusCode: e.statusCode,
    );
  }
}
