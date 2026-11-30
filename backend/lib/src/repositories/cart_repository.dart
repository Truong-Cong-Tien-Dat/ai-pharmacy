/// Giỏ hàng (mục 23, 24, 36).
library;

import '../db/database.dart';
import '../models/models.dart';
import '../utils/response.dart';
import '../services/purchase_policy.dart';

class CartRepository {
  const CartRepository(this._db);

  final Database _db;

  /// Mỗi user có đúng 1 giỏ (uq_carts_user), tạo lười khi cần.
  Future<int> cartIdFor(int userId) async {
    final existing = await _db.query(
      'SELECT id FROM carts WHERE user_id = ?',
      [userId],
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;

    final created = await _db.query(
      'INSERT INTO carts (user_id) VALUES (?)',
      [userId],
    );
    return created.insertedId;
  }

  /// Tổng hợp giỏ hàng: danh sách + tổng số lượng + tổng tiền (mục 6.5).
  Future<Map<String, dynamic>> summaryOf(int userId) async {
    final items = await itemsOf(userId);
    final total = items.fold<double>(0, (sum, item) => sum + item.totalPrice);
    return {
      'items': items.map((e) => e.toJson()).toList(),
      'total_items': items.fold<int>(0, (sum, e) => sum + e.quantity),
      'total_price': double.parse(total.toStringAsFixed(2)),
    };
  }

  Future<List<CartItem>> itemsOf(int userId) async {
    final result = await _db.query(
      '''
      SELECT ci.id, ci.medicine_id, ci.quantity, ci.price,
             m.name, m.image_url, m.unit,
             COALESCE(i.quantity, 0) AS stock
      FROM cart_items ci
      JOIN carts c ON c.id = ci.cart_id
      JOIN medicines m ON m.id = ci.medicine_id
      LEFT JOIN inventory i ON i.medicine_id = m.id
      WHERE c.user_id = ?
      ORDER BY ci.created_at DESC
      ''',
      [userId],
    );
    return result.rowMaps.map(CartItem.fromRow).toList();
  }

  /// Thêm thuốc vào giỏ. Nếu đã có thì cộng dồn số lượng.
  Future<void> addItem({
    required int userId,
    required int medicineId,
    required int quantity,
  }) async {
    final medicine = await _db.query(
      'SELECT id, price, is_active FROM medicines WHERE id = ?',
      [medicineId],
    );
    if (medicine.isEmpty) {
      throw AppException.notFound('Không tìm thấy thuốc');
    }
    if (((medicine.first['is_active'] as int?) ?? 1) != 1) {
      throw AppException.badRequest(
        'Thuốc này đã ngừng kinh doanh',
        code: 'MEDICINE_INACTIVE',
      );
    }

    final price = (medicine.first['price'] as num?)?.toDouble() ?? 0;
    final stock = await stockOf(medicineId);
    if (quantity > stock) {
      throw AppException.unprocessable(
        'Kho chỉ còn $stock sản phẩm',
        code: 'INSUFFICIENT_STOCK',
        details: {'requested': quantity, 'available': stock},
      );
    }

    final cartId = await cartIdFor(userId);
    final existing = await _db.query(
      'SELECT id, quantity FROM cart_items WHERE cart_id = ? AND medicine_id = ?',
      [cartId, medicineId],
    );

    if (existing.isNotEmpty) {
      final itemId = existing.first['id'] as int;
      final currentQty = (existing.first['quantity'] as int?) ?? 0;
      final newQty = currentQty + quantity;
      await PurchasePolicy.ensure(
        _db,
        userId: userId,
        medicineId: medicineId,
        quantity: newQty,
      );
      if (newQty > stock) {
        throw AppException.unprocessable(
          'Giỏ đang có $currentQty, kho chỉ còn $stock sản phẩm',
          code: 'INSUFFICIENT_STOCK',
          details: {'requested': newQty, 'available': stock},
        );
      }
      await _db.query(
        'UPDATE cart_items SET quantity = ?, price = ? WHERE id = ?',
        [newQty, price, itemId],
      );
      return;
    }

    await PurchasePolicy.ensure(
      _db,
      userId: userId,
      medicineId: medicineId,
      quantity: quantity,
    );

    await _db.query(
      'INSERT INTO cart_items (cart_id, medicine_id, quantity, price) '
      'VALUES (?, ?, ?, ?)',
      [cartId, medicineId, quantity, price],
    );
  }

  Future<void> updateItemQuantity({
    required int userId,
    required int itemId,
    required int quantity,
  }) async {
    final item = await _findOwnedItem(userId, itemId);
    await PurchasePolicy.ensure(
      _db,
      userId: userId,
      medicineId: item['medicine_id'] as int,
      quantity: quantity,
    );
    final stock = await stockOf(item['medicine_id'] as int);
    if (quantity > stock) {
      throw AppException.unprocessable(
        'Kho chỉ còn $stock sản phẩm',
        code: 'INSUFFICIENT_STOCK',
        details: {'requested': quantity, 'available': stock},
      );
    }
    await _db.query(
      'UPDATE cart_items SET quantity = ? WHERE id = ?',
      [quantity, itemId],
    );
  }

  Future<void> removeItem({
    required int userId,
    required int itemId,
  }) async {
    await _findOwnedItem(userId, itemId);
    await _db.query('DELETE FROM cart_items WHERE id = ?', [itemId]);
  }

  Future<void> clear(int userId) async {
    final cartId = await cartIdFor(userId);
    await _db.query('DELETE FROM cart_items WHERE cart_id = ?', [cartId]);
  }

  Future<int> stockOf(int medicineId) async {
    final result = await _db.query(
      'SELECT quantity FROM inventory WHERE medicine_id = ?',
      [medicineId],
    );
    if (result.isEmpty) return 0;
    return (result.first['quantity'] as int?) ?? 0;
  }

  /// Lấy item nhưng kiểm tra thuộc sở hữu của user -> chặn IDOR.
  Future<Map<String, dynamic>> _findOwnedItem(int userId, int itemId) async {
    final result = await _db.query(
      '''
      SELECT ci.id, ci.medicine_id, ci.quantity, ci.cart_id
      FROM cart_items ci
      JOIN carts c ON c.id = ci.cart_id
      WHERE ci.id = ? AND c.user_id = ?
      ''',
      [itemId, userId],
    );
    if (result.isEmpty) {
      throw AppException.notFound('Không tìm thấy sản phẩm trong giỏ hàng');
    }
    return result.firstRow!;
  }
}
