/// Đơn hàng & thanh toán (mục 25, 37, 38, 49, 55, 56).
///
/// Nguyên tắc:
/// - Luôn chốt medicine_name/unit_price tại thời điểm tạo order (mục 26).
/// - Chỉ trừ kho khi thanh toán thành công, trong một transaction.
/// - Thanh toán MVP là giả lập (mục 38), nhưng vẫn giữ đúng luồng DB.
library;

import 'dart:math';

import '../db/database.dart';
import '../models/enums.dart';
import '../models/models.dart';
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

class OrderService {
  const OrderService(this._db);

  final Database _db;

  /// Tạo đơn từ giỏ hàng (mục 37).
  ///
  /// Toàn bộ thao tác nằm trong một transaction: tạo order, chốt giá,
  /// copy sang order_items, xoá giỏ.
  Future<Order> createFromCart({
    required int userId,
    String? shippingAddress,
  }) {
    return _db.transaction((tx) async {
      // Serialize repeated cart submissions even if the API runs in more than
      // one process. The second request sees an empty cart after the first.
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

      // Phải dùng `executor: tx`. Gọi `_db` ở đây sẽ đẩy truy vấn vào hàng
      // đợi của chính transaction đang chờ nó — tự khóa chết, request treo và
      // kéo theo lỗi socket.
      final address =
          shippingAddress ?? await _defaultAddress(userId, executor: tx);
      final lines = <_ResolvedLine>[];

      for (final row in cartRows.rowMaps) {
        final map = row;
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

      final orderId = await _insertOrder(
        tx,
        userId: userId,
        prescriptionId: null,
        status: OrderStatus.pendingPayment,
        totalAmount: lines.fold<double>(0, (sum, l) => sum + l.total),
        shippingAddress: address,
      );
      await _insertItems(tx, orderId, lines);

      await tx.query(
        'DELETE ci FROM cart_items ci '
        'JOIN carts c ON c.id = ci.cart_id WHERE c.user_id = ?',
        [userId],
      );

      return (await _loadOrder(tx, orderId, userId))!;
    });
  }

  /// Tạo draft order từ đơn thuốc AI (mục 13, bước 11 mục 54).
  ///
  /// Không tạo đơn hoàn chỉnh ngay — đơn ở trạng thái DRAFT, người dùng
  /// chọn Mua ngay (chuyển PENDING_PAYMENT) hoặc Lưu lại.
  Future<Order> createFromPrescription({
    required int prescriptionId,
    required int userId,
    String? shippingAddress,
  }) {
    return _db.transaction((tx) async {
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
      // Chỉ dùng các dòng đã CONFIRMED và còn hàng.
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

      for (final row in itemRows.rowMaps) {
        final map = row;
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

      final address =
          shippingAddress ?? await _defaultAddress(userId, executor: tx);
      final total = lines.fold<double>(0, (sum, l) => sum + l.total);

      final orderId = await _insertOrder(
        tx,
        userId: userId,
        prescriptionId: prescriptionId,
        status: OrderStatus.draft,
        totalAmount: total,
        shippingAddress: address,
      );
      await _insertItems(tx, orderId, lines);

      final order = (await _loadOrder(tx, orderId, userId))!;
      return order;
    });
  }

  /// Chuyển draft -> PENDING_PAYMENT (nút "Mua ngay", mục 55).
  Future<Order> checkoutDraft(int orderId, int userId) async {
    await _db.transaction((tx) async {
      final rows = await tx.query(
        'SELECT status FROM orders WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (rows.isEmpty) throw AppException.notFound('Không tìm thấy đơn hàng');
      final status = OrderStatus.fromValue(rows.first['status'] as String?);
      if (status != OrderStatus.draft) {
        throw AppException.conflict(
          'Chỉ đơn nháp mới có thể thanh toán',
          code: 'INVALID_ORDER_STATUS',
        );
      }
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
      final changed = await tx.query(
        'UPDATE orders SET status = ? WHERE id = ? AND user_id = ? AND status = ?',
        [
          OrderStatus.pendingPayment.value,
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
    });
    return (await findById(orderId, userId: userId))!;
  }

  /// Thanh toán giả lập (mục 38).
  ///
  /// Trong một transaction: kiểm tra kho, trừ kho, tạo payment, chuyển
  /// đơn sang PAID. Nếu bất kỳ dòng nào thiếu kho thì rollback toàn bộ.
  Future<({Order order, Payment payment})> pay({
    required int orderId,
    required int userId,
    String method = 'MOCK',
  }) async {
    return _db.transaction((tx) async {
      // FOR UPDATE khoá dòng đơn lại cho tới khi transaction kết thúc. Nếu
      // không, hai request thanh toán cùng lúc đều đọc được trạng thái
      // PENDING_PAYMENT và cùng đi qua các bước còn lại (mục 5).
      final orderRows = await tx.query(
        'SELECT id, status, total_amount FROM orders '
        'WHERE id = ? AND user_id = ? FOR UPDATE',
        [orderId, userId],
      );
      if (orderRows.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn hàng');
      }

      final order = orderRows.firstRow!;
      final status = OrderStatus.fromValue(order['status'] as String?);

      if (status == OrderStatus.paid ||
          status == OrderStatus.processing ||
          status == OrderStatus.completed) {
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
      // A buyer row is the serialization point across cart and AI orders.
      // This prevents two different orders from consuming one limit together.
      await tx.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
      await _ensurePurchaseEligible(tx, orderId, userId);

      // "Nhận" đơn bằng cập nhật có điều kiện trước khi động tới kho.
      // affectedRows = 0 nghĩa là đơn không còn ở PENDING_PAYMENT — có thể do
      // request song song đã thanh toán trước. Lớp bảo vệ này là dự án
      // phòng thủ thứ hai bên cạnh FOR UPDATE.
      final claimed = await tx.query(
        'UPDATE orders SET status = ? WHERE id = ? AND status = ?',
        [OrderStatus.paid.value, orderId, OrderStatus.pendingPayment.value],
      );
      if (claimed.affectedRows == 0) {
        throw AppException.conflict(
          'Đơn hàng đã được thanh toán',
          code: 'ALREADY_PAID',
        );
      }

      // Mục 49: kiểm tra kho lần cuối trước khi trừ.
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

      for (final row in itemRows.rowMaps) {
        final map = row;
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

      // Trừ kho — có điều kiện để tránh race condition khi 2 đơn cùng lúc
      // mua số lượng vừa đủ.
      for (final row in itemRows.rowMaps) {
        final map = row;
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

      final totalAmount = (order['total_amount'] as num?)?.toDouble() ?? 0;
      final transactionCode = _generateTransactionCode();

      final insertResult = await tx.query(
        '''
        INSERT INTO payments (order_id, method, amount, status, transaction_code)
        VALUES (?, ?, ?, 'SUCCESS', ?)
        ''',
        [orderId, method, totalAmount, transactionCode],
      );

      // Trạng thái đã được chuyển sang PAID ở bước "nhận đơn" phía trên,
      // trước khi trừ kho — không cần UPDATE lần hai.

      final paymentRow = await tx.query(
        'SELECT * FROM payments WHERE id = ?',
        [insertResult.insertedId],
      );
      final payment = Payment.fromRow(paymentRow.firstRow!);

      return (
        order: (await _loadOrder(tx, orderId, userId))!,
        payment: payment,
      );
    });
  }

  /// Huỷ đơn. Chỉ huỷ được khi chưa thanh toán và chưa hoàn tất.
  Future<Order> cancel(int orderId, int userId, {bool isAdmin = false}) async {
    await _db.transaction((tx) async {
      final result = await tx.query(
        'SELECT status FROM orders WHERE id = ? '
        '${isAdmin ? '' : 'AND user_id = ? '}FOR UPDATE',
        isAdmin ? [orderId] : [orderId, userId],
      );
      if (result.isEmpty)
        throw AppException.notFound('Không tìm thấy đơn hàng');
      final status = OrderStatus.fromValue(result.first['status'] as String?);
      if (status != OrderStatus.draft && status != OrderStatus.pendingPayment) {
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
    });
    return (await findById(orderId, userId: isAdmin ? null : userId))!;
  }

  /// Admin cập nhật trạng thái đơn (mục 57).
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
      if (current.isEmpty)
        throw AppException.notFound('Không tìm thấy đơn hàng');
      final from = OrderStatus.fromValue(current.first['status'] as String?);
      final allowed =
          (from == OrderStatus.paid && target == OrderStatus.processing) ||
          (from == OrderStatus.processing && target == OrderStatus.completed);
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
    });
    return (await findById(orderId))!;
  }

  Future<Order?> findById(int orderId, {int? userId}) async {
    final result = await _db.query(
      '''
      SELECT o.id, o.user_id, o.prescription_id, o.status, o.total_amount,
             o.shipping_address, o.created_at, o.updated_at,
             (SELECT p.status FROM payments p WHERE p.order_id = o.id
              ORDER BY p.id DESC LIMIT 1) AS payment_status
      FROM orders o
      WHERE o.id = ? ${userId != null ? 'AND o.user_id = ?' : ''}
      ''',
      userId != null ? [orderId, userId] : [orderId],
    );
    if (result.isEmpty) return null;

    final order = Order.fromRow(result.firstRow!);
    final items = await _itemsOf(orderId);
    return Order(
      id: order.id,
      userId: order.userId,
      prescriptionId: order.prescriptionId,
      status: order.status,
      totalAmount: order.totalAmount,
      shippingAddress: order.shippingAddress,
      createdAt: order.createdAt,
      updatedAt: order.updatedAt,
      items: items,
      paymentStatus: order.paymentStatus,
    );
  }

  /// Danh sách đơn của user, có lọc theo trạng thái (mục 14).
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
      SELECT o.id, o.user_id, o.prescription_id, o.status, o.total_amount,
             o.shipping_address, o.created_at, o.updated_at,
             (SELECT p.status FROM payments p WHERE p.order_id = o.id
              ORDER BY p.id DESC LIMIT 1) AS payment_status
      FROM orders o
      WHERE o.user_id = ? ${status != null ? 'AND o.status = ?' : ''}
      ORDER BY o.created_at DESC
      LIMIT ? OFFSET ?
      ''',
      status != null
          ? [userId, status, limit, (page - 1) * limit]
          : [userId, limit, (page - 1) * limit],
    );

    final orders = <Order>[];
    for (final row in result.rowMaps) {
      final order = Order.fromRow(row);
      orders.add(
        Order(
          id: order.id,
          userId: order.userId,
          prescriptionId: order.prescriptionId,
          status: order.status,
          totalAmount: order.totalAmount,
          shippingAddress: order.shippingAddress,
          createdAt: order.createdAt,
          updatedAt: order.updatedAt,
          items: await _itemsOf(order.id),
          paymentStatus: order.paymentStatus,
        ),
      );
    }
    return orders;
  }

  /// Danh sách đơn cho admin.
  Future<List<Order>> listAll({
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final result = await _db.query(
      '''
      SELECT o.id, o.user_id, o.prescription_id, o.status, o.total_amount,
             o.shipping_address, o.created_at, o.updated_at, u.full_name,
             (SELECT p.status FROM payments p WHERE p.order_id = o.id
              ORDER BY p.id DESC LIMIT 1) AS payment_status
      FROM orders o
      JOIN users u ON u.id = o.user_id
      ${status != null ? 'WHERE o.status = ?' : ''}
      ORDER BY o.created_at DESC
      LIMIT ? OFFSET ?
      ''',
      status != null
          ? [status, limit, (page - 1) * limit]
          : [limit, (page - 1) * limit],
    );

    final orders = <Order>[];
    for (final row in result.rowMaps) {
      final map = row;
      final order = Order.fromRow(map);
      orders.add(
        Order(
          id: order.id,
          userId: order.userId,
          prescriptionId: order.prescriptionId,
          status: order.status,
          totalAmount: order.totalAmount,
          shippingAddress: order.shippingAddress,
          createdAt: order.createdAt,
          updatedAt: order.updatedAt,
          items: await _itemsOf(order.id),
          paymentStatus: order.paymentStatus,
        ),
      );
    }
    return orders;
  }

  Future<List<OrderItem>> _itemsOf(int orderId) async {
    final result = await _db.query(
      'SELECT * FROM order_items WHERE order_id = ? ORDER BY id ASC',
      [orderId],
    );
    return result.rowMaps.map(OrderItem.fromRow).toList();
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
    required String? shippingAddress,
  }) async {
    final result = await tx.query(
      '''
      INSERT INTO orders
        (user_id, prescription_id, status, total_amount, shipping_address)
      VALUES (?, ?, ?, ?, ?)
      ''',
      [
        userId,
        prescriptionId,
        status.value,
        double.parse(totalAmount.toStringAsFixed(2)),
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
          // Chốt tên & giá tại thời điểm tạo order (mục 26).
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
      SELECT o.id, o.user_id, o.prescription_id, o.status, o.total_amount,
             o.shipping_address, o.created_at, o.updated_at,
             (SELECT p.status FROM payments p WHERE p.order_id = o.id
              ORDER BY p.id DESC LIMIT 1) AS payment_status
      FROM orders o
      WHERE o.id = ? ${userId != null ? 'AND o.user_id = ?' : ''}
      ''',
      userId != null ? [orderId, userId] : [orderId],
    );
    if (result.isEmpty) return null;

    final order = Order.fromRow(result.firstRow!);
    final itemRows = await executor.query(
      'SELECT * FROM order_items WHERE order_id = ? ORDER BY id ASC',
      [orderId],
    );

    return Order(
      id: order.id,
      userId: order.userId,
      prescriptionId: order.prescriptionId,
      status: order.status,
      totalAmount: order.totalAmount,
      shippingAddress: order.shippingAddress,
      createdAt: order.createdAt,
      updatedAt: order.updatedAt,
      items: itemRows.rowMaps.map(OrderItem.fromRow).toList(),
      paymentStatus: order.paymentStatus,
    );
  }

  Future<String?> _defaultAddress(int userId, {SqlExecutor? executor}) async {
    final runner = executor ?? _db;
    final result = await runner.query(
      'SELECT address FROM users WHERE id = ?',
      [userId],
    );
    if (result.isEmpty) return null;
    return result.first['address'] as String?;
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

  String _generateTransactionCode() {
    final random = Random();
    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final suffix = List.generate(4, (_) => random.nextInt(10)).join();
    return 'MOCK$stamp$suffix';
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
