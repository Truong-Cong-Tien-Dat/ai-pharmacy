/// Test widget cho ứng dụng.
///
/// Các test này không gọi mạng: ApiClient được thay bằng bản giả nên
/// phần kiểm thử tập trung vào giao diện và trạng thái.
library;

import 'dart:convert';

import 'package:ai_pharmacy/core/api/api_client.dart';
import 'package:ai_pharmacy/core/storage/storage_service.dart';
import 'package:ai_pharmacy/core/utils/formatters.dart';
import 'package:ai_pharmacy/features/admin/admin_screen.dart';
import 'package:ai_pharmacy/features/auth/providers/auth_provider.dart';
import 'package:ai_pharmacy/features/cart/providers/cart_provider.dart';
import 'package:ai_pharmacy/features/cart/screens/cart_screen.dart';
import 'package:ai_pharmacy/features/medicine/providers/medicine_provider.dart';
import 'package:ai_pharmacy/features/order/providers/order_provider.dart';
import 'package:ai_pharmacy/features/order/screens/order_detail_screen.dart';
import 'package:ai_pharmacy/features/order/widgets/payment_widgets.dart';
import 'package:ai_pharmacy/features/prescription/providers/prescription_provider.dart';
import 'package:ai_pharmacy/features/profile/profile_screen.dart';
import 'package:ai_pharmacy/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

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

  group('Shopee 4-step tracking, QR/COD & Issue reporting', () {
    test('Order parses Shopee statuses, paymentMethod, qrPaymentUrl & issue fields', () {
      final order = Order.fromJson({
        'id': 88,
        'order_no': 'HD000088',
        'status': 'DELIVERED',
        'total_amount': 185000,
        'payment_method': 'COD',
        'payment_status': 'SUCCESS',
        'transaction_code': 'COD88_1234',
        'issue_status': 'OPEN',
        'issue_report_text': 'Chưa nhận được hàng',
        'issue_reported_at': '2026-12-16T12:00:00',
      });
      expect(order.statusLabel, 'Đã giao');
      expect(order.trackingStepIndex, 3);
      expect(order.isCod, isTrue);
      expect(order.hasOpenIssue, isTrue);
      expect(order.canReportIssue, isFalse);

      final pendingCod = Order.fromJson({
        'id': 89,
        'status': 'PENDING_CONFIRMATION',
        'payment_method': 'COD',
      });
      expect(pendingCod.canCancel, isTrue);
      expect(pendingCod.trackingStepIndex, 0);

      final pendingQr = Order.fromJson({
        'id': 90,
        'status': 'PENDING_PAYMENT',
        'payment_method': 'QR',
        'qr_payment_url': 'http://192.168.1.5:8081/pay/qr/QR90',
      });
      expect(pendingQr.isQr, isTrue);
      expect(pendingQr.canPay, isTrue);
      expect(pendingQr.qrPaymentUrl, 'http://192.168.1.5:8081/pay/qr/QR90');

      expect(
        Order.fromJson({'id': 1, 'status': 'PAID'}).status,
        Order.statusPendingConfirmation,
      );
    });

    testWidgets('PaymentMethodSelector switches between QR and COD', (tester) async {
      var selected = 'QR';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setState) => PaymentMethodSelector(
                selectedMethod: selected,
                onChanged: (val) => setState(() => selected = val),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Thanh toán qua mã QR'), findsOneWidget);
      expect(find.text('Thanh toán khi nhận hàng (COD)'), findsOneWidget);

      await tester.tap(find.text('Thanh toán khi nhận hàng (COD)'));
      await tester.pump();
      expect(selected, 'COD');
    });

    testWidgets('ShopeeOrderStepper renders 4 tracking steps', (tester) async {
      final order = Order.fromJson({'id': 5, 'status': 'SHIPPING'});
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ShopeeOrderStepper(order: order)),
        ),
      );
      expect(find.text('Chờ xác nhận'), findsOneWidget);
      expect(find.text('Chờ lấy hàng'), findsOneWidget);
      expect(find.text('Chờ giao hàng'), findsOneWidget);
      expect(find.text('Đã giao'), findsOneWidget);
    });

    testWidgets('QrPaymentDialog polls every 2s and auto-closes when paid on phone', (tester) async {
      var polls = 0;
      const utf8Headers = {'content-type': 'application/json; charset=utf-8'};
      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/orders/77')) {
            polls++;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 77,
                  'order_no': 'HD000077',
                  'status': polls >= 1 ? 'PENDING_CONFIRMATION' : 'PENDING_PAYMENT',
                  'total_amount': 50000,
                  'payment_method': 'QR',
                  'payment_status': polls >= 1 ? 'SUCCESS' : 'PENDING',
                  'transaction_code': 'QR77_111',
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );
      final orderProvider = OrderProvider(client: client);
      final qrOrder = Order.fromJson({
        'id': 77,
        'order_no': 'HD000077',
        'status': 'PENDING_PAYMENT',
        'total_amount': 50000,
        'payment_method': 'QR',
        'payment_status': 'PENDING',
        'transaction_code': 'QR77_111',
        'qr_payment_url': 'http://192.168.1.10:8081/pay/qr/QR77_111',
      });

      bool? paidResult;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: orderProvider,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    paidResult = await showQrPaymentDialog(context, order: qrOrder);
                  },
                  child: const Text('Open QR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open QR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Xác nhận đã chuyển khoản (Demo)'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(polls, greaterThanOrEqualTo(1));
      expect(paidResult, isTrue);
      expect(find.byType(QrImageView), findsNothing);
    });

    testWidgets('QrPaymentDialog fallback Demo button calls /pay API and closes', (tester) async {
      var payCalled = false;
      const utf8Headers = {'content-type': 'application/json; charset=utf-8'};
      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/orders/78/pay') &&
              request.method == 'POST') {
            payCalled = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'status': 'SUCCESS',
                  'order': {
                    'id': 78,
                    'order_no': 'HD000078',
                    'status': 'PENDING_CONFIRMATION',
                    'total_amount': 90000,
                    'payment_method': 'QR',
                    'payment_status': 'SUCCESS',
                  },
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );
      final orderProvider = OrderProvider(client: client);
      final qrOrder = Order.fromJson({
        'id': 78,
        'order_no': 'HD000078',
        'status': 'PENDING_PAYMENT',
        'total_amount': 90000,
        'payment_method': 'QR',
        'payment_status': 'PENDING',
        'transaction_code': 'QR78_222',
        'qr_payment_url': 'http://192.168.1.10:8081/pay/qr/QR78_222',
      });

      bool? paidResult;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: orderProvider,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    paidResult = await showQrPaymentDialog(context, order: qrOrder);
                  },
                  child: const Text('Open QR'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open QR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Xác nhận đã chuyển khoản (Demo)'));
      await tester.pumpAndSettle();

      expect(payCalled, isTrue);
      expect(paidResult, isTrue);
    });

    testWidgets('OrderDetailScreen shows Shopee stepper and report issue (!) on DELIVERED order', (tester) async {
      var reportedText = '';
      const utf8Headers = {'content-type': 'application/json; charset=utf-8'};
      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/orders/55') && request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 55,
                  'order_no': 'HD000055',
                  'status': 'DELIVERED',
                  'total_amount': 120000,
                  'payment_method': 'COD',
                  'payment_status': 'SUCCESS',
                  'issue_status': 'NONE',
                  'created_at': '2026-12-16T10:00:00Z',
                  'items': [],
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/orders/55/report-issue') &&
              request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            reportedText = body['issue_report_text'].toString();
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 55,
                  'order_no': 'HD000055',
                  'status': 'DELIVERED',
                  'total_amount': 120000,
                  'payment_method': 'COD',
                  'payment_status': 'SUCCESS',
                  'issue_status': 'OPEN',
                  'issue_report_text': reportedText,
                  'issue_reported_at': '2026-12-16T11:00:00Z',
                  'created_at': '2026-12-16T10:00:00Z',
                  'items': [],
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(create: (_) => OrderProvider(client: client)),
          ],
          child: const MaterialApp(home: OrderDetailScreen(orderId: 55)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ShopeeOrderStepper), findsOneWidget);
      expect(find.text('!'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Báo cáo sự cố'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Chưa nhận được kiện hàng');
      await tester.tap(find.text('Gửi báo cáo'));
      await tester.pumpAndSettle();

      expect(reportedText, 'Chưa nhận được kiện hàng');
      expect(find.text('Đang chờ Admin kiểm tra sự cố'), findsOneWidget);
    });
  });

  group('Default contact profile & per-order recipient info', () {
    const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

    testWidgets('ProfileScreen Chỉnh sửa updates default contact info via PATCH /auth/me',
        (tester) async {
      var profileData = <String, dynamic>{
        'id': 2,
        'full_name': 'Nguyễn Văn A',
        'email': 'a@test.vn',
        'phone': '0901112222',
        'address': '12 Lê Lợi',
        'role': 'USER',
      };
      Map<String, dynamic>? sentPatch;

      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/auth/me') && request.method == 'GET') {
            return http.Response(
              jsonEncode({'success': true, 'data': profileData}),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/auth/me') &&
              request.method == 'PATCH') {
            sentPatch = jsonDecode(request.body) as Map<String, dynamic>;
            profileData = {
              ...profileData,
              'full_name': sentPatch!['full_name'],
              'phone': sentPatch!['phone'],
              'address': sentPatch!['address'],
            };
            return http.Response(
              jsonEncode({'success': true, 'data': profileData}),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': {}}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      final storage = _PreloadedStorage(
        initialUser: UserProfile.fromJson(profileData),
      );
      final authProvider = AuthProvider(client: client, storage: storage);
      await authProvider.bootstrap();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(create: (_) => OrderProvider(client: client)),
            ChangeNotifierProvider(
                create: (_) => PrescriptionProvider(client: client)),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chỉnh sửa'), findsOneWidget);
      await tester.tap(find.text('Chỉnh sửa'));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextFormField).at(0), 'Nguyễn Văn Đã Sửa');
      await tester.enterText(find.byType(TextFormField).at(1), '0987654321');
      await tester.enterText(
          find.byType(TextFormField).at(2), '99 Nguyễn Văn Linh');

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(sentPatch, isNotNull);
      expect(sentPatch!['full_name'], 'Nguyễn Văn Đã Sửa');
      expect(sentPatch!['phone'], '0987654321');
      expect(sentPatch!['address'], '99 Nguyễn Văn Linh');
      expect(authProvider.user?.fullName, 'Nguyễn Văn Đã Sửa');
      expect(authProvider.user?.phone, '0987654321');
      expect(authProvider.user?.address, '99 Nguyễn Văn Linh');
      expect(find.text('0987654321'), findsOneWidget);
      expect(find.text('99 Nguyễn Văn Linh'), findsOneWidget);
    });

    testWidgets(
        'CartScreen defaults recipient from AuthProvider & Thay đổi sends custom fields without mutating user profile',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? createdOrderPayload;
      final defaultProfile = <String, dynamic>{
        'id': 2,
        'full_name': 'Nguyễn Văn Mặc Định',
        'email': 'buyer@test.vn',
        'phone': '0901112222',
        'address': '10 Lê Lợi',
        'role': 'USER',
      };

      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({'success': true, 'data': defaultProfile}),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/cart')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'items': [
                    {
                      'id': 1,
                      'medicine_id': 10,
                      'name': 'Paracetamol 500mg',
                      'quantity': 1,
                      'price': 30000,
                      'stock': 20,
                      'unit': 'Hộp',
                    },
                  ],
                  'total_items': 1,
                  'total_price': 30000,
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.contains('/eligibility')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'can_purchase': true, 'purchase_limit_enabled': false},
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/orders') && request.method == 'POST') {
            createdOrderPayload =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 77,
                  'order_no': 'HD000077',
                  'status': 'PENDING_CONFIRMATION',
                  'total_amount': 30000,
                  'recipient_name': createdOrderPayload!['recipient_name'],
                  'recipient_phone': createdOrderPayload!['recipient_phone'],
                  'shipping_address': createdOrderPayload!['shipping_address'],
                  'payment_method': createdOrderPayload!['payment_method'],
                  'created_at': '2026-12-16T10:00:00Z',
                  'items': [],
                },
              }),
              201,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      final storage = _PreloadedStorage(
        initialUser: UserProfile.fromJson(defaultProfile),
      );
      final authProvider = AuthProvider(client: client, storage: storage);
      await authProvider.bootstrap();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(create: (_) => OrderProvider(client: client)),
            ChangeNotifierProvider(
                create: (_) => MedicineProvider(client: client)),
          ],
          child: MaterialApp(
            home: const CartScreen(),
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('ORDER_NAVIGATED')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thông tin nhận hàng'), findsOneWidget);
      expect(find.text('Nguyễn Văn Mặc Định'), findsOneWidget);
      expect(find.text('0901112222'), findsOneWidget);
      expect(find.text('10 Lê Lợi'), findsOneWidget);

      await tester.tap(find.text('Thay đổi'));
      await tester.pumpAndSettle();

      expect(
        find.text(
            'Chỉ áp dụng cho đơn hàng này, không thay đổi địa chỉ mặc định của tài khoản'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'Trần Nhận Hộ');
      await tester.enterText(find.byType(TextFormField).at(1), '0988777666');
      await tester.enterText(
          find.byType(TextFormField).at(2), '88 Nguyễn Huệ');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      // UI shows custom recipient while user's default profile remains intact.
      expect(find.text('Trần Nhận Hộ'), findsOneWidget);
      expect(authProvider.user?.fullName, 'Nguyễn Văn Mặc Định');
      expect(authProvider.user?.address, '10 Lê Lợi');

      await tester.tap(find.text('Đặt hàng & Tạo mã QR'));
      await tester.pumpAndSettle();

      expect(createdOrderPayload, isNotNull);
      expect(createdOrderPayload!['recipient_name'], 'Trần Nhận Hộ');
      expect(createdOrderPayload!['recipient_phone'], '0988777666');
      expect(createdOrderPayload!['shipping_address'], '88 Nguyễn Huệ');
    });

    testWidgets(
        'OrderDetailScreen allows editing recipient on DRAFT orders via PATCH /orders/{id}/recipient',
        (tester) async {
      Map<String, dynamic>? sentPatch;
      var draftOrder = <String, dynamic>{
        'id': 66,
        'order_no': 'HD000066',
        'status': 'DRAFT',
        'total_amount': 50000,
        'recipient_name': 'Nguyễn Văn A',
        'recipient_phone': '0901112222',
        'shipping_address': '12 Lê Lợi',
        'issue_status': 'NONE',
        'created_at': '2026-12-16T10:00:00Z',
        'items': [],
      };

      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/orders/66') &&
              request.method == 'GET') {
            return http.Response(
              jsonEncode({'success': true, 'data': draftOrder}),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/orders/66/recipient') &&
              request.method == 'PATCH') {
            sentPatch = jsonDecode(request.body) as Map<String, dynamic>;
            draftOrder = {
              ...draftOrder,
              'recipient_name': sentPatch!['recipient_name'],
              'recipient_phone': sentPatch!['recipient_phone'],
              'shipping_address': sentPatch!['shipping_address'],
            };
            return http.Response(
              jsonEncode({'success': true, 'data': draftOrder}),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(create: (_) => OrderProvider(client: client)),
          ],
          child: const MaterialApp(home: OrderDetailScreen(orderId: 66)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thông tin nhận hàng'), findsOneWidget);
      expect(find.text('Thay đổi'), findsOneWidget);

      await tester.tap(find.text('Thay đổi'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Lê Văn Mới');
      await tester.enterText(find.byType(TextFormField).at(1), '0977666555');
      await tester.enterText(
          find.byType(TextFormField).at(2), '45 Hai Bà Trưng');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      expect(sentPatch, isNotNull);
      expect(sentPatch!['recipient_name'], 'Lê Văn Mới');
      expect(sentPatch!['recipient_phone'], '0977666555');
      expect(sentPatch!['shipping_address'], '45 Hai Bà Trưng');
      expect(find.text('Lê Văn Mới'), findsOneWidget);
      expect(find.text('0977666555'), findsOneWidget);
      expect(find.text('45 Hai Bà Trưng'), findsOneWidget);
    });

    testWidgets(
        'AdminScreen displays recipient_name, recipient_phone and shipping_address',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adminJson = <String, dynamic>{
        'id': 1,
        'full_name': 'Quản trị viên',
        'email': 'admin@test.vn',
        'role': 'ADMIN',
      };

      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({'success': true, 'data': adminJson}),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/admin/orders')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 88,
                    'order_no': 'HD000088',
                    'status': 'PENDING_CONFIRMATION',
                    'total_amount': 80000,
                    'customer_name': 'Tài Khoản Mua',
                    'recipient_name': 'Phạm Người Nhận',
                    'recipient_phone': '0933444555',
                    'shipping_address': '99 Bạch Đằng',
                    'payment_method': 'COD',
                    'payment_status': 'PENDING',
                    'issue_status': 'NONE',
                    'created_at': '2026-12-16T10:00:00Z',
                    'items': [],
                  },
                ],
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/medicines')) {
            return http.Response(
              jsonEncode({'success': true, 'data': [], 'meta': {'total': 0}}),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      final authProvider = AuthProvider(
        client: client,
        storage: _PreloadedStorage(initialUser: UserProfile.fromJson(adminJson)),
      );
      await authProvider.bootstrap();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: client),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(home: AdminScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ListTile, 'Đơn hàng'));
      await tester.pumpAndSettle();

      expect(find.text('Người nhận: Phạm Người Nhận'), findsOneWidget);
      expect(find.text('SĐT nhận hàng: 0933444555'), findsOneWidget);
      expect(find.text('Địa chỉ giao hàng: 99 Bạch Đằng'), findsOneWidget);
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

/// Storage giả cho test: có thể nạp sẵn token & user profile ban đầu.
class _PreloadedStorage extends _FakeStorage {
  _PreloadedStorage({this.initialUser});

  UserProfile? initialUser;

  @override
  Future<String?> getAccessToken() async => 'fake-access-token';

  @override
  Future<String?> getRefreshToken() async => 'fake-refresh-token';

  @override
  Future<UserProfile?> getUser() async => initialUser;

  @override
  Future<void> saveUser(UserProfile user) async {
    initialUser = user;
  }
}

class _StaticTokenStore implements TokenStore {
  @override
  Future<String?> getAccessToken() async => 'fake-access-token';

  @override
  Future<String?> getRefreshToken() async => 'fake-refresh-token';

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> clear() async {}
}
