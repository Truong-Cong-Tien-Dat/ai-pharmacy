import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/utils/qr_payment_html.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /pay/qr/{code} — Trang thanh toán di động public (không cần JWT).
Future<Response> onRequest(RequestContext context, String code) async {
  if (context.request.method != HttpMethod.get) {
    return htmlResponse(
      renderQrErrorPage(
        title: 'Phương thức không hợp lệ',
        message: 'Vui lòng mở trang này bằng trình duyệt di động.',
        transactionCode: code,
      ),
      statusCode: HttpStatus.methodNotAllowed,
    );
  }

  final txCode = Uri.decodeComponent(code).trim();
  final details = await context.app.orderService.findQrPaymentByCode(txCode);
  if (details == null) {
    return htmlResponse(
      renderQrErrorPage(
        title: 'Không tìm thấy giao dịch',
        message: 'Mã QR thanh toán không tồn tại hoặc đã hết hạn.',
        transactionCode: txCode,
      ),
      statusCode: HttpStatus.notFound,
    );
  }

  final order = details.order;
  final payment = details.payment;

  if (payment.status == PaymentStatus.success ||
      order.status == OrderStatus.pendingConfirmation ||
      order.status == OrderStatus.preparing ||
      order.status == OrderStatus.shipping ||
      order.status == OrderStatus.delivered) {
    return htmlResponse(
      renderQrSuccessPage(
        transactionCode: txCode,
        orderNo: order.orderNo,
        amount: order.totalAmount,
        alreadyPaid: true,
      ),
    );
  }

  if (payment.status == PaymentStatus.failed ||
      order.status == OrderStatus.cancelled ||
      order.status != OrderStatus.pendingPayment) {
    return htmlResponse(
      renderQrErrorPage(
        title: 'Giao dịch đã đóng',
        message: 'Đơn hàng ${order.orderNo} đã bị huỷ hoặc không còn chờ thanh toán.',
        transactionCode: txCode,
      ),
      statusCode: HttpStatus.conflict,
    );
  }

  return htmlResponse(
    renderQrCheckoutPage(
      transactionCode: txCode,
      orderNo: order.orderNo,
      amount: order.totalAmount,
      customerName: details.customerName,
      itemCount: order.items.length,
    ),
  );
}
