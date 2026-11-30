import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/db/database.dart';
import 'package:backend/src/services/order_service.dart';
import 'package:test/test.dart';

class _FailOnPaymentInsert implements SqlExecutor {
  _FailOnPaymentInsert(this.delegate);
  final SqlExecutor delegate;

  @override
  Future<DbResult> query(String sql, [List<Object?>? parameters]) {
    if (sql.trimLeft().toUpperCase().startsWith('INSERT INTO PAYMENTS')) {
      throw StateError('TEST_ONLY_PAYMENT_INSERT_FAILURE');
    }
    return delegate.query(sql, parameters);
  }
}

class _FailingPaymentDatabase extends Database {
  _FailingPaymentDatabase(super.config);

  @override
  Future<T> transaction<T>(Future<T> Function(SqlExecutor tx) action) =>
      super.transaction((tx) => action(_FailOnPaymentInsert(tx)));
}

void main() {
  test(
    'payment insert failure rolls back PAID claim and inventory deduction',
    () async {
      // The actual connection, not just env config, must be the test DB.
      expect(Platform.environment['MYSQL_DATABASE'], 'ai_pharmacy_test');
      final db = _FailingPaymentDatabase(AppConfig.loadSync());
      final actual = await db.query('SELECT DATABASE() AS db');
      expect(actual.first['db'], 'ai_pharmacy_test');
      final fixture = await db.query('''
        SELECT m.id, m.name, m.price, m.unit, m.sale_classification,
               m.online_sale_allowed, m.purchase_limit_enabled,
               i.quantity AS stock
        FROM medicines m JOIN inventory i ON i.medicine_id = m.id
        WHERE m.id = 2
      ''');
      expect(fixture.isNotEmpty, isTrue);
      final medicine = fixture.first;
      expect(medicine['sale_classification'], 'OTC');
      expect((medicine['stock'] as num).toInt(), greaterThan(0));
      final user = await db.query(
        "SELECT id FROM users WHERE email = 'user@aipharmacy.vn'",
      );
      expect(user.isNotEmpty, isTrue);
      final userId = (user.first['id'] as num).toInt();
      final onlineBefore = (medicine['online_sale_allowed'] as num).toInt();
      final limitBefore = (medicine['purchase_limit_enabled'] as num).toInt();
      final stockBefore = (medicine['stock'] as num).toInt();
      final price = (medicine['price'] as num).toDouble();
      var orderId = 0;
      try {
        await db.query(
          'UPDATE medicines SET online_sale_allowed = 1, '
          'purchase_limit_enabled = 0 WHERE id = 2',
        );
        final created = await db.query(
          "INSERT INTO orders (user_id,status,total_amount) "
          "VALUES (?,'PENDING_PAYMENT',?)",
          [userId, price],
        );
        orderId = created.insertedId;
        await db.query(
          'INSERT INTO order_items '
          '(order_id,medicine_id,medicine_name,quantity,unit_price,'
          'total_price,unit_snapshot,classification_snapshot) '
          'VALUES (?,2,?,1,?,?,?,\'OTC\')',
          [orderId, medicine['name'], price, price, medicine['unit']],
        );
        await expectLater(
          OrderService(db).pay(orderId: orderId, userId: userId),
          throwsA(isA<StateError>()),
        );
        final state = await db.query(
          '''SELECT o.status, i.quantity AS stock,
                    (SELECT COUNT(*) FROM payments p WHERE p.order_id=o.id)
                      AS payment_count
             FROM orders o JOIN inventory i ON i.medicine_id=2
             WHERE o.id=?''',
          [orderId],
        );
        expect(state.first['status'], 'PENDING_PAYMENT');
        expect((state.first['stock'] as num).toInt(), stockBefore);
        expect((state.first['payment_count'] as num).toInt(), 0);
      } finally {
        await db.query(
          'UPDATE medicines SET online_sale_allowed = ?, '
          'purchase_limit_enabled = ? WHERE id = 2',
          [onlineBefore, limitBefore],
        );
        await db.close();
      }
    },
    skip: Platform.environment['V5_DB_INTEGRATION'] != '1',
  );
}
