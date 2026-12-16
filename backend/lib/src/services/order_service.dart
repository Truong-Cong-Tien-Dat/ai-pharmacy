/// Đơn hàng & thanh toán (QR, COD, theo dõi 4 bước, báo cáo sự cố).
///
/// Nguyên tắc:
/// - Luôn chốt medicine_name/unit_price tại thời điểm tạo order (mục 26).
/// - COD: kiểm tra & trừ tồn kho ngay khi đặt đơn (chờ xác nhận), hoàn kho nếu huỷ.
/// - QR: giữ trạng thái PENDING_PAYMENT, chỉ trừ kho khi xác nhận thanh toán QR.
library;

import 'dart:math';

import '../config/app_config.dart';
import '../db/database.dart';
import '../models/enums.dart';
import '../models/models.dart';
import '../utils/network.dart';
import '../utils/response.dart';
import 'purchase_policy.dart';

/// Dòng hàng sẽ đưa vào đơn.
class OrderLineInput {
  const OrderLineInput({
    required this.medicineId,
    required this.quantity,
    this.unitPriceOverride,
  });

  final int medicineId;
  final int quantity;

  /// Chỉ dùng khi muốn giữ giá đã chốt sẵn (draft từ đơn thuốc).
  final double? unitPriceOverride;
}

class QrPaymentDetails {
  const QrPaymentDetails({
    required this.order,
    required this.payment,
    required this.customerName,
  });

  final Order order;
  final Payment payment;
  final String? customerName;
}

class OrderService {
  OrderService(
    this._db, {
    AppConfig? config,
    Future<String> Function()? resolveBaseUrl,
  }) : _config = config,
       _resolveBaseUrl = resolveBaseUrl;

  final Database _db;
  final AppConfig? _config;
  final Future<String> Function()? _resolveBaseUrl;

  static const _orderColumns = '''
    o.id, o.user_id, o.prescription_id, o.status, o.total_amount,
    o.recipient_name, o.recipient_phone, o.shipping_address,
    o.issue_status, o.issue_report_text, o.issue_reported_at,
    o.created_at, o.updated_at,
    (SELECT p.status FROM payments p WHERE p.order_id = o.id
     ORDER BY p.id DESC LIMIT 1) AS payment_status,
    (SELECT p.method FROM payments p WHERE p.order_id = o.id
     ORDER BY p.id DESC LIMIT 1) AS payment_method,
    (SELECT p.transaction_code FROM payments p WHERE p.order_id = o.id
     ORDER BY p.id DESC LIMIT 1) AS transaction_code
  ''';

  static String normalizePaymentMethod(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'QR';
    final normalized = raw.trim().toUpperCase();
    if (normalized == 'QR' || normalized == 'COD') {
      return normalized;
    }
    throw AppException.badRequest(
      'Phương thức thanh toán chưa được hỗ trợ (chỉ hỗ trợ QR hoặc COD)',
      code: 'UNSUPPORTED_PAYMENT_METHOD',
    );
  }

  /// Tạo đơn từ giỏ hàng.
  ///
  /// [paymentMethod] là `'QR'` (mặc định) hoặc `'COD'`.
  Future<Order> createFromCart({
    required int userId,
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
    String? paymentMethod,
  }) async {
    final method = normalizePaymentMethod(paymentMethod);
    final orderId = await _db.transaction((tx) async {
      final cart = await tx.query(
        'SELECT id FROM carts WHERE user_id = ? FOR UPDATE',
        [userId],
      );
      if (cart.isEmpty) {
        throw AppException.badRequest(
          'Giỏ hàng đang trống',
          code: 'EMPTY_CART',
        );
      }

      // Khoá dòng người mua làm điểm tuần tự cho mọi luồng đặt hàng & limit.
      await tx.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);

      final cartRows = await tx.query(
        '''
        SELECT ci.medicine_id, ci.quantity, m.name, m.price, m.unit, m.is_active,
               m.sale_classification,
               COALESCE(i.quantity, 0) AS stock
        FROM cart_items ci
        JOIN carts c ON c.id = ci.cart_id
        JOIN medicines m ON m.id = ci.medicine_id
        LEFT JOIN inventory i ON i.medicine_id = m.id
        WHERE c.user_id = ?
        ''',
        [userId],
      );

      if (cartRows.isEmpty) {
        throw AppException.badRequest(
          'Giỏ hàng đang trống',
          code: 'EMPTY_CART',
        );
      }

      final recipient = await _resolveRecipient(
        tx,
        userId,
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        shippingAddress: shippingAddress,
      );
      final lines = <_ResolvedLine>[];

      for (final map in cartRows.rowMaps) {
        final medicineId = map['medicine_id'] as int;
        final quantity = (map['quantity'] as int?) ?? 0;

        if (((map['is_active'] as int?) ?? 1) != 1) {
          throw AppException.conflict(
            'Thuốc "${map['name']}" đã ngừng kinh doanh',
            code: 'MEDICINE_INACTIVE',
          );
        }
        await PurchasePolicy.ensure(
          tx,
          userId: userId,
          medicineId: medicineId,
          quantity: quantity,
        );
        final stock = (map['stock'] as int?) ?? 0;
        if (quantity > stock) {
          throw AppException.unprocessable(
            'Thuốc "${map['name']}" chỉ còn $stock sản phẩm',
            code: 'INSUFFICIENT_STOCK',
            details: {
              'medicine_id': medicineId,
              'requested': quantity,
              'available': stock,
            },
          );
        }

        lines.add(
          _ResolvedLine(
            medicineId: medicineId,
            name: map['name'] as String,
            unit: map['unit'] as String,
            quantity: quantity,
            unitPrice: (map['price'] as num?)?.toDouble() ?? 0,
          ),
        );
      }

      final totalAmount = lines.fold<double>(0, (sum, l) => sum + l.total);
      final initialStatus = method == 'COD'
          ? OrderStatus.pendingConfirmation
          : OrderStatus.pendingPayment;

      if (method == 'COD') {
        for (final line in lines) {
          final affected = await tx.query(
            'UPDATE inventory SET quantity = quantity - ? '
            'WHERE medicine_id = ? AND quantity >= ?',
            [line.quantity, line.medicineId, line.quantity],
          );
          if (affected.affectedRows == 0) {
            throw AppException.unprocessable(
              'Thuốc "${line.name}" vừa hết hàng',
              code: 'INSUFFICIENT_STOCK',
              details: {
                'medicine_id': line.medicineId,
                'requested': line.quantity,
              },
            );
          }
        }
      }

      final id = await _insertOrder(
        tx,
        userId: userId,
        prescriptionId: null,
        status: initialStatus,
        totalAmount: totalAmount,
        recipientName: recipient.name,
        recipientPhone: recipient.phone,
        shippingAddress: recipient.address,
      );
      await _insertItems(tx, id, lines);

      final txCode = _generateTransactionCode(prefix: method, orderId: id);
      await tx.query(
        '''
        INSERT INTO payments (order_id, method, amount, status, transaction_code)
        VALUES (?, ?, ?, 'PENDING', ?)
        ''',
        [id, method, double.parse(totalAmount.toStringAsFixed(2)), txCode],
      );

      await tx.query(
        'DELETE ci FROM cart_items ci '
        'JOIN carts c ON c.id = ci.cart_id WHERE c.user_id = ?',
        [userId],
      );

      return id;
    });

    return (await findById(orderId, userId: userId))!;
  }

  /// Tạo draft order từ đơn thuốc AI (mục 13, bước 11 mục 54).
  Future<Order> createFromPrescription({
    required int prescriptionId,
    required int userId,
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final orderId = await _db.transaction((tx) async {
      final prescriptionRows = await tx.query(
        'SELECT status FROM prescriptions WHERE id = ? AND user_id = ? FOR UPDATE',
        [prescriptionId, userId],
      );
      if (prescriptionRows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn thuốc');
      }
      if (prescriptionRows.first['status'] != 'CONFIRMED') {
        throw AppException.conflict(
          'Đơn thuốc chưa được xác nhận',
          code: 'INVALID_PRESCRIPTION_STATUS',
        );
      }
      final existingOrder = await tx.query(
        'SELECT id FROM orders WHERE prescription_id = ? AND user_id = ? LIMIT 1',
        [prescriptionId, userId],
      );
      if (existingOrder.isNotEmpty) {
        throw AppException.conflict(
          'Đơn thuốc đã có đơn mua',
          code: 'ORDER_ALREADY_EXISTS',
        );
      }
      final itemRows = await tx.query(
        '''
        SELECT pi.medicine_id, pi.confirmed_quantity,
               m.name, m.price, m.unit, m.is_active,
               COALESCE(i.quantity, 0) AS stock
        FROM prescription_items pi
        JOIN prescriptions p ON p.id = pi.prescription_id
        JOIN medicines m ON m.id = pi.medicine_id
        LEFT JOIN inventory i ON i.medicine_id = m.id
        WHERE pi.prescription_id = ? AND p.user_id = ?
          AND pi.status = 'CONFIRMED' AND pi.medicine_id IS NOT NULL
        ''',
        [prescriptionId, userId],
      );

      if (itemRows.isEmpty) {
        throw AppException.unprocessable(
          'Chưa có sản phẩm nào được xác nhận trong đơn thuốc này',
          code: 'NO_CONFIRMED_ITEMS',
        );
      }

      final lines = <_ResolvedLine>[];

      for (final map in itemRows.rowMaps) {
        final medicineId = map['medicine_id'] as int;
        final wanted = (map['confirmed_quantity'] as int?) ?? 0;
        await PurchasePolicy.ensure(
          tx,
          userId: userId,
          medicineId: medicineId,
          quantity: wanted,
        );
        final stock = (map['stock'] as int?) ?? 0;

        if (((map['is_active'] as int?) ?? 1) != 1) {
          throw AppException.conflict(
            'Thuốc "${map['name']}" đã ngừng kinh doanh',
            code: 'MEDICINE_INACTIVE',
          );
        }
        if (wanted <= 0 || wanted > stock) {
          throw AppException.unprocessable(
            'Thuốc "${map['name']}" chỉ còn $stock sản phẩm',
            code: 'INSUFFICIENT_STOCK',
            details: {
              'medicine_id': medicineId,
              'requested': wanted,
              'available': stock,
            },
          );
        }

        lines.add(
          _ResolvedLine(
            medicineId: medicineId,
            name: map['name'] as String,
            unit: map['unit'] as String,
            quantity: wanted,
            unitPrice: (map['price'] as num?)?.toDouble() ?? 0,
          ),
        );
      }

      final recipient = await _resolveRecipient(
        tx,
        userId,
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        shippingAddress: shippingAddress,
      );
      final total = lines.fold<double>(0, (sum, l) => sum + l.total);

      final id = await _insertOrder(
        tx,
        userId: userId,
        prescriptionId: prescriptionId,
        status: OrderStatus.draft,
        totalAmount: total,
        recipientName: recipient.name,
        recipientPhone: recipient.phone,
        shippingAddress: recipient.address,
      );
      await _insertItems(tx, id, lines);
      return id;
    });

    return (await findById(orderId, userId: userId))!;
  }

  /// Chuyển đơn DRAFT (hoặc PENDING_PAYMENT khi chọn/đổi phương thức) sang
  /// PENDING_PAYMENT (QR) hoặc PENDING_CONFIRMATION (COD + trừ kho ngay).
  Future<Order> checkoutDraft(
    int orderId,
    int userId, {
    String? paymentMethod,
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final method = normalizePaymentMethod(paymentMethod);
    await _db.transaction((tx) async {
      final rows = await tx.query(
        'SELECT status, total_amount, recipient_name, recipient_phone, '
        'shipping_address FROM orders WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (rows.isEmpty) throw AppException.notFound('Không tìm thấy đơn hàng');
      final status = OrderStatus.fromValue(rows.first['status'] as String?);
      if (status != OrderStatus.draft && status != OrderStatus.pendingPayment) {
        throw AppException.conflict(
          'Chỉ đơn nháp hoặc chờ thanh toán mới có thể xác nhận phương thức',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      await tx.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);

      final lines = await tx.query(
        '''
        SELECT oi.medicine_id, oi.medicine_name, oi.quantity, oi.unit_price,
               m.price AS current_price, m.is_active, m.sale_classification,
               COALESCE(i.quantity, 0) AS stock
        FROM order_items oi
        LEFT JOIN medicines m ON m.id = oi.medicine_id
        LEFT JOIN inventory i ON i.medicine_id = oi.medicine_id
        WHERE oi.order_id = ?
        ''',
        [orderId],
      );
      if (lines.isEmpty) {
        throw AppException.conflict(
          'Đơn hàng không có sản phẩm',
          code: 'EMPTY_ORDER',
        );
      }
      await _ensurePurchaseEligible(tx, orderId, userId);

      for (final line in lines.rowMaps) {
        if ((line['is_active'] as int?) != 1) {
          throw AppException.conflict(
            'Thuốc đã ngừng kinh doanh',
            code: 'MEDICINE_INACTIVE',
          );
        }
        final wanted = (line['quantity'] as num?)?.toInt() ?? 0;
        final stock = (line['stock'] as num?)?.toInt() ?? 0;
        if (wanted <= 0 || wanted > stock) {
          throw AppException.unprocessable(
            'Thuốc "${line['medicine_name']}" chỉ còn $stock sản phẩm',
            code: 'INSUFFICIENT_STOCK',
            details: {
              'medicine_id': line['medicine_id'],
              'requested': wanted,
              'available': stock,
            },
          );
        }
        final oldPrice = (line['unit_price'] as num?)?.toDouble();
        final newPrice = (line['current_price'] as num?)?.toDouble();
        if (oldPrice == null ||
            newPrice == null ||
            (oldPrice * 100).round() != (newPrice * 100).round()) {
          throw AppException.conflict(
            'Giá thuốc đã thay đổi, vui lòng xác nhận lại',
            code: 'PRICE_CHANGED',
          );
        }
      }

      final totalAmount = (rows.first['total_amount'] as num?)?.toDouble() ?? 0;
      final defaults = await _resolveRecipient(tx, userId);
      final resolvedName = _nonEmptyOrNull(recipientName) ??
          _nonEmptyOrNull(rows.first['recipient_name'] as String?) ??
          defaults.name;
      final resolvedPhone = _nonEmptyOrNull(recipientPhone) ??
          _nonEmptyOrNull(rows.first['recipient_phone'] as String?) ??
          defaults.phone;
      final resolvedAddress = _nonEmptyOrNull(shippingAddress) ??
          _nonEmptyOrNull(rows.first['shipping_address'] as String?) ??
          defaults.address;

      if (method == 'COD') {
        for (final line in lines.rowMaps) {
          final affected = await tx.query(
            'UPDATE inventory SET quantity = quantity - ? '
            'WHERE medicine_id = ? AND quantity >= ?',
            [line['quantity'], line['medicine_id'], line['quantity']],
          );
          if (affected.affectedRows == 0) {
            throw AppException.unprocessable(
              'Thuốc "${line['medicine_name']}" vừa hết hàng',
              code: 'INSUFFICIENT_STOCK',
              details: {
                'medicine_id': line['medicine_id'],
                'requested': line['quantity'],
              },
            );
          }
        }

        final changed = await tx.query(
          'UPDATE orders SET status = ?, recipient_name = ?, '
          'recipient_phone = ?, shipping_address = ? '
          'WHERE id = ? AND user_id = ? AND status = ?',
          [
            OrderStatus.pendingConfirmation.value,
            resolvedName,
            resolvedPhone,
            resolvedAddress,
            orderId,
            userId,
            status.value,
          ],
        );
        if (changed.affectedRows != 1) {
          throw AppException.conflict(
            'Trạng thái đơn đã thay đổi',
            code: 'INVALID_ORDER_STATUS',
          );
        }

        await tx.query(
          "UPDATE payments SET status = 'FAILED' WHERE order_id = ? AND status = 'PENDING'",
          [orderId],
        );
        await tx.query(
          '''
          INSERT INTO payments (order_id, method, amount, status, transaction_code)
          VALUES (?, 'COD', ?, 'PENDING', ?)
          ''',
          [
            orderId,
            double.parse(totalAmount.toStringAsFixed(2)),
            _generateTransactionCode(prefix: 'COD', orderId: orderId),
          ],
        );
      } else {
        if (status == OrderStatus.draft) {
          final changed = await tx.query(
            'UPDATE orders SET status = ?, recipient_name = ?, '
            'recipient_phone = ?, shipping_address = ? '
            'WHERE id = ? AND user_id = ? AND status = ?',
            [
              OrderStatus.pendingPayment.value,
              resolvedName,
              resolvedPhone,
              resolvedAddress,
              orderId,
              userId,
              OrderStatus.draft.value,
            ],
          );
          if (changed.affectedRows != 1) {
            throw AppException.conflict(
              'Trạng thái đơn đã thay đổi',
              code: 'INVALID_ORDER_STATUS',
            );
          }
        } else {
          await tx.query(
            'UPDATE orders SET recipient_name = ?, recipient_phone = ?, '
            'shipping_address = ? WHERE id = ? AND user_id = ?',
            [resolvedName, resolvedPhone, resolvedAddress, orderId, userId],
          );
        }

        final pendingQr = await tx.query(
          "SELECT id, amount FROM payments WHERE order_id = ? AND method = 'QR' AND status = 'PENDING' ORDER BY id DESC LIMIT 1 FOR UPDATE",
          [orderId],
        );
        if (pendingQr.isEmpty) {
          await tx.query(
            "UPDATE payments SET status = 'FAILED' WHERE order_id = ? AND status = 'PENDING'",
            [orderId],
          );
          await tx.query(
            '''
            INSERT INTO payments (order_id, method, amount, status, transaction_code)
            VALUES (?, 'QR', ?, 'PENDING', ?)
            ''',
            [
              orderId,
              double.parse(totalAmount.toStringAsFixed(2)),
              _generateTransactionCode(prefix: 'QR', orderId: orderId),
            ],
          );
        }
      }
    });
    return (await findById(orderId, userId: userId))!;
  }

  /// Cập nhật thông tin nhận hàng riêng cho đơn đang ở trạng thái Nháp (`DRAFT`).
  Future<Order> updateDraftRecipient({
    required int orderId,
    required int userId,
    String? recipientName,
    bool hasRecipientName = false,
    String? recipientPhone,
    bool hasRecipientPhone = false,
    String? shippingAddress,
    bool hasShippingAddress = false,
  }) async {
    await _db.transaction((tx) async {
      final rows = await tx.query(
        'SELECT status, recipient_name, recipient_phone, shipping_address '
        'FROM orders WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (rows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      final status = OrderStatus.fromValue(rows.first['status'] as String?);
      if (status != OrderStatus.draft) {
        throw AppException.conflict(
          'Chỉ đơn hàng ở trạng thái Nháp mới được sửa thông tin nhận hàng',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      final defaults = await _resolveRecipient(tx, userId);
      final existingName =
          _nonEmptyOrNull(rows.first['recipient_name'] as String?);
      final existingPhone =
          _nonEmptyOrNull(rows.first['recipient_phone'] as String?);
      final existingAddress =
          _nonEmptyOrNull(rows.first['shipping_address'] as String?);

      final resolvedName = hasRecipientName
          ? (_nonEmptyOrNull(recipientName) ?? defaults.name)
          : (existingName ?? defaults.name);
      final resolvedPhone = hasRecipientPhone
          ? (_nonEmptyOrNull(recipientPhone) ?? defaults.phone)
          : (existingPhone ?? defaults.phone);
      final resolvedAddress = hasShippingAddress
          ? (_nonEmptyOrNull(shippingAddress) ?? defaults.address)
          : (existingAddress ?? defaults.address);

      await tx.query(
        '''
        UPDATE orders
        SET recipient_name = ?, recipient_phone = ?, shipping_address = ?
        WHERE id = ? AND user_id = ? AND status = ?
        ''',
        [
          resolvedName,
          resolvedPhone,
          resolvedAddress,
          orderId,
          userId,
          OrderStatus.draft.value,
        ],
      );
    });
    return (await findById(orderId, userId: userId))!;
  }

  /// Xác nhận thanh toán trực tiếp qua API (hỗ trợ cả `QR` fallback Demo và `MOCK`).
  Future<({Order order, Payment payment})> pay({
    required int orderId,
    required int userId,
    String method = 'QR',
  }) async {
    final normalizedMethod = method.trim().toUpperCase();
    if (normalizedMethod != 'QR' && normalizedMethod != 'MOCK') {
      throw AppException.badRequest(
        'Phương thức thanh toán chưa được hỗ trợ',
        code: 'UNSUPPORTED_PAYMENT_METHOD',
      );
    }

    final paymentId = await _db.transaction((tx) async {
      final orderRows = await tx.query(
        'SELECT id, status, total_amount FROM orders '
        'WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (orderRows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }

      final orderRow = orderRows.firstRow!;
      final status = OrderStatus.fromValue(orderRow['status'] as String?);
      if (status == OrderStatus.pendingConfirmation ||
          status == OrderStatus.preparing ||
          status == OrderStatus.shipping ||
          status == OrderStatus.delivered) {
        throw AppException.conflict(
          'Đơn hàng đã được thanh toán',
          code: 'ALREADY_PAID',
        );
      }
      if (status == OrderStatus.cancelled) {
        throw AppException.conflict(
          'Đơn hàng đã bị huỷ',
          code: 'ORDER_CANCELLED',
        );
      }
      if (status != OrderStatus.pendingPayment) {
        throw AppException.conflict(
          'Đơn hàng chưa sẵn sàng thanh toán',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      int? existingPendingId;
      if (normalizedMethod == 'QR') {
        final pending = await tx.query(
          "SELECT id FROM payments WHERE order_id = ? AND method = 'QR' AND status = 'PENDING' ORDER BY id DESC LIMIT 1 FOR UPDATE",
          [orderId],
        );
        if (pending.isNotEmpty) {
          existingPendingId = pending.first['id'] as int;
        }
      }

      return _completePendingPaymentInTx(
        tx,
        orderId: orderId,
        userId: userId,
        totalAmount: (orderRow['total_amount'] as num?)?.toDouble() ?? 0,
        method: normalizedMethod,
        existingPendingPaymentId: existingPendingId,
      );
    });

    final paymentRow = await _db.query(
      'SELECT * FROM payments WHERE id = ?',
      [paymentId],
    );
    return (
      order: (await findById(orderId, userId: userId))!,
      payment: Payment.fromRow(paymentRow.firstRow!),
    );
  }

  /// Lấy thông tin giao dịch QR công khai cho trang mobile `/pay/qr/{code}`.
  Future<QrPaymentDetails?> findQrPaymentByCode(String transactionCode) async {
    final paymentRows = await _db.query(
      '''
      SELECT p.*, o.user_id, u.full_name
      FROM payments p
      JOIN orders o ON o.id = p.order_id
      LEFT JOIN users u ON u.id = o.user_id
      WHERE p.transaction_code = ?
      ORDER BY p.id DESC
      LIMIT 1
      ''',
      [transactionCode],
    );
    if (paymentRows.isEmpty) return null;

    final row = paymentRows.firstRow!;
    if ((row['method'] as String? ?? '').toUpperCase() != 'QR') {
      return null;
    }

    final payment = Payment.fromRow(row);
    final order = await findById(payment.orderId);
    if (order == null) return null;

    return QrPaymentDetails(
      order: order,
      payment: payment,
      customerName: row['full_name'] as String?,
    );
  }

  /// Xác nhận thanh toán QR từ điện thoại (public endpoint, idempotent).
  Future<({Order order, Payment payment, bool alreadyPaid})> payQrByCode(
    String transactionCode,
  ) async {
    final outcome = await _db.transaction((tx) async {
      final paymentRows = await tx.query(
        'SELECT * FROM payments WHERE transaction_code = ? FOR UPDATE',
        [transactionCode],
      );
      if (paymentRows.isEmpty) {
        throw AppException.notFound('Không tìm thấy giao dịch thanh toán QR');
      }

      final paymentRow = paymentRows.firstRow!;
      final payment = Payment.fromRow(paymentRow);
      if (payment.method.toUpperCase() != 'QR') {
        throw AppException.badRequest(
          'Mã giao dịch không phải thanh toán QR',
          code: 'UNSUPPORTED_PAYMENT_METHOD',
        );
      }

      final orderRows = await tx.query(
        'SELECT id, user_id, status, total_amount FROM orders WHERE id = ? FOR UPDATE',
        [payment.orderId],
      );
      if (orderRows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }

      final orderRow = orderRows.firstRow!;
      final userId = orderRow['user_id'] as int;
      final orderStatus = OrderStatus.fromValue(orderRow['status'] as String?);

      // Idempotent: nếu đã thanh toán thành công (hoặc đơn đã qua bước xác nhận)
      // thì tuyệt đối không trừ kho lần hai.
      if (payment.status == PaymentStatus.success ||
          orderStatus == OrderStatus.pendingConfirmation ||
          orderStatus == OrderStatus.preparing ||
          orderStatus == OrderStatus.shipping ||
          orderStatus == OrderStatus.delivered) {
        return (
          orderId: payment.orderId,
          userId: userId,
          paymentId: payment.id,
          alreadyPaid: true,
        );
      }

      if (payment.status == PaymentStatus.failed ||
          orderStatus == OrderStatus.cancelled) {
        throw AppException.conflict(
          'Giao dịch hoặc đơn hàng đã bị huỷ',
          code: 'ORDER_CANCELLED',
        );
      }

      if (orderStatus != OrderStatus.pendingPayment) {
        throw AppException.conflict(
          'Đơn hàng không ở trạng thái chờ thanh toán',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      final confirmedPaymentId = await _completePendingPaymentInTx(
        tx,
        orderId: payment.orderId,
        userId: userId,
        totalAmount: (orderRow['total_amount'] as num?)?.toDouble() ?? 0,
        method: 'QR',
        existingPendingPaymentId: payment.id,
      );

      return (
        orderId: payment.orderId,
        userId: userId,
        paymentId: confirmedPaymentId,
        alreadyPaid: false,
      );
    });

    final paymentRow = await _db.query(
      'SELECT * FROM payments WHERE id = ?',
      [outcome.paymentId],
    );
    return (
      order: (await findById(outcome.orderId, userId: outcome.userId))!,
      payment: Payment.fromRow(paymentRow.firstRow!),
      alreadyPaid: outcome.alreadyPaid,
    );
  }

  /// Phần xử lý dùng chung cho cả API xác nhận nhanh và trang QR công khai:
  /// kiểm tra policy, chốt trạng thái PENDING_CONFIRMATION, trừ kho, cập nhật payment.
  Future<int> _completePendingPaymentInTx(
    SqlExecutor tx, {
    required int orderId,
    required int userId,
    required double totalAmount,
    required String method,
    int? existingPendingPaymentId,
  }) async {
    await tx.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
    await _ensurePurchaseEligible(tx, orderId, userId);

    final claimed = await tx.query(
      'UPDATE orders SET status = ? WHERE id = ? AND status = ?',
      [
        OrderStatus.pendingConfirmation.value,
        orderId,
        OrderStatus.pendingPayment.value,
      ],
    );
    if (claimed.affectedRows == 0) {
      throw AppException.conflict(
        'Đơn hàng đã được thanh toán',
        code: 'ALREADY_PAID',
      );
    }

    final itemRows = await tx.query(
      '''
      SELECT oi.medicine_id, oi.medicine_name, oi.quantity, oi.unit_price,
             m.price AS current_price, m.is_active,
             COALESCE(i.quantity, 0) AS stock
      FROM order_items oi
      LEFT JOIN medicines m ON m.id = oi.medicine_id
      LEFT JOIN inventory i ON i.medicine_id = oi.medicine_id
      WHERE oi.order_id = ?
      ''',
      [orderId],
    );

    for (final map in itemRows.rowMaps) {
      final quantity = (map['quantity'] as int?) ?? 0;
      final stock = (map['stock'] as int?) ?? 0;
      if ((map['is_active'] as int?) != 1) {
        throw AppException.conflict(
          'Thuốc đã ngừng kinh doanh',
          code: 'MEDICINE_INACTIVE',
        );
      }
      final oldPrice = (map['unit_price'] as num?)?.toDouble();
      final newPrice = (map['current_price'] as num?)?.toDouble();
      if (oldPrice == null ||
          newPrice == null ||
          (oldPrice * 100).round() != (newPrice * 100).round()) {
        throw AppException.conflict(
          'Giá thuốc đã thay đổi, vui lòng xác nhận lại',
          code: 'PRICE_CHANGED',
        );
      }
      if (quantity > stock) {
        throw AppException.unprocessable(
          'Thuốc "${map['medicine_name']}" chỉ còn $stock, '
          'đơn cần $quantity',
          code: 'INSUFFICIENT_STOCK',
          details: {
            'medicine_id': map['medicine_id'],
            'requested': quantity,
            'available': stock,
          },
        );
      }
    }

    for (final map in itemRows.rowMaps) {
      final affected = await tx.query(
        'UPDATE inventory SET quantity = quantity - ? '
        'WHERE medicine_id = ? AND quantity >= ?',
        [map['quantity'], map['medicine_id'], map['quantity']],
      );
      if (affected.affectedRows == 0) {
        throw AppException.unprocessable(
          'Thuốc "${map['medicine_name']}" vừa hết hàng',
          code: 'INSUFFICIENT_STOCK',
          details: {
            'medicine_id': map['medicine_id'],
            'requested': map['quantity'],
          },
        );
      }
    }

    if (existingPendingPaymentId != null) {
      await tx.query(
        "UPDATE payments SET status = 'SUCCESS', amount = ? WHERE id = ?",
        [double.parse(totalAmount.toStringAsFixed(2)), existingPendingPaymentId],
      );
      return existingPendingPaymentId;
    }

    final transactionCode = _generateTransactionCode(
      prefix: method,
      orderId: orderId,
    );
    final insertResult = await tx.query(
      '''
      INSERT INTO payments (order_id, method, amount, status, transaction_code)
      VALUES (?, ?, ?, 'SUCCESS', ?)
      ''',
      [orderId, method, totalAmount, transactionCode],
    );
    return insertResult.insertedId;
  }

  /// Huỷ đơn. Hoàn kho nếu đơn COD đang ở PENDING_CONFIRMATION (đã giữ hàng).
  Future<Order> cancel(int orderId, int userId, {bool isAdmin = false}) async {
    await _db.transaction((tx) async {
      final result = await tx.query(
        'SELECT status FROM orders WHERE id = ? '
        '${isAdmin ? '' : 'AND user_id = ? '}FOR UPDATE',
        isAdmin ? [orderId] : [orderId, userId],
      );
      if (result.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      final status = OrderStatus.fromValue(result.first['status'] as String?);
      final latestPay = await tx.query(
        'SELECT id, method, status FROM payments WHERE order_id = ? ORDER BY id DESC LIMIT 1 FOR UPDATE',
        [orderId],
      );
      final payMethod = latestPay.isNotEmpty
          ? (latestPay.first['method'] as String? ?? '').toUpperCase()
          : '';

      final canCancelConfirmation =
          status == OrderStatus.pendingConfirmation &&
          (payMethod == 'COD' || isAdmin);
      if (status != OrderStatus.draft &&
          status != OrderStatus.pendingPayment &&
          !canCancelConfirmation) {
        throw AppException.conflict(
          'Không thể huỷ đơn này',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      final changed = await tx.query(
        'UPDATE orders SET status = ? WHERE id = ? '
        '${isAdmin ? '' : 'AND user_id = ? '}AND status = ?',
        isAdmin
            ? [OrderStatus.cancelled.value, orderId, status.value]
            : [OrderStatus.cancelled.value, orderId, userId, status.value],
      );
      if (changed.affectedRows != 1) {
        throw AppException.conflict(
          'Trạng thái đơn đã thay đổi',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      if (status == OrderStatus.pendingConfirmation) {
        final items = await tx.query(
          'SELECT medicine_id, quantity FROM order_items WHERE order_id = ?',
          [orderId],
        );
        for (final row in items.rowMaps) {
          final medId = row['medicine_id'] as int?;
          final qty = (row['quantity'] as num?)?.toInt() ?? 0;
          if (medId != null && qty > 0) {
            await tx.query(
              'UPDATE inventory SET quantity = quantity + ? WHERE medicine_id = ?',
              [qty, medId],
            );
          }
        }
      }

      await tx.query(
        "UPDATE payments SET status = 'FAILED' WHERE order_id = ? AND status = 'PENDING'",
        [orderId],
      );
    });
    return (await findById(orderId, userId: isAdmin ? null : userId))!;
  }

  /// Admin cập nhật trạng thái tuần tự kiểu Shopee:
  /// PENDING_CONFIRMATION -> PREPARING -> SHIPPING -> DELIVERED.
  /// Khi DELIVERED: nếu đơn COD còn payments.status = PENDING thì chốt SUCCESS.
  Future<Order> updateStatus({
    required int orderId,
    required String status,
    int? actingUserId,
  }) async {
    final target = OrderStatus.fromValue(status);
    await _db.transaction((tx) async {
      final current = await tx.query(
        'SELECT status FROM orders WHERE id = ? FOR UPDATE',
        [orderId],
      );
      if (current.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      final from = OrderStatus.fromValue(current.first['status'] as String?);
      final allowed =
          (from == OrderStatus.pendingConfirmation &&
              target == OrderStatus.preparing) ||
          (from == OrderStatus.preparing && target == OrderStatus.shipping) ||
          (from == OrderStatus.shipping && target == OrderStatus.delivered);
      if (!allowed) {
        throw AppException.conflict(
          'Không thể chuyển đơn từ ${from.value} sang ${target.value}',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      final changed = await tx.query(
        'UPDATE orders SET status = ? WHERE id = ? AND status = ?',
        [target.value, orderId, from.value],
      );
      if (changed.affectedRows != 1) {
        throw AppException.conflict(
          'Trạng thái đơn đã thay đổi',
          code: 'INVALID_ORDER_STATUS',
        );
      }

      if (target == OrderStatus.delivered) {
        await tx.query(
          "UPDATE payments SET status = 'SUCCESS' "
          "WHERE order_id = ? AND method = 'COD' AND status = 'PENDING'",
          [orderId],
        );
      }
    });
    return (await findById(orderId))!;
  }

  /// Khách báo cáo sự cố (chỉ áp dụng khi đơn đã ở trạng thái DELIVERED).
  Future<Order> reportIssue({
    required int orderId,
    required int userId,
    required String reportText,
  }) async {
    await _db.transaction((tx) async {
      final rows = await tx.query(
        'SELECT status, issue_status FROM orders WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (rows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      final status = OrderStatus.fromValue(rows.first['status'] as String?);
      if (status != OrderStatus.delivered) {
        throw AppException.conflict(
          'Chỉ đơn đã giao mới có thể báo cáo sự cố',
          code: 'INVALID_ORDER_STATUS',
        );
      }
      final issueStatus = OrderIssueStatus.fromValue(
        rows.first['issue_status'] as String?,
      );
      if (issueStatus == OrderIssueStatus.open) {
        throw AppException.conflict(
          'Đơn hàng đang có khiếu nại chờ xử lý',
          code: 'ISSUE_ALREADY_OPEN',
        );
      }

      await tx.query(
        '''
        UPDATE orders
        SET issue_status = 'OPEN', issue_report_text = ?, issue_reported_at = NOW()
        WHERE id = ? AND user_id = ?
        ''',
        [reportText, orderId, userId],
      );
    });
    return (await findById(orderId, userId: userId))!;
  }

  /// Admin xác nhận đã xử lý sự cố cho đơn hàng.
  Future<Order> resolveIssue({required int orderId}) async {
    await _db.transaction((tx) async {
      final rows = await tx.query(
        'SELECT issue_status FROM orders WHERE id = ? FOR UPDATE',
        [orderId],
      );
      if (rows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }
      final issueStatus = OrderIssueStatus.fromValue(
        rows.first['issue_status'] as String?,
      );
      if (issueStatus != OrderIssueStatus.open) {
        throw AppException.conflict(
          'Đơn hàng không có sự cố đang mở',
          code: 'INVALID_ISSUE_STATUS',
        );
      }
      await tx.query(
        "UPDATE orders SET issue_status = 'RESOLVED' WHERE id = ?",
        [orderId],
      );
    });
    return (await findById(orderId))!;
  }

  Future<Order?> findById(int orderId, {int? userId}) async {
    return _loadOrder(_db, orderId, userId);
  }

  Future<int> countOf(int userId, {String? status}) async {
    final result = await _db.query(
      'SELECT COUNT(*) AS total FROM orders WHERE user_id = ? '
      '${status != null ? 'AND status = ?' : ''}',
      status != null ? [userId, status] : [userId],
    );
    return (result.first['total'] as num?)?.toInt() ?? 0;
  }

  Future<List<Order>> listOf(
    int userId, {
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final result = await _db.query(
      '''
      SELECT $_orderColumns
      FROM orders o
      WHERE o.user_id = ? ${status != null ? 'AND o.status = ?' : ''}
      ORDER BY o.created_at DESC, o.id DESC
      LIMIT ? OFFSET ?
      ''',
      status != null
          ? [userId, status, limit, (page - 1) * limit]
          : [userId, limit, (page - 1) * limit],
    );

    final baseUrl = await _getQrBaseUrl();
    final orders = <Order>[];
    for (final row in result.rowMaps) {
      orders.add(await _hydrateOrder(_db, row, baseUrl: baseUrl));
    }
    return orders;
  }

  Future<int> countAll({String? status, String? issueStatus}) async {
    final filters = _adminFilterClause(status: status, issueStatus: issueStatus);
    final result = await _db.query(
      'SELECT COUNT(*) AS total FROM orders o ${filters.clause}',
      filters.params,
    );
    return (result.first['total'] as num?)?.toInt() ?? 0;
  }

  /// Danh sách đơn cho admin, hỗ trợ lọc theo status hoặc issue_status.
  Future<List<Order>> listAll({
    String? status,
    String? issueStatus,
    int page = 1,
    int limit = 20,
  }) async {
    final filters = _adminFilterClause(status: status, issueStatus: issueStatus);
    final result = await _db.query(
      '''
      SELECT $_orderColumns, u.full_name
      FROM orders o
      JOIN users u ON u.id = o.user_id
      ${filters.clause}
      ORDER BY CASE WHEN o.issue_status = 'OPEN' THEN 0 ELSE 1 END ASC,
               o.created_at DESC, o.id DESC
      LIMIT ? OFFSET ?
      ''',
      [...filters.params, limit, (page - 1) * limit],
    );

    final baseUrl = await _getQrBaseUrl();
    final orders = <Order>[];
    for (final row in result.rowMaps) {
      orders.add(await _hydrateOrder(_db, row, baseUrl: baseUrl));
    }
    return orders;
  }

  ({String clause, List<Object?> params}) _adminFilterClause({
    String? status,
    String? issueStatus,
  }) {
    final where = <String>[];
    final params = <Object?>[];
    if (status != null && status.isNotEmpty) {
      where.add('o.status = ?');
      params.add(status);
    }
    if (issueStatus != null && issueStatus.isNotEmpty) {
      where.add('o.issue_status = ?');
      params.add(issueStatus);
    }
    return (
      clause: where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}',
      params: params,
    );
  }

  Future<List<OrderItem>> _itemsOf(SqlExecutor executor, int orderId) async {
    final result = await executor.query(
      '''
      SELECT oi.*, m.image_url AS image_url
      FROM order_items oi
      LEFT JOIN medicines m ON oi.medicine_id = m.id
      WHERE oi.order_id = ?
      ORDER BY oi.id ASC
      ''',
      [orderId],
    );
    return result.rowMaps.map(OrderItem.fromRow).toList();
  }

  Future<String?> _getQrBaseUrl() async {
    final resolver = _resolveBaseUrl;
    if (resolver != null) return resolver();
    return resolveQrBaseUrl(_config ?? AppConfig.instance);
  }

  Future<Order> _hydrateOrder(
    SqlExecutor executor,
    Map<String, dynamic> row, {
    String? baseUrl,
  }) async {
    final order = Order.fromRow(row);
    final items = await _itemsOf(executor, order.id);
    String? qrUrl;
    if (order.status == OrderStatus.pendingPayment &&
        order.paymentMethod?.toUpperCase() == 'QR' &&
        order.paymentStatus == PaymentStatus.pending &&
        order.transactionCode != null &&
        order.transactionCode!.isNotEmpty) {
      final resolved = baseUrl ?? await _getQrBaseUrl();
      if (resolved != null && resolved.isNotEmpty) {
        qrUrl = buildQrPaymentUrl(
          baseUrl: resolved,
          transactionCode: order.transactionCode!,
        );
      }
    }
    return Order(
      id: order.id,
      userId: order.userId,
      prescriptionId: order.prescriptionId,
      status: order.status,
      totalAmount: order.totalAmount,
      recipientName: order.recipientName,
      recipientPhone: order.recipientPhone,
      shippingAddress: order.shippingAddress,
      createdAt: order.createdAt,
      updatedAt: order.updatedAt,
      items: items,
      paymentStatus: order.paymentStatus,
      paymentMethod: order.paymentMethod,
      transactionCode: order.transactionCode,
      qrPaymentUrl: qrUrl,
      issueStatus: order.issueStatus,
      issueReportText: order.issueReportText,
      issueReportedAt: order.issueReportedAt,
      customerName: order.customerName,
    );
  }

  // -----------------------------------------------------------------
  // Nội bộ
  // -----------------------------------------------------------------

  Future<int> _insertOrder(
    SqlExecutor tx, {
    required int userId,
    required int? prescriptionId,
    required OrderStatus status,
    required double totalAmount,
    required String? recipientName,
    required String? recipientPhone,
    required String? shippingAddress,
  }) async {
    final result = await tx.query(
      '''
      INSERT INTO orders
        (user_id, prescription_id, status, total_amount,
         recipient_name, recipient_phone, shipping_address)
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        userId,
        prescriptionId,
        status.value,
        double.parse(totalAmount.toStringAsFixed(2)),
        recipientName,
        recipientPhone,
        shippingAddress,
      ],
    );
    return result.insertedId;
  }

  Future<void> _insertItems(
    SqlExecutor tx,
    int orderId,
    List<_ResolvedLine> lines,
  ) async {
    for (final line in lines) {
      await tx.query(
        '''
        INSERT INTO order_items
          (order_id, medicine_id, medicine_name, quantity, unit_price, total_price,
           unit_snapshot)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          orderId,
          line.medicineId,
          line.name,
          line.quantity,
          double.parse(line.unitPrice.toStringAsFixed(2)),
          double.parse(line.total.toStringAsFixed(2)),
          line.unit,
        ],
      );
    }
  }

  Future<Order?> _loadOrder(
    SqlExecutor executor,
    int orderId,
    int? userId,
  ) async {
    final result = await executor.query(
      '''
      SELECT $_orderColumns
      FROM orders o
      WHERE o.id = ? ${userId != null ? 'AND o.user_id = ?' : ''}
      ''',
      userId != null ? [orderId, userId] : [orderId],
    );
    if (result.isEmpty) return null;
    return _hydrateOrder(executor, result.firstRow!);
  }

  String? _nonEmptyOrNull(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<({String? name, String? phone, String? address})> _resolveRecipient(
    SqlExecutor executor,
    int userId, {
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final result = await executor.query(
      'SELECT full_name, phone, address FROM users WHERE id = ?',
      [userId],
    );
    final row = result.isEmpty ? null : result.firstRow!;
    final defaultName = _nonEmptyOrNull(row?['full_name'] as String?);
    final defaultPhone = _nonEmptyOrNull(row?['phone'] as String?);
    final defaultAddress = _nonEmptyOrNull(row?['address'] as String?);

    return (
      name: _nonEmptyOrNull(recipientName) ?? defaultName,
      phone: _nonEmptyOrNull(recipientPhone) ?? defaultPhone,
      address: _nonEmptyOrNull(shippingAddress) ?? defaultAddress,
    );
  }

  Future<void> _ensurePurchaseEligible(
    SqlExecutor tx,
    int orderId,
    int userId,
  ) async {
    final rows = await tx.query(
      '''
      SELECT oi.medicine_id, oi.quantity
      FROM order_items oi
      WHERE oi.order_id = ?
      ''',
      [orderId],
    );
    if (rows.isEmpty) {
      throw AppException.conflict(
        'Đơn hàng không có sản phẩm',
        code: 'EMPTY_ORDER',
      );
    }
    for (final row in rows.rowMaps) {
      await PurchasePolicy.ensure(
        tx,
        userId: userId,
        medicineId: (row['medicine_id'] as num).toInt(),
        quantity: (row['quantity'] as num).toInt(),
      );
    }
  }

  String _generateTransactionCode({String prefix = 'QR', int? orderId}) {
    final random = Random();
    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final suffix = List.generate(4, (_) => random.nextInt(10)).join();
    final tag = orderId == null ? '' : '${orderId}_';
    return '$prefix$tag$stamp$suffix';
  }
}

/// Dòng hàng đã chốt giá, sẵn sàng ghi vào order_items.
class _ResolvedLine {
  const _ResolvedLine({
    required this.medicineId,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.unitPrice,
  });

  final int medicineId;
  final String name;
  final String unit;
  final int quantity;
  final double unitPrice;

  double get total => unitPrice * quantity;
}
