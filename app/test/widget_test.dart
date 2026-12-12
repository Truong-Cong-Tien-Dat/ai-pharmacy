/// Test widget cho ứng dụng.
///
/// Các test này không gọi mạng: ApiClient được thay bằng bản giả nên
/// phần kiểm thử tập trung vào giao diện và trạng thái.
library;

import 'package:ai_pharmacy/core/api/api_client.dart';
import 'package:ai_pharmacy/core/storage/storage_service.dart';
import 'package:ai_pharmacy/core/utils/formatters.dart';
import 'package:ai_pharmacy/features/auth/providers/auth_provider.dart';
import 'package:ai_pharmacy/features/prescription/providers/prescription_provider.dart';
import 'package:ai_pharmacy/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// ApiClient giả: mọi lời gọi mạng đều thất bại có kiểm soát.
class _FakeApiClient implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
        'Test không được gọi mạng: ${invocation.memberName}',
      );
}

class _NoTokenStore implements TokenStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('API network error hides browser transport detail from customer', () async {
    final client = ApiClient(
      tokenStore: _NoTokenStore(),
      httpClient: MockClient((_) async => throw http.ClientException('Failed to fetch')),
    );
    await expectLater(
      client.get('/medicines'),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'NETWORK_ERROR')
          .having((e) => e.message, 'message',
              'Không kết nối được máy chủ. Vui lòng thử lại.')),
    );
  });

  group('V5 medicine policy model', () {
    test('eligibility preview preserves backend sale unit and rolling period', () {
      final eligibility = PurchaseEligibility.fromJson({
        'can_purchase': false,
        'reason_code': 'PURCHASE_LIMIT_REACHED',
        'message': 'Đã đạt giới hạn mua',
        'unit': 'hộp',
        'purchase_limit_enabled': true,
        'max_quantity': 2,
        'period_days': 7,
        'already_purchased': 2,
        'remaining_quantity': 0,
        'next_eligible_local_at': '2026-12-01T10:00:00',
      });
      expect(eligibility.canPurchase, isFalse);
      expect(eligibility.reasonCode, 'PURCHASE_LIMIT_REACHED');
      expect(eligibility.unit, 'hộp');
      expect(eligibility.periodDays, 7);
      expect(eligibility.remainingQuantity, 0);
    });

    test('any in-stock medicine is purchasable in demo mode without pre-approval', () {
      final medicine = Medicine.fromJson({
        'id': 1, 'name': 'Sản phẩm thử', 'price': 1000, 'stock': 5,
        'sale_classification': 'OTC',
      });
      expect(medicine.canPurchaseOnline, isTrue);
    });

    test('technical restriction code is not shown as customer copy', () {
      final medicine = Medicine.fromJson({
        'id': 1,
        'name': 'Sản phẩm thử',
        'price': 1000,
        'stock': 5,
        'restriction_reason': 'TEST_POLICY_OFF',
      });
      expect(medicine.customerRestrictionReason, isNull);
    });

    test('all in-stock classifications (OTC, RX, UNKNOWN) show purchase action while out-of-stock stays blocked', () {
      Medicine parse(String classification, int stock) => Medicine.fromJson({
        'id': 1, 'name': 'Sản phẩm thử', 'price': 1000, 'stock': stock,
        'sale_classification': classification, 'online_sale_allowed': classification == 'OTC',
      });
      expect(parse('OTC', 5).canPurchaseOnline, isTrue);
      expect(parse('RX', 5).canPurchaseOnline, isTrue);
      expect(parse('UNKNOWN', 5).canPurchaseOnline, isTrue);
      expect(parse('RX', 0).canPurchaseOnline, isFalse);
      expect(parse('OTC', 0).canPurchaseOnline, isFalse);
    });
  });

  group('Formatters', () {
    test('numeric dates render without asynchronous locale initialization', () {
      expect(formatDateTime('2026-11-30T09:15:00'), '30/11/2026 09:15');
      expect(formatDate('2026-11-30T09:15:00'), '30/11/2026');
    });

    test('formatPrice theo kiểu Việt Nam', () {
      expect(formatPrice(40000), '40.000đ');
      expect(formatPrice(135000), '135.000đ');
      expect(formatPrice(0), '0đ');
      expect(formatPrice(1000), '1.000đ');
    });

    test('formatPrice làm tròn bỏ phần thập phân', () {
      // Giá lưu trong DB là số nguyên đồng.
      expect(formatPrice(40000.4), '40.000đ');
      expect(formatPrice(40000.6), '40.001đ');
    });

    test('formatNumber có dấu phân cách nghìn', () {
      expect(formatNumber(1500), '1.500');
    });

    test('formatMatchScore thành phần trăm', () {
      expect(formatMatchScore(0.9432), '94%');
      expect(formatMatchScore(1.0), '100%');
      expect(formatMatchScore(null), '');
    });
  });

  group('Model Order', () {
    test('payment status from API has a Vietnamese label', () {
      final order = Order.fromJson({
        'id': 1,
        'payment_status': 'SUCCESS',
      });
      expect(order.paymentStatusLabel, 'Thành công');
    });

    test('fromJson đọc đúng trường và suy ra nhãn tiếng Việt', () {
      final order = Order.fromJson({
        'id': 12,
        'order_no': 'HD000012',
        'status': 'PENDING_PAYMENT',
        'total_amount': 135000,
        'created_at': '2026-01-15T10:30:00Z',
        'items': [
          {'id': 1, 'medicine_name': 'Paracetamol', 'quantity': 20,
           'unit_price': 40000, 'total_price': 800000},
        ],
      });

      expect(order.orderNo, 'HD000012');
      expect(order.statusLabel, 'Chờ thanh toán');
      expect(order.canPay, isTrue);
      expect(order.isDraft, isFalse);
      expect(order.items, hasLength(1));
      expect(order.items.first.totalPrice, 800000);
    });

    test('đơn nháp không cho thanh toán trực tiếp', () {
      final order = Order.fromJson({
        'id': 1,
        'status': 'DRAFT',
        'total_amount': 1000,
        'created_at': '2026-01-01T00:00:00Z',
      });

      expect(order.isDraft, isTrue);
      expect(order.canPay, isFalse);
      expect(order.statusLabel, 'Nháp');
    });

    test('JSON thiếu trường không làm sập app', () {
      final order = Order.fromJson({'id': 5});

      expect(order.id, 5);
      expect(order.statusLabel, 'Nháp');
      expect(order.totalAmount, 0);
      expect(order.items, isEmpty);
    });
  });

  group('Model PrescriptionItem', () {
    PrescriptionItem build(Map<String, dynamic> overrides) =>
        PrescriptionItem.fromJson({
          'id': 1,
          'detected_name': 'Paracetamol 500mg',
          'detected_quantity': 20,
          ...overrides,
        });

    test('dòng khớp được kho', () {
      final item = build({
        'status': 'MATCHED',
        'medicine_id': 15,
        'medicine_name': 'Paracetamol Stella 500mg',
        'price': 40000,
        'stock': 250,
      });

      expect(item.isMatched, isTrue);
      expect(item.needsChoice, isFalse);
      expect(item.exceedsStock, isFalse);
      expect(item.lineTotal, 800000);
    });

    test('dòng chưa khớp cần người dùng chọn sản phẩm', () {
      final item = build({'status': 'NOT_FOUND'});

      expect(item.isMatched, isFalse);
      expect(item.needsChoice, isTrue);
    });

    test('dòng người dùng bỏ không được tính vào đơn', () {
      final item = build({'status': 'REJECTED'});
      expect(item.isRejected, isTrue);
    });

    test('thiếu hàng bị đánh dấu exceedsStock (mục 49)', () {
      final item = build({
        'status': 'MATCHED',
        'medicine_id': 4,
        'medicine_name': 'Amoxicillin ABC 500mg',
        'price': 62000,
        'stock': 8,
        'exceeds_stock': true,
      });

      expect(item.exceedsStock, isTrue);
      expect(item.effectiveQuantity, 20);
    });

    test('copyWith giữ nguyên các trường khác', () {
      final item = build({
        'status': 'MATCHED',
        'medicine_id': 15,
        'medicine_name': 'Paracetamol Stella 500mg',
        'price': 40000,
        'stock': 250,
      });

      final updated = item.copyWith(confirmedQuantity: 5);

      expect(updated.confirmedQuantity, 5);
      expect(updated.effectiveQuantity, 5);
      expect(updated.medicineId, 15);
      expect(updated.lineTotal, 200000);
    });

    test('parses V5 classification and online-sale eligibility on items and suggestions', () {
      final rxItem = build({
        'status': 'MATCHED',
        'medicine_id': 4,
        'stock': 10,
        'sale_classification': 'RX',
        'online_sale_allowed': false,
      });
      expect(rxItem.canPurchaseOnline, isTrue);

      final outOfStockRx = build({
        'status': 'MATCHED',
        'medicine_id': 4,
        'stock': 0,
        'sale_classification': 'RX',
        'online_sale_allowed': false,
      });
      expect(outOfStockRx.canPurchaseOnline, isFalse);

      final otcItem = build({
        'status': 'MATCHED',
        'medicine_id': 2,
        'stock': 10,
        'sale_classification': 'OTC',
        'online_sale_allowed': true,
        'suggestions': [
          {
            'medicine_id': 8,
            'name': 'Vitamin C',
            'price': 35000,
            'stock': 50,
            'match_score': 0.85,
            'sale_classification': 'OTC',
            'online_sale_allowed': true,
          },
        ],
      });
      expect(otcItem.canPurchaseOnline, isTrue);
      expect(otcItem.suggestions.first.canPurchaseOnline, isTrue);
    });
  });

  group('Model Prescription', () {
    test('upload response uses prescription_id instead of detail id', () {
      final prescription = Prescription.fromJson({
        'prescription_id': 42,
        'status': 'PROCESSED',
        'items': [],
      });
      expect(prescription.id, 42);
    });
    test('đọc tổng tiền do backend tính sẵn', () {
      final prescription = Prescription.fromJson({
        'id': 1,
        'prescription_no': 'RX00001',
        'status': 'PROCESSED',
        'estimated_total': 1200000,
        'matched_count': 2,
        'available_count': 3,
        'items': [
          {'id': 1, 'detected_name': 'A', 'detected_quantity': 10,
           'status': 'MATCHED', 'medicine_id': 1, 'price': 40000, 'stock': 100,
           'confirmed_quantity': 10},
          {'id': 2, 'detected_name': 'B', 'detected_quantity': 5,
           'status': 'MATCHED', 'medicine_id': 2, 'price': 50000, 'stock': 100,
           'confirmed_quantity': 5},
          {'id': 3, 'detected_name': 'C', 'detected_quantity': 2,
           'status': 'NOT_FOUND'},
        ],
      });

      // estimated_total là giá trị backend đã tính, app chỉ hiển thị lại.
      expect(prescription.estimatedTotal, 1200000);
      expect(prescription.matchedCount, 2);
      expect(prescription.availableCount, 3);
      expect(prescription.hasUnmatchedItems, isTrue);
      expect(prescription.canCreateOrder, isTrue);
    });

    test('đơn AI không nhận diện được gì -> không tạo được đơn', () {
      final prescription = Prescription.fromJson({
        'id': 2,
        'status': 'PROCESSED',
        'items': [
          {'id': 1, 'detected_name': 'X', 'detected_quantity': 1,
           'status': 'NOT_FOUND'},
        ],
      });

      expect(prescription.canCreateOrder, isFalse);
    });

    test('nhãn trạng thái tiếng Việt', () {
      expect(Prescription.fromJson({'status': 'FAILED'}).isFailed, isTrue);
      expect(
        Prescription.fromJson({'status': 'PROCESSING'}).statusLabel,
        'Đang xử lý',
      );
    });
  });

  group('AuthProvider', () {
    testWidgets('bắt đầu chưa đăng nhập khi không có token', (tester) async {
      final provider = AuthProvider(
        storage: _FakeStorage(),
        client: _FakeApiClient(),
      );

      await provider.bootstrap();

      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
    });
  });

  group('PrescriptionProvider', () {
    test('bắt đầu ở trạng thái rảnh', () {
      final provider = PrescriptionProvider(client: _FakeApiClient());

      expect(provider.stage, ScanStage.idle);
      expect(provider.prescription, isNull);
      expect(provider.reviewItems, isEmpty);
      expect(provider.estimatedTotal, 0);
    });

    test('tính estimatedTotal bỏ qua dòng hết hàng', () {
      final provider = _providerWithItems();

      // Dòng 1: 10 x 40000 (còn hàng) = 400000
      // Dòng 2: 20 x 62000 nhưng kho chỉ còn 8 -> không tính
      expect(provider.estimatedTotal, 400000);
      expect(provider.selectableCount, 1);
      expect(provider.hasIssues, isTrue);
    });

    test('bỏ một dòng thì không còn tính vào tổng', () {
      final provider = _providerWithItems();

      provider.removeItem(1);

      final removed = provider.reviewItems.firstWhere((item) => item.id == 1);
      expect(removed.isRejected, isTrue);
      expect(removed.needsChoice, isFalse);
      expect(provider.selectableCount, 0);
      expect(provider.estimatedTotal, 0);
    });

    test('đổi số lượng được giới hạn trong kho cho phép', () {
      final provider = _providerWithItems();

      // Tăng vượt quá 999 -> bị chặn ở giá trị max.
      provider.changeQuantity(1, 5000);
      expect(
        provider.reviewItems.firstWhere((item) => item.id == 1).effectiveQuantity,
        999,
      );

      // Giảm xuống dưới 1 -> bị chặn ở giá trị min.
      provider.changeQuantity(1, 0);
      expect(
        provider.reviewItems.firstWhere((item) => item.id == 1).effectiveQuantity,
        1,
      );
    });

    test('chọn sản phẩm tương tự cho dòng chưa khớp', () {
      final provider = _providerWithItems();

      provider.selectSuggestion(
        3,
        const MedicineSuggestion(
          medicineId: 99,
          name: 'Amoxicillin XYZ 500mg',
          price: 58000,
          stock: 100,
          matchScore: 0.72,
        ),
      );

      final updated = provider.reviewItems.firstWhere((item) => item.id == 3);
      expect(updated.medicineId, 99);
      expect(updated.isMatched, isTrue);
      expect(provider.selectableCount, 2);
    });
  });

  group('MedicineApi parse helper', () {
    test('bỏ qua phần tử sai kiểu trong danh sách JSON', () {
      // Hàm _parseList nằm trong api_services.dart, kiểm tra qua hành vi
      // của model: fromJson với JSON hỏng phải trả về giá trị mặc định an toàn.
      final medicine = Medicine.fromJson({'id': 'abc', 'name': 'X'});
      expect(medicine.id, 0);
      expect(medicine.name, 'X');
    });
  });
}

/// Dựng provider với 3 dòng mẫu: 1 khớp + đủ hàng, 1 khớp nhưng thiếu hàng,
/// 1 chưa khớp.
PrescriptionProvider _providerWithItems() {
  final provider = PrescriptionProvider(client: _FakeApiClient());

  // Nạp dữ liệu qua provider sẽ gọi mạng, nên set trực tiếp qua API public
  // của provider thông qua một đơn thuốc dựng sẵn.
  return provider.._seedForTest();
}

extension on PrescriptionProvider {
  void _seedForTest() {
    // ignore: invalid_use_of_visible_for_testing_member
    seedPrescriptionForTest(
      Prescription.fromJson({
        'id': 1,
        'prescription_no': 'RX00001',
        'status': 'PROCESSED',
        'estimated_total': 0,
        'matched_count': 2,
        'available_count': 3,
        'items': [
          {
            'id': 1,
            'detected_name': 'Paracetamol 500mg',
            'detected_quantity': 10,
            'status': 'MATCHED',
            'medicine_id': 1,
            'medicine_name': 'Paracetamol Stella 500mg',
            'price': 40000,
            'stock': 250,
          },
          {
            'id': 2,
            'detected_name': 'Amoxicillin 500mg',
            'detected_quantity': 20,
            'status': 'MATCHED',
            'medicine_id': 4,
            'medicine_name': 'Amoxicillin ABC 500mg',
            'price': 62000,
            'stock': 8,
            'exceeds_stock': true,
          },
          {
            'id': 3,
            'detected_name': 'Thuốc lạ',
            'detected_quantity': 2,
            'status': 'NOT_FOUND',
            'suggestions': [
              {
                'medicine_id': 5,
                'name': 'Amoxicillin XYZ 500mg',
                'price': 58000,
                'stock': 120,
                'match_score': 0.72,
              },
            ],
          },
        ],
      }),
    );
  }
}

/// Storage giả cho test: không lưu gì cả, chỉ trả về giá trị rỗng.
class _FakeStorage implements StorageService {
  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<UserProfile?> getUser() async => null;

  @override
  Future<void> saveUser(UserProfile user) async {}

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> clear() async {}
}
