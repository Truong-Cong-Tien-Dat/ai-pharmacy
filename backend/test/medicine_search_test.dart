import 'dart:convert';
import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/db/database.dart';
import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/models.dart';
import 'package:backend/src/repositories/medicine_repository.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/text_normalizer.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../routes/api/v1/admin/inventory/index.dart' as admin_inventory_route;
import '../routes/api/v1/admin/medicines/index.dart' as admin_medicines_route;
import '../routes/api/v1/medicines/index.dart' as medicines_route;
import '../routes/api/v1/medicines/suggestions.dart' as suggestions_route;

Medicine _med({
  required int id,
  required String name,
  String? genericName,
  String? brandName,
  bool isActive = true,
  int stock = 10,
  String classification = 'OTC',
}) {
  return Medicine(
    id: id,
    categoryId: 1,
    name: name,
    genericName: genericName,
    brandName: brandName,
    dosage: '500mg',
    unit: 'Hộp',
    packagingSpec: 'Hộp 3 vỉ x 10 viên',
    description: null,
    price: 50000,
    imageUrl: '/files/medicines/demo.jpg',
    stock: stock,
    isActive: isActive,
    saleClassification: classification,
  );
}

void main() {
  group('foldVietnameseSearch & MedicineRepository.rankSearchMatches (unit)', () {
    test('chuẩn hoá bỏ dấu tiếng Việt, chuyển đ -> d và gộp khoảng trắng', () {
      expect(foldVietnameseSearch('  Thuốc   viêm   xoang  '), 'thuoc viem xoang');
      expect(foldVietnameseSearch('Đau đầu - Hạ sốt'), 'dau dau - ha sot');
      expect(foldVietnameseSearch('CANXI + Vitamin D'), 'canxi + vitamin d');
      expect(foldVietnameseSearch('Bổ Phế Nam Hà'), 'bo phe nam ha');
    });

    test('xếp hạng theo 4 cấp độ liên quan và lọc activeOnly đúng giữa Khách vs Admin', () {
      final candidates = [
        _med(id: 1, name: 'Viên uống An Khang', genericName: 'Cao thuốc nam'),
        _med(id: 2, name: 'Siro thuốc bổ phế'),
        _med(id: 3, name: 'Thuốc Bổ Phế', brandName: 'PharmaVN'),
        _med(id: 4, name: 'Thuốc An Khang'),
        _med(id: 5, name: 'Thuốc cũ đã ẩn', isActive: false),
        _med(id: 6, name: 'Canxi + Vitamin D'),
      ];

      final customer = MedicineRepository.rankSearchMatches(
        '  thuoc  ',
        candidates,
        activeOnly: true,
        limit: 6,
      );
      expect(
        customer.map((m) => m.name).toList(),
        [
          'Thuốc An Khang',
          'Thuốc Bổ Phế',
          'Siro thuốc bổ phế',
          'Viên uống An Khang',
        ],
      );
      expect(customer.any((m) => !m.isActive), isFalse);

      final admin = MedicineRepository.rankSearchMatches(
        'thuoc',
        candidates,
        activeOnly: false,
        limit: 6,
      );
      expect(
        admin.map((m) => m.name).toList(),
        [
          'Thuốc An Khang',
          'Thuốc Bổ Phế',
          'Thuốc cũ đã ẩn',
          'Siro thuốc bổ phế',
          'Viên uống An Khang',
        ],
      );
      expect(admin[2].isActive, isFalse);

      final diacriticFree = MedicineRepository.rankSearchMatches(
        'viem xoang',
        [
          _med(id: 10, name: 'Xịt mũi'),
          _med(id: 11, name: 'Thuốc viêm xoang ABC'),
        ],
      );
      expect(diacriticFree.map((m) => m.name).toList(), ['Thuốc viêm xoang ABC']);

      final json = candidates[2].toJson();
      expect(json['id'], 3);
      expect(json['name'], 'Thuốc Bổ Phế');
      expect(json['image_url'], '/files/medicines/demo.jpg');
      expect(json['packaging_spec'], 'Hộp 3 vỉ x 10 viên');
      expect(json['prescription_type'], 'OTC');
      expect(json['stock_quantity'], 10);
      expect(json['is_active'], true);
    });
  });

  test(
    'Live search SQL + routes /medicines, /medicines/suggestions, /admin/medicines, /admin/inventory',
    () async {
      final config = AppConfig.loadSync();
      final db = Database(config);
      final actual = await db.query('SELECT DATABASE() AS db');
      if (Platform.environment['V5_DB_INTEGRATION'] != '1' ||
          actual.first['db']?.toString() != 'ai_pharmacy_test') {
        await db.close();
        markTestSkipped(
          'Cần chạy với MYSQL_DATABASE=ai_pharmacy_test và V5_DB_INTEGRATION=1',
        );
        return;
      }

      final app = AppContext.create(config);
      final repo = app.medicineRepository;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final insertedIds = <int>[];

      Future<int> createMed({
        required String name,
        String? generic,
        String? brand,
        String classification = 'OTC',
        int stock = 15,
        bool active = true,
      }) async {
        final created = await repo.create(
          categoryId: null,
          name: name,
          genericName: generic,
          brandName: brand,
          unit: 'Hộp',
          packagingSpec: 'Hộp 2 vỉ x 10 viên',
          price: 65000,
          stock: stock,
          saleClassification: classification,
          classificationSource: 'Search Integration Test',
        );
        if (!active) {
          await repo.update(created.id, isActive: false);
        }
        insertedIds.add(created.id);
        return created.id;
      }

      Handler mountRoute(Handler h) => h
          .use(errorHandler)
          .use(provider<AppContext>((_) => app));

      final router = (RequestContext ctx) async {
        final p = ctx.request.uri.path;
        if (p == '/api/v1/medicines/suggestions') {
          return mountRoute(suggestions_route.onRequest)(ctx);
        }
        if (p == '/api/v1/medicines') {
          return mountRoute(medicines_route.onRequest)(ctx);
        }
        if (p == '/api/v1/admin/medicines') {
          return mountRoute(admin_medicines_route.onRequest)(ctx);
        }
        if (p == '/api/v1/admin/inventory') {
          return mountRoute(admin_inventory_route.onRequest)(ctx);
        }
        return Response(statusCode: 404);
      };

      final server = await serve(router, InternetAddress.loopbackIPv4, 0);
      final client = HttpClient();

      Future<({int status, Map<String, dynamic> body})> getJson(
        String pathAndQuery, {
        String? token,
      }) async {
        final req = await client.getUrl(
          Uri.parse('http://127.0.0.1:${server.port}$pathAndQuery'),
        );
        if (token != null) {
          req.headers.set('authorization', 'Bearer $token');
        }
        final res = await req.close();
        final raw = await res.transform(utf8.decoder).join();
        return (
          status: res.statusCode,
          body: jsonDecode(raw) as Map<String, dynamic>,
        );
      }

      final userToken = app.jwt.createAccessToken(
        userId: 999901,
        email: 'user-search@example.test',
        role: 'USER',
      );
      final adminToken = app.jwt.createAccessToken(
        userId: 999902,
        email: 'admin-search@example.test',
        role: 'ADMIN',
      );

      try {
        await createMed(
          name: 'Viên uống Thảo Mộc $stamp',
          generic: 'Cao thuocsearch$stamp',
          brand: 'HerbalCare',
          stock: 12,
        );
        await createMed(
          name: 'Siro hỗ trợ thuocsearch$stamp',
          generic: 'Thảo dược',
          stock: 22,
        );
        await createMed(
          name: 'Thuocsearch$stamp Bổ Phế',
          generic: 'Xuyên bối mẫu',
          stock: 30,
        );
        await createMed(
          name: 'Thuocsearch$stamp An Khang Đỏ',
          generic: 'Đương quy',
          classification: 'RX',
          stock: 40,
        );
        await createMed(
          name: 'Thuocsearch$stamp Đang Ẩn',
          generic: 'Hoạt chất ẩn',
          stock: 0,
          active: false,
        );

        final qToken = 'thuocsearch$stamp';

        // 1. Customer /medicines?q=...&limit=6 -> excludes inactive, ranks startsWith > contains > generic
        final resCust = await getJson('/api/v1/medicines?q=$qToken&limit=6');
        expect(resCust.status, 200);
        final custItems =
            (resCust.body['data'] as List).cast<Map<String, dynamic>>();
        expect(
          custItems.map((e) => e['name']).toList(),
          [
            'Thuocsearch$stamp An Khang Đỏ',
            'Thuocsearch$stamp Bổ Phế',
            'Siro hỗ trợ thuocsearch$stamp',
            'Viên uống Thảo Mộc $stamp',
          ],
        );
        final sampleCust = custItems.first;
        expect(sampleCust['id'], isA<int>());
        expect(sampleCust['generic_name'], 'Đương quy');
        expect(sampleCust['packaging_spec'], 'Hộp 2 vỉ x 10 viên');
        expect(sampleCust['unit'], 'Hộp');
        expect(sampleCust['price'], 65000);
        expect(sampleCust['prescription_type'], 'RX');
        expect(sampleCust['stock_quantity'], 40);

        // 2. Customer /medicines/suggestions?q=an khang do&limit=6 (unaccented đ->d match)
        final resSug = await getJson(
          '/api/v1/medicines/suggestions?q=an%20khang%20do&limit=6',
        );
        expect(resSug.status, 200);
        final sugItems =
            (resSug.body['data'] as List).cast<Map<String, dynamic>>();
        expect(
          sugItems.any((e) => e['name'] == 'Thuocsearch$stamp An Khang Đỏ'),
          isTrue,
        );
        expect(
          sugItems.any((e) => e['name'] == 'Thuocsearch$stamp Đang Ẩn'),
          isFalse,
        );

        // 3. Admin routes enforce auth (401) & ADMIN role (403)
        final unauth = await getJson('/api/v1/admin/medicines?q=$qToken&limit=6');
        expect(unauth.status, 401);

        final forbidden = await getJson(
          '/api/v1/admin/medicines?q=$qToken&limit=6',
          token: userToken,
        );
        expect(forbidden.status, 403);

        // 4. Admin /admin/medicines & /admin/inventory include is_active = 0 with full fields
        final resAdminMed = await getJson(
          '/api/v1/admin/medicines?q=$qToken&limit=6',
          token: adminToken,
        );
        expect(resAdminMed.status, 200);
        final adminMedItems =
            (resAdminMed.body['data'] as List).cast<Map<String, dynamic>>();
        expect(adminMedItems.length, 5);
        final hiddenMed = adminMedItems.firstWhere(
          (e) => e['name'] == 'Thuocsearch$stamp Đang Ẩn',
        );
        expect(hiddenMed['is_active'], false);
        expect(hiddenMed['stock_quantity'], 0);
        expect(hiddenMed['packaging_spec'], 'Hộp 2 vỉ x 10 viên');
        expect(hiddenMed['prescription_type'], 'OTC');

        final resAdminInv = await getJson(
          '/api/v1/admin/inventory?q=$qToken&limit=6',
          token: adminToken,
        );
        expect(resAdminInv.status, 200);
        final adminInvItems =
            (resAdminInv.body['data'] as List).cast<Map<String, dynamic>>();
        expect(adminInvItems.length, 5);
        expect(
          adminInvItems.any(
            (e) =>
                e['name'] == 'Thuocsearch$stamp Đang Ẩn' &&
                e['is_active'] == false,
          ),
          isTrue,
        );
      } finally {
        client.close(force: true);
        await server.close(force: true);
        for (final id in insertedIds) {
          await db.query('DELETE FROM inventory WHERE medicine_id = ?', [id]);
          await db.query('DELETE FROM medicines WHERE id = ?', [id]);
        }
        await db.close();
        await app.db.close();
      }
    },
  );
}
