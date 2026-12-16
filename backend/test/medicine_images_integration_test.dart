import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/db/database.dart';
import 'package:backend/src/repositories/cart_repository.dart';
import 'package:backend/src/repositories/medicine_repository.dart';
import 'package:backend/src/services/order_service.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/upload.dart';
import 'package:test/test.dart';

void main() {
  test('saveMedicineImage validates extension/magic bytes and writes file', () async {
    final tempDir = await Directory.systemTemp.createTemp('med_upload_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    // Minimal valid 1x1 PNG signature bytes
    const pngBytes = <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    ];
    final uploaded = await saveMedicineImage(
      bytes: pngBytes,
      filename: 'box_photo.png',
      uploadDir: tempDir.path,
      maxBytes: 1024 * 1024,
      publicBaseUrl: 'http://127.0.0.1:8081',
    );

    expect(uploaded.relativePath, startsWith('/files/medicines/med_'));
    expect(uploaded.relativePath, endsWith('.png'));
    expect(uploaded.size, pngBytes.length);
    expect(File(uploaded.absolutePath).existsSync(), isTrue);

    // Reject disallowed extension (.bmp) and spoofed PNG signature
    await expectLater(
      () => saveMedicineImage(
        bytes: [0x42, 0x4D, 0x00, 0x00],
        filename: 'image.bmp',
        uploadDir: tempDir.path,
        maxBytes: 1024 * 1024,
        publicBaseUrl: 'http://127.0.0.1:8081',
      ),
      throwsA(
        isA<AppException>().having((e) => e.code, 'code', 'INVALID_FILE_TYPE'),
      ),
    );
    await expectLater(
      () => saveMedicineImage(
        bytes: [0x01, 0x02, 0x03, 0x04],
        filename: 'spoof.jpg',
        uploadDir: tempDir.path,
        maxBytes: 1024 * 1024,
        publicBaseUrl: 'http://127.0.0.1:8081',
      ),
      throwsA(
        isA<AppException>().having(
          (e) => e.code,
          'code',
          'INVALID_FILE_SIGNATURE',
        ),
      ),
    );
  });

  test(
    'Medicine image_url CRUD/clear, listInventory JOIN & OrderItem image_url on ai_pharmacy_test',
    () async {
      expect(Platform.environment['MYSQL_DATABASE'], 'ai_pharmacy_test');
      final config = AppConfig.loadSync();
      final db = Database(config);
      final actual = await db.query('SELECT DATABASE() AS db');
      expect(actual.first['db'], 'ai_pharmacy_test');

      final repo = MedicineRepository(db);
      final cartRepo = CartRepository(db);
      final orderService = OrderService(
        db,
        config: config,
        resolveBaseUrl: () async => 'http://127.0.0.1:8081',
      );

      final roleRow = await db.query("SELECT id FROM roles WHERE name = 'USER'");
      final roleId = (roleRow.first['id'] as num).toInt();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final userInsert = await db.query(
        'INSERT INTO users (full_name, email, password_hash, role_id) '
        "VALUES ('Image Test Buyer', ?, 'hash', ?)",
        ['img-buyer-$stamp@example.test', roleId],
      );
      final userId = userInsert.insertedId;

      final med = await repo.create(
        categoryId: null,
        name: 'Thuốc Ảnh Test $stamp',
        unit: 'Hộp',
        price: 55000,
        stock: 20,
        imageUrl: '/files/medicines/real_01_paracetamol_stella.jpg',
        saleClassification: 'OTC',
        classificationSource: 'test',
        onlineSaleAllowed: true,
      );

      final medNoImage = await repo.create(
        categoryId: null,
        name: 'Thuốc Không Ảnh $stamp',
        unit: 'Hộp',
        price: 30000,
        stock: 15,
      );
      final createdOrderIds = <int>[];

      try {
        expect(
          med.imageUrl,
          '/files/medicines/real_01_paracetamol_stella.jpg',
        );
        expect(medNoImage.imageUrl, isNull);

        // Inventory JOIN medicines includes image_url
        final inv = await repo.listInventory(search: 'Thuốc Ảnh Test $stamp');
        expect(inv.items.length, 1);
        expect(
          inv.items.first.imageUrl,
          '/files/medicines/real_01_paracetamol_stella.jpg',
        );
        expect(inv.items.first.stock, 20);

        // Order items from listOf, findById and listAll include m.image_url
        await cartRepo.addItem(
          userId: userId,
          medicineId: med.id,
          quantity: 2,
        );
        final order = await orderService.createFromCart(
          userId: userId,
          paymentMethod: 'QR',
        );
        createdOrderIds.add(order.id);

        expect(order.items, hasLength(1));
        expect(
          order.items.first.imageUrl,
          '/files/medicines/real_01_paracetamol_stella.jpg',
        );

        final myOrders = await orderService.listOf(userId);
        expect(
          myOrders.firstWhere((o) => o.id == order.id).items.first.imageUrl,
          '/files/medicines/real_01_paracetamol_stella.jpg',
        );

        final adminOrders = await orderService.listAll(limit: 50);
        expect(
          adminOrders.firstWhere((o) => o.id == order.id).items.first.imageUrl,
          '/files/medicines/real_01_paracetamol_stella.jpg',
        );

        // Clear image_url back to NULL
        final cleared = await repo.update(med.id, clearImageUrl: true);
        expect(cleared.imageUrl, isNull);
      } finally {
        for (final orderId in createdOrderIds) {
          await db.query('DELETE FROM payments WHERE order_id = ?', [orderId]);
          await db.query(
            'DELETE FROM order_items WHERE order_id = ?',
            [orderId],
          );
          await db.query('DELETE FROM orders WHERE id = ?', [orderId]);
        }
        await cartRepo.clear(userId);
        await db.query('DELETE FROM carts WHERE user_id = ?', [userId]);
        await db.query('DELETE FROM users WHERE id = ?', [userId]);
        await db.query('DELETE FROM inventory WHERE medicine_id = ?', [med.id]);
        await db.query(
          'DELETE FROM inventory WHERE medicine_id = ?',
          [medNoImage.id],
        );
        await db.query('DELETE FROM medicines WHERE id = ?', [med.id]);
        await db.query('DELETE FROM medicines WHERE id = ?', [medNoImage.id]);
        await db.close();
      }
    },
  );
}
