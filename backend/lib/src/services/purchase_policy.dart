/// V5 online-sale eligibility. This is an application policy, not medical advice.
import '../db/database.dart';
import '../utils/response.dart';

class PurchasePolicy {
  const PurchasePolicy._();

  /// Read-only, buyer-specific view for the storefront. The same `ensure`
  /// remains authoritative at every write and at final payment.
  static Future<Map<String, dynamic>> inspect(
    SqlExecutor db, {
    required int userId,
    required int medicineId,
    int quantity = 1,
  }) async {
    final medicineRows = await db.query(
      '''SELECT unit, purchase_limit_enabled, max_purchase_quantity,
                purchase_limit_days FROM medicines WHERE id = ?''',
      [medicineId],
    );
    if (medicineRows.isEmpty) throw AppException.notFound('Không tìm thấy thuốc');
    final medicine = medicineRows.first;
    final enabled = (medicine['purchase_limit_enabled'] as num?)?.toInt() == 1;
    final max = (medicine['max_purchase_quantity'] as num?)?.toInt();
    final days = (medicine['purchase_limit_days'] as num?)?.toInt();
    var bought = 0;
    String? nextEligibleLocalAt;
    int? utcOffsetMinutes;
    if (enabled && max != null && days != null && max > 0 && days > 0) {
      final history = await db.query(
        '''SELECT oi.quantity, oi.unit_snapshot,
                  DATE_FORMAT(DATE_ADD(p.created_at, INTERVAL ? DAY),
                    '%Y-%m-%dT%H:%i:%s') AS expires_local_at,
                  TIMESTAMPDIFF(MINUTE, UTC_TIMESTAMP(), NOW()) AS utc_offset_minutes
           FROM order_items oi
           JOIN orders o ON o.id = oi.order_id
           JOIN payments p ON p.order_id = o.id AND p.status = 'SUCCESS'
           WHERE o.user_id = ? AND oi.medicine_id = ?
             AND p.created_at > DATE_SUB(NOW(), INTERVAL ? DAY)
             AND o.status IN ('PAID','PROCESSING','COMPLETED')
           ORDER BY p.created_at, p.id''',
        [days, userId, medicineId, days],
      );
      for (final row in history.rowMaps) {
        bought += (row['quantity'] as num?)?.toInt() ?? 0;
      }
      var releaseNeeded = bought + quantity - max;
      if (releaseNeeded > 0) {
        for (final row in history.rowMaps) {
          releaseNeeded -= (row['quantity'] as num?)?.toInt() ?? 0;
          if (releaseNeeded <= 0) {
            nextEligibleLocalAt = row['expires_local_at']?.toString();
            utcOffsetMinutes =
                (row['utc_offset_minutes'] as num?)?.toInt();
            break;
          }
        }
      }
    }
    String? reasonCode;
    String? message;
    try {
      await ensure(
        db,
        userId: userId,
        medicineId: medicineId,
        quantity: quantity,
      );
    } on AppException catch (error) {
      reasonCode = error.code;
      message = error.message;
    }
    return {
      'medicine_id': medicineId,
      'can_purchase': reasonCode == null,
      'reason_code': reasonCode,
      'message': message,
      'requested_quantity': quantity,
      'unit': medicine['unit'],
      'purchase_limit_enabled': enabled,
      'max_quantity': enabled ? max : null,
      'period_days': enabled ? days : null,
      'already_purchased': bought,
      'remaining_quantity': enabled && max != null
          ? (max - bought).clamp(0, max)
          : null,
      'next_eligible_local_at': reasonCode == 'PURCHASE_LIMIT_REACHED'
          ? nextEligibleLocalAt
          : null,
      'utc_offset_minutes': reasonCode == 'PURCHASE_LIMIT_REACHED'
          ? utcOffsetMinutes
          : null,
    };
  }

  /// Read-only eligibility check. Payment callers serialize by locking the
  /// buyer row before invoking this method, so separate orders share a lock.
  static Future<void> ensure(
    SqlExecutor db, {
    required int userId,
    required int medicineId,
    required int quantity,
  }) async {
    final rows = await db.query(
      '''
      SELECT id, name, unit, is_active, sale_classification,
             online_sale_allowed, purchase_limit_enabled,
             max_purchase_quantity, purchase_limit_days, restriction_reason
      FROM medicines WHERE id = ?
    ''',
      [medicineId],
    );
    if (rows.isEmpty) throw AppException.notFound('Không tìm thấy thuốc');
    final row = rows.first;
    if ((row['is_active'] as num?)?.toInt() != 1) {
      throw AppException.conflict(
        'Sản phẩm đã ngừng kinh doanh',
        code: 'MEDICINE_INACTIVE',
      );
    }
    if (row['sale_classification'] != 'OTC') {
      throw AppException.conflict(
        row['sale_classification'] == 'RX'
            ? 'Thuốc kê đơn không được thanh toán trực tuyến'
            : 'Sản phẩm chưa được phân loại',
        code: row['sale_classification'] == 'RX'
            ? 'RX_ONLINE_PURCHASE_PROHIBITED'
            : 'MEDICINE_CLASSIFICATION_UNKNOWN',
      );
    }
    if ((row['online_sale_allowed'] as num?)?.toInt() != 1) {
      throw AppException.conflict(
        (row['restriction_reason'] as String?) ??
            'Sản phẩm chưa đủ điều kiện bán trực tuyến',
        code: 'ONLINE_SALE_PROHIBITED',
      );
    }
    if (quantity <= 0) {
      throw AppException.badRequest(
        'Số lượng phải lớn hơn 0',
        code: 'INVALID_QUANTITY',
      );
    }
    if ((row['purchase_limit_enabled'] as num?)?.toInt() != 1) return;
    final max = (row['max_purchase_quantity'] as num?)?.toInt() ?? 0;
    final days = (row['purchase_limit_days'] as num?)?.toInt() ?? 0;
    if (max <= 0 || days <= 0) {
      throw AppException.conflict(
        'Chính sách giới hạn mua chưa hợp lệ',
        code: 'INVALID_PURCHASE_POLICY',
      );
    }
    final bought = await db.query(
      '''
      SELECT COALESCE(SUM(oi.quantity), 0) AS total,
             SUM(CASE WHEN COALESCE(oi.unit_snapshot, '') <> ? THEN 1 ELSE 0 END)
               AS unit_mismatches
      FROM order_items oi
      JOIN orders o ON o.id = oi.order_id
      JOIN payments p ON p.order_id = o.id AND p.status = 'SUCCESS'
      WHERE o.user_id = ? AND oi.medicine_id = ?
        AND p.created_at > DATE_SUB(NOW(), INTERVAL ? DAY)
        AND o.status IN ('PAID','PROCESSING','COMPLETED')
    ''',
      [row['unit'], userId, medicineId, days],
    );
    if (((bought.first['unit_mismatches'] as num?)?.toInt() ?? 0) > 0) {
      throw AppException.conflict(
        'Đơn vị bán trong lịch sử khác hiện tại; cần kiểm tra chính sách',
        code: 'PURCHASE_UNIT_CHANGED',
      );
    }
    final already = (bought.first['total'] as num?)?.toInt() ?? 0;
    if (already + quantity > max) {
      throw AppException(
        409,
        'PURCHASE_LIMIT_REACHED',
        'Đã vượt giới hạn mua $max ${row['unit']} trong $days ngày',
        details: {
          'medicine_id': medicineId,
          'unit': row['unit'],
          'max_quantity': max,
          'already_purchased': already,
          'remaining_quantity': (max - already).clamp(0, max),
          'period_days': days,
        },
      );
    }
  }
}
