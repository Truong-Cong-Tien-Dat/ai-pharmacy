/// Trình dựng HTML di động cho cổng thanh toán QR công khai `/pay/qr/{code}`.
library;

import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';

const _escape = HtmlEscape(HtmlEscapeMode.element);

String formatVnd(double amount) {
  final rounded = amount.round();
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    if (i > 0 && posFromRight % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  final prefix = rounded < 0 ? '-' : '';
  return '$prefix$buf đ';
}

Response htmlResponse(String html, {int statusCode = 200}) {
  return Response(
    statusCode: statusCode,
    body: html,
    headers: const {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': 'no-store, no-cache, must-revalidate',
    },
  );
}

String renderQrCheckoutPage({
  required String transactionCode,
  required String orderNo,
  required double amount,
  String? customerName,
  int itemCount = 0,
}) {
  final code = _escape.convert(transactionCode);
  final order = _escape.convert(orderNo);
  final customer = customerName == null || customerName.trim().isEmpty
      ? null
      : _escape.convert(customerName.trim());
  final vnd = _escape.convert(formatVnd(amount));

  return _layout(
    title: 'AI Pharmacy Pay · $order',
    accentBg: '#2563EB',
    body: '''
      <div class="header">
        <div class="brand">AI Pharmacy Pay</div>
        <div class="sub">Cổng xác nhận thanh toán QR nội bộ</div>
      </div>
      <div class="card">
        <div class="badge pending">Chờ xác nhận thanh toán</div>
        <div class="amount-label">Số tiền thanh toán</div>
        <div class="amount">$vnd</div>
        <div class="rows">
          <div class="row"><span>Đơn vị nhận</span><strong>Nhà thuốc AI Pharmacy</strong></div>
          <div class="row"><span>Mã đơn hàng</span><strong>$order</strong></div>
          <div class="row"><span>Mã giao dịch</span><strong class="mono">$code</strong></div>
          ${customer != null ? '<div class="row"><span>Khách hàng</span><strong>$customer</strong></div>' : ''}
          ${itemCount > 0 ? '<div class="row"><span>Số sản phẩm</span><strong>$itemCount sản phẩm</strong></div>' : ''}
        </div>
        <form method="POST" action="/pay/qr/${Uri.encodeComponent(transactionCode)}/confirm">
          <button type="submit" class="btn-primary">Xác nhận thanh toán</button>
        </form>
        <p class="hint">Giao dịch giả lập trên môi trường thử nghiệm đồ án — không trừ tiền ngân hàng thật.</p>
      </div>
    ''',
  );
}

String renderQrSuccessPage({
  required String transactionCode,
  required String orderNo,
  required double amount,
  bool alreadyPaid = false,
}) {
  final code = _escape.convert(transactionCode);
  final order = _escape.convert(orderNo);
  final vnd = _escape.convert(formatVnd(amount));
  final subtitle = alreadyPaid
      ? 'Giao dịch này đã được xác nhận trước đó. Hệ thống đã giữ nguyên trạng thái đơn hàng và không trừ kho lại.'
      : 'Đơn hàng đã chuyển sang trạng thái Chờ xác nhận. Màn hình máy tính sẽ tự cập nhật ngay.';

  return _layout(
    title: 'Thanh toán thành công · $order',
    accentBg: '#059669',
    body: '''
      <div class="header success">
        <div class="check-circle">✓</div>
        <div class="brand">Thanh toán thành công!</div>
        <div class="sub">AI Pharmacy Pay</div>
      </div>
      <div class="card">
        <div class="badge success">Đã thanh toán</div>
        <div class="amount-label">Số tiền đã thanh toán</div>
        <div class="amount success-text">$vnd</div>
        <p class="message">$subtitle</p>
        <div class="rows">
          <div class="row"><span>Đơn vị nhận</span><strong>Nhà thuốc AI Pharmacy</strong></div>
          <div class="row"><span>Mã đơn hàng</span><strong>$order</strong></div>
          <div class="row"><span>Mã giao dịch</span><strong class="mono">$code</strong></div>
          <div class="row"><span>Trạng thái đơn</span><strong>Chờ xác nhận</strong></div>
        </div>
        <div class="done-note">Bạn có thể đóng trang này trên điện thoại.</div>
      </div>
    ''',
  );
}

String renderQrErrorPage({
  required String title,
  required String message,
  String? transactionCode,
}) {
  final safeTitle = _escape.convert(title);
  final safeMsg = _escape.convert(message);
  final safeCode = transactionCode == null
      ? null
      : _escape.convert(transactionCode);

  return _layout(
    title: safeTitle,
    accentBg: '#DC2626',
    body: '''
      <div class="header error">
        <div class="brand">$safeTitle</div>
        <div class="sub">AI Pharmacy Pay</div>
      </div>
      <div class="card">
        <div class="badge error">Không thể thanh toán</div>
        <p class="message">$safeMsg</p>
        ${safeCode != null ? '<div class="rows"><div class="row"><span>Mã giao dịch</span><strong class="mono">$safeCode</strong></div></div>' : ''}
      </div>
    ''',
  );
}

String _layout({
  required String title,
  required String accentBg,
  required String body,
}) {
  return '''<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1" />
  <title>${_escape.convert(title)}</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: #F1F5F9;
      color: #0F172A;
      min-height: 100vh;
      display: flex;
      justify-content: center;
      align-items: flex-start;
      padding: 20px 14px 40px;
    }
    .shell { width: 100%; max-width: 440px; }
    .header {
      background: $accentBg;
      color: #FFFFFF;
      border-radius: 20px 20px 0 0;
      padding: 26px 20px 24px;
      text-align: center;
    }
    .header.success { background: linear-gradient(135deg, #059669, #10B981); }
    .header.error { background: linear-gradient(135deg, #DC2626, #EF4444); }
    .check-circle {
      width: 56px; height: 56px;
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.22);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-size: 30px;
      font-weight: 800;
      margin-bottom: 10px;
    }
    .brand { font-size: 20px; font-weight: 700; letter-spacing: -0.2px; }
    .sub { font-size: 13px; opacity: 0.9; margin-top: 4px; }
    .card {
      background: #FFFFFF;
      border-radius: 0 0 20px 20px;
      padding: 22px 18px 24px;
      box-shadow: 0 12px 30px rgba(15, 23, 42, 0.08);
    }
    .badge {
      display: inline-block;
      padding: 6px 12px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 700;
      margin-bottom: 14px;
    }
    .badge.pending { background: #EFF6FF; color: #1E40AF; }
    .badge.success { background: #ECFDF5; color: #047857; }
    .badge.error { background: #FEF2F2; color: #B91C1C; }
    .amount-label { font-size: 13px; color: #64748B; }
    .amount { font-size: 32px; font-weight: 800; color: #1E40AF; margin: 4px 0 18px; }
    .success-text { color: #059669; }
    .message { font-size: 14px; line-height: 1.5; color: #334155; margin-bottom: 18px; }
    .rows {
      border: 1px solid #E2E8F0;
      border-radius: 14px;
      padding: 6px 14px;
      background: #F8FAFC;
      margin-bottom: 20px;
    }
    .row {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
      padding: 11px 0;
      border-bottom: 1px solid #E2E8F0;
      font-size: 14px;
    }
    .row:last-child { border-bottom: none; }
    .row span { color: #64748B; flex-shrink: 0; }
    .row strong { color: #0F172A; text-align: right; word-break: break-word; }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 12px; }
    .btn-primary {
      width: 100%;
      border: none;
      border-radius: 14px;
      padding: 16px 20px;
      font-size: 16px;
      font-weight: 700;
      color: #FFFFFF;
      background: linear-gradient(135deg, #2563EB, #1E40AF);
      cursor: pointer;
      box-shadow: 0 8px 18px rgba(37, 99, 235, 0.25);
    }
    .btn-primary:active { transform: scale(0.99); }
    .hint {
      margin-top: 14px;
      font-size: 12px;
      line-height: 1.45;
      color: #64748B;
      text-align: center;
    }
    .done-note {
      text-align: center;
      font-size: 13px;
      font-weight: 600;
      color: #059669;
      padding: 12px;
      border-radius: 12px;
      background: #ECFDF5;
    }
  </style>
</head>
<body>
  <main class="shell">
    $body
  </main>
</body>
</html>''';
}
