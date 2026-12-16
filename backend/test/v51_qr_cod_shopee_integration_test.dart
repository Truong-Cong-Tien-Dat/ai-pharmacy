import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/db/database.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/repositories/cart_repository.dart';
import 'package:backend/src/services/auth_service.dart';
import 'package:backend/src/services/order_service.dart';
import 'package:backend/src/services/purchase_policy.dart';
import 'package:backend/src/utils/jwt.dart';
import 'package:backend/src/utils/response.dart';
import 'package:test/test.dart';

void main() {
  test(
    'QR, COD stock reserve/restore, Shopee 4-step transitions, rolling limit & issue flow',
    () async {
      expect(Platform.environment['MYSQL_DATABASE'], 'ai_pharmacy_test');
      final config = AppConfig.loadSync();
      final db = Database(config);
      final actual = await db.query('SELECT DATABASE() AS db');
      expect(actual.first['db'], 'ai_pharmacy_test');

      final roleRow = await db.query("SELECT id FROM roles WHERE name = 'USER'");
      expect(roleRow.isNotEmpty, isTrue);
      final roleId = (roleRow.first['id'] as num).toInt();
      final testEmail =
          'v51-test-${DateTime.now().microsecondsSinceEpoch}@example.test';
      final createdUser = await db.query(
        'INSERT INTO users (full_name, email, password_hash, role_id) '
        "VALUES ('V5.1 Test Buyer', ?, 'test-hash', ?)",
        [testEmail, roleId],
      );
      final userId = createdUser.insertedId;

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final createdMed = await db.query(
        '''
        INSERT INTO medicines
          (name, unit, price, is_active, search_key, sale_classification,
           online_sale_allowed, purchase_limit_enabled, max_purchase_quantity,
           purchase_limit_days)
        VALUES (?, 'Hộp', 45000, 1, ?, 'OTC', 1, 1, 1, 30)
        ''',
        ['Thuốc Test V5.1 $stamp', 'thuoc test v51 $stamp'],
      );
      final medicineId = createdMed.insertedId;
      const stockBefore = 25;
      await db.query(
        'INSERT INTO inventory (medicine_id, quantity) VALUES (?, ?)',
        [medicineId, stockBefore],
      );

      final orderService = OrderService(
        db,
        config: config,
        resolveBaseUrl: () async => 'http://192.168.88.173:8081',
      );
      final cartRepo = CartRepository(db);
      final createdOrderIds = <int>[];

      try {
        await cartRepo.clear(userId);

        // 1. COD: deducts inventory immediately & sets PENDING_CONFIRMATION.
        await cartRepo.addItem(
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );
        final codOrder = await orderService.createFromCart(
          userId: userId,
          paymentMethod: 'COD',
        );
        createdOrderIds.add(codOrder.id);

        expect(codOrder.status, OrderStatus.pendingConfirmation);
        expect(codOrder.paymentMethod, 'COD');
        expect(codOrder.paymentStatus, PaymentStatus.pending);
        expect(codOrder.transactionCode, startsWith('COD'));

        final stockAfterCod = await cartRepo.stockOf(medicineId);
        expect(stockAfterCod, stockBefore - 1);

        // COD in PENDING_CONFIRMATION counts against 30-day rolling limit.
        await expectLater(
          PurchasePolicy.ensure(
            db,
            userId: userId,
            medicineId: medicineId,
            quantity: 1,
          ),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              'PURCHASE_LIMIT_REACHED',
            ),
          ),
        );

        // 2. Cancelling COD order at PENDING_CONFIRMATION restores inventory & limit.
        final cancelledCod = await orderService.cancel(codOrder.id, userId);
        expect(cancelledCod.status, OrderStatus.cancelled);
        expect(cancelledCod.paymentStatus, PaymentStatus.failed);
        expect(await cartRepo.stockOf(medicineId), stockBefore);
        await PurchasePolicy.ensure(
          db,
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );

        // 3. QR order: creates PENDING QR payment & qrPaymentUrl, keeps stock untouched until scan confirm.
        await cartRepo.addItem(
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );
        final qrOrder = await orderService.createFromCart(
          userId: userId,
          paymentMethod: 'QR',
        );
        createdOrderIds.add(qrOrder.id);

        expect(qrOrder.status, OrderStatus.pendingPayment);
        expect(qrOrder.paymentMethod, 'QR');
        expect(qrOrder.paymentStatus, PaymentStatus.pending);
        expect(qrOrder.transactionCode, startsWith('QR'));
        expect(
          qrOrder.qrPaymentUrl,
          'http://192.168.88.173:8081/pay/qr/${qrOrder.transactionCode}',
        );
        expect(await cartRepo.stockOf(medicineId), stockBefore);

        // Confirm via public QR endpoint logic -> deducts stock & moves to PENDING_CONFIRMATION.
        final firstConfirm = await orderService.payQrByCode(
          qrOrder.transactionCode!,
        );
        expect(firstConfirm.alreadyPaid, isFalse);
        expect(firstConfirm.order.status, OrderStatus.pendingConfirmation);
        expect(firstConfirm.payment.status, PaymentStatus.success);
        expect(await cartRepo.stockOf(medicineId), stockBefore - 1);

        // Idempotent second confirmation does not deduct stock again.
        final secondConfirm = await orderService.payQrByCode(
          qrOrder.transactionCode!,
        );
        expect(secondConfirm.alreadyPaid, isTrue);
        expect(await cartRepo.stockOf(medicineId), stockBefore - 1);

        // 4. COD order moves sequentially through Admin Shopee 4 steps and marks payment SUCCESS on DELIVERED.
        await db.query(
          'UPDATE medicines SET purchase_limit_enabled = 0 WHERE id = ?',
          [medicineId],
        );
        await cartRepo.addItem(
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );
        final shippedCod = await orderService.createFromCart(
          userId: userId,
          paymentMethod: 'COD',
        );
        createdOrderIds.add(shippedCod.id);
        expect(shippedCod.status, OrderStatus.pendingConfirmation);

        // Cannot report issue before DELIVERED.
        await expectLater(
          orderService.reportIssue(
            orderId: shippedCod.id,
            userId: userId,
            reportText: 'Chưa nhận được hàng',
          ),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              'INVALID_ORDER_STATUS',
            ),
          ),
        );

        // Skipping PREPARING throws conflict.
        await expectLater(
          orderService.updateStatus(
            orderId: shippedCod.id,
            status: 'DELIVERED',
          ),
          throwsA(isA<AppException>()),
        );

        final step2 = await orderService.updateStatus(
          orderId: shippedCod.id,
          status: 'PREPARING',
        );
        expect(step2.status, OrderStatus.preparing);

        final step3 = await orderService.updateStatus(
          orderId: shippedCod.id,
          status: 'SHIPPING',
        );
        expect(step3.status, OrderStatus.shipping);

        final step4 = await orderService.updateStatus(
          orderId: shippedCod.id,
          status: 'DELIVERED',
        );
        expect(step4.status, OrderStatus.delivered);
        expect(step4.paymentStatus, PaymentStatus.success);

        // 5. Issue reporting & Admin resolution.
        final reported = await orderService.reportIssue(
          orderId: shippedCod.id,
          userId: userId,
          reportText: 'Khách báo chưa nhận được gói hàng từ shipper',
        );
        expect(reported.issueStatus, OrderIssueStatus.open);
        expect(
          reported.issueReportText,
          'Khách báo chưa nhận được gói hàng từ shipper',
        );
        expect(reported.issueReportedAt, isNotNull);

        final resolved = await orderService.resolveIssue(orderId: shippedCod.id);
        expect(resolved.issueStatus, OrderIssueStatus.resolved);
      } finally {
        await cartRepo.clear(userId);
        for (final oid in createdOrderIds) {
          await db.query('DELETE FROM orders WHERE id = ?', [oid]);
        }
        await db.query('DELETE FROM medicines WHERE id = ?', [medicineId]);
        await db.query('DELETE FROM users WHERE id = ?', [userId]);
        await db.close();
      }
    },
    skip: Platform.environment['V5_DB_INTEGRATION'] != '1',
  );

  test(
    'AuthService.updateProfile updates user contact & per-order recipient overrides do not mutate users',
    () async {
      expect(Platform.environment['MYSQL_DATABASE'], 'ai_pharmacy_test');
      final config = AppConfig.loadSync();
      final db = Database(config);
      final roleRow = await db.query("SELECT id FROM roles WHERE name = 'USER'");
      final roleId = (roleRow.first['id'] as num).toInt();

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final testEmail = 'recipient-test-$stamp@example.test';
      final createdUser = await db.query(
        'INSERT INTO users (full_name, email, password_hash, phone, address, role_id) '
        "VALUES ('Khách Ban Đầu', ?, 'test-hash', '0900000001', 'Số 1 Đường Cũ', ?)",
        [testEmail, roleId],
      );
      final userId = createdUser.insertedId;

      final medRes = await db.query(
        '''
        INSERT INTO medicines
          (name, unit, price, is_active, search_key, sale_classification,
           online_sale_allowed, purchase_limit_enabled, max_purchase_quantity,
           purchase_limit_days)
        VALUES (?, 'Viên', 15000, 1, ?, 'OTC', 1, 0, NULL, NULL)
        ''',
        ['Recipient Test Med $stamp', 'recipient test med $stamp'],
      );
      final medicineId = medRes.insertedId;
      await db.query(
        'INSERT INTO inventory (medicine_id, quantity) VALUES (?, 50)',
        [medicineId],
      );

      final cartRepo = CartRepository(db);
      final authService = AuthService(
        db: db,
        jwt: JwtService(config),
        config: config,
      );
      final orderService = OrderService(
        db,
        config: config,
        resolveBaseUrl: () async => 'http://192.168.1.50:8081',
      );
      final createdOrderIds = <int>[];

      try {
        // 1. Update default contact profile on users.
        final updatedProfile = await authService.updateProfile(
          userId,
          fullName: 'Nguyễn Văn Mặc Định',
          phone: '0901234567',
          address: '100 Nguyễn Văn Linh, Đà Nẵng',
        );
        expect(updatedProfile.fullName, 'Nguyễn Văn Mặc Định');
        expect(updatedProfile.phone, '0901234567');
        expect(updatedProfile.address, '100 Nguyễn Văn Linh, Đà Nẵng');

        // 2. Cart order without overrides uses default profile from users.
        await cartRepo.addItem(
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );
        final defaultOrder = await orderService.createFromCart(
          userId: userId,
          paymentMethod: 'COD',
        );
        createdOrderIds.add(defaultOrder.id);
        expect(defaultOrder.recipientName, 'Nguyễn Văn Mặc Định');
        expect(defaultOrder.recipientPhone, '0901234567');
        expect(defaultOrder.shippingAddress, '100 Nguyễn Văn Linh, Đà Nẵng');

        // 3. Cart order with per-order recipient overrides does NOT mutate users.
        await cartRepo.addItem(
          userId: userId,
          medicineId: medicineId,
          quantity: 1,
        );
        final customOrder = await orderService.createFromCart(
          userId: userId,
          recipientName: 'Người Nhận Hộ',
          recipientPhone: '0988776655',
          shippingAddress: '250 Điện Biên Phủ',
          paymentMethod: 'COD',
        );
        createdOrderIds.add(customOrder.id);
        expect(customOrder.recipientName, 'Người Nhận Hộ');
        expect(customOrder.recipientPhone, '0988776655');
        expect(customOrder.shippingAddress, '250 Điện Biên Phủ');

        final profileAfterCustom = await authService.findProfile(userId);
        expect(profileAfterCustom.fullName, 'Nguyễn Văn Mặc Định');
        expect(profileAfterCustom.phone, '0901234567');
        expect(profileAfterCustom.address, '100 Nguyễn Văn Linh, Đà Nẵng');

        // 4. Updating recipient on non-DRAFT order is rejected.
        await expectLater(
          orderService.updateDraftRecipient(
            orderId: customOrder.id,
            userId: userId,
            recipientName: 'Không Hợp Lệ',
            hasRecipientName: true,
          ),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              'INVALID_ORDER_STATUS',
            ),
          ),
        );

        // 5. DRAFT order supports updateDraftRecipient & preserves values across checkoutDraft.
        final draftRes = await db.query(
          "INSERT INTO orders (user_id, status, total_amount, recipient_name, recipient_phone, shipping_address) "
          "VALUES (?, 'DRAFT', 15000, 'Nguyễn Văn Mặc Định', '0901234567', '100 Nguyễn Văn Linh, Đà Nẵng')",
          [userId],
        );
        final draftId = draftRes.insertedId;
        createdOrderIds.add(draftId);
        await db.query(
          "INSERT INTO order_items (order_id, medicine_id, medicine_name, quantity, unit_price, total_price, unit_snapshot) "
          "VALUES (?, ?, ?, 1, 15000, 15000, 'Viên')",
          [draftId, medicineId, 'Recipient Test Med $stamp'],
        );

        final updatedDraft = await orderService.updateDraftRecipient(
          orderId: draftId,
          userId: userId,
          recipientName: 'Trần Người Nhận Draft',
          hasRecipientName: true,
          recipientPhone: '0911223344',
          hasRecipientPhone: true,
          shippingAddress: '12 Hoàng Diệu',
          hasShippingAddress: true,
        );
        expect(updatedDraft.status, OrderStatus.draft);
        expect(updatedDraft.recipientName, 'Trần Người Nhận Draft');
        expect(updatedDraft.recipientPhone, '0911223344');
        expect(updatedDraft.shippingAddress, '12 Hoàng Diệu');

        // Verify users table remained completely untouched.
        final profileAfterDraftEdit = await authService.findProfile(userId);
        expect(profileAfterDraftEdit.fullName, 'Nguyễn Văn Mặc Định');
        expect(profileAfterDraftEdit.phone, '0901234567');

        // Checking out draft preserves custom recipient when optional params omitted.
        final checkedOutDraft = await orderService.checkoutDraft(
          draftId,
          userId,
          paymentMethod: 'COD',
        );
        expect(checkedOutDraft.status, OrderStatus.pendingConfirmation);
        expect(checkedOutDraft.recipientName, 'Trần Người Nhận Draft');
        expect(checkedOutDraft.recipientPhone, '0911223344');
        expect(checkedOutDraft.shippingAddress, '12 Hoàng Diệu');
      } finally {
        await cartRepo.clear(userId);
        for (final oid in createdOrderIds) {
          await db.query('DELETE FROM orders WHERE id = ?', [oid]);
        }
        await db.query('DELETE FROM medicines WHERE id = ?', [medicineId]);
        await db.query('DELETE FROM users WHERE id = ?', [userId]);
        await db.close();
      }
    },
    skip: Platform.environment['V5_DB_INTEGRATION'] != '1',
  );
}
