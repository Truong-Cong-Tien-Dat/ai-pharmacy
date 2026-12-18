/// Test widget cho ứng dụng.
///
/// Các test này không gọi mạng: ApiClient được thay bằng bản giả nên
/// phần kiểm thử tập trung vào giao diện và trạng thái.
library;

import 'dart:async';
import 'dart:convert';

import 'package:ai_pharmacy/core/api/api_client.dart';
import 'package:ai_pharmacy/core/storage/storage_service.dart';
import 'package:ai_pharmacy/core/theme/app_theme.dart';
import 'package:ai_pharmacy/core/utils/formatters.dart';
import 'package:ai_pharmacy/features/admin/admin_screen.dart';
import 'package:ai_pharmacy/features/auth/providers/auth_provider.dart';
import 'package:ai_pharmacy/features/auth/screens/login_screen.dart';
import 'package:ai_pharmacy/features/cart/providers/cart_provider.dart';
import 'package:ai_pharmacy/features/cart/screens/cart_screen.dart';
import 'package:ai_pharmacy/features/home/screens/home_screen.dart';
import 'package:ai_pharmacy/features/medicine/providers/medicine_provider.dart';
import 'package:ai_pharmacy/features/medicine/screens/medicine_detail_screen.dart';
import 'package:ai_pharmacy/features/order/providers/order_provider.dart';
import 'package:ai_pharmacy/features/order/screens/order_detail_screen.dart';
import 'package:ai_pharmacy/features/order/widgets/payment_widgets.dart';
import 'package:ai_pharmacy/features/prescription/providers/prescription_provider.dart';
import 'package:ai_pharmacy/features/prescription/screens/review_screen.dart';
import 'package:ai_pharmacy/features/prescription/screens/scan_screen.dart';
import 'package:ai_pharmacy/features/profile/profile_screen.dart';
import 'package:ai_pharmacy/shared/models/models.dart';
import 'package:ai_pharmacy/shared/widgets/common_widgets.dart';
import 'package:ai_pharmacy/shared/widgets/medicine_search_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

      await tester.tap(find.text('Lưu thay đổi'));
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

  group('Modern Soft Medical Blue UI Redesign', () {
    const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

    testWidgets(
        'HomeScreen renders search bar, quick-scan CTA, gradient Hero & ProductTiles at 1440px and 390px without overflow',
        (tester) async {
      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/categories')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {'id': 1, 'name': 'Giảm đau'},
                  {'id': 2, 'name': 'Dị ứng'},
                ],
              }),
              200,
              headers: utf8Headers,
            );
          }
          if (request.url.path.endsWith('/medicines')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'name': 'Paracetamol 500mg',
                    'generic_name': 'Paracetamol',
                    'unit': 'Hộp',
                    'price': 32000,
                    'stock': 50,
                    'sale_classification': 'OTC',
                    'online_sale_allowed': 1,
                    'purchase_limit_enabled': 0,
                  },
                  {
                    'id': 2,
                    'name': 'Amlodipine 5mg',
                    'generic_name': 'Amlodipine',
                    'unit': 'Hộp',
                    'price': 48000,
                    'stock': 20,
                    'sale_classification': 'RX',
                    'online_sale_allowed': 1,
                    'purchase_limit_enabled': 0,
                  },
                ],
                'meta': {'total': 2, 'total_pages': 1},
              }),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': {'items': [], 'total_items': 0, 'total_price': 0}}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      for (final viewport in const [Size(1440, 1080), Size(390, 844)]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => AuthProvider(client: client, storage: _FakeStorage())),
              ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
              ChangeNotifierProvider(create: (_) => MedicineProvider(client: client)),
            ],
            child: const MaterialApp(home: HomeScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quét đơn thuốc ngay'), findsOneWidget);
        expect(find.text('Danh mục thuốc'), findsAtLeastNWidgets(1));
        expect(find.byTooltip('Quét đơn thuốc AI'), findsOneWidget);
        await tester.dragUntilVisible(
          find.text('Paracetamol 500mg'),
          find.byType(CustomScrollView),
          const Offset(0, -250),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProductTile), findsNWidgets(2));
        expect(find.text('OTC'), findsOneWidget);
        expect(find.text('Rx'), findsOneWidget);
        final horizontalFilterFinder = find.ancestor(
          of: find.text('Còn hàng'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is SingleChildScrollView &&
                w.scrollDirection == Axis.horizontal,
          ),
        );
        if (viewport.width >= 768) {
          expect(
            find.ancestor(
              of: find.text('Còn hàng'),
              matching: find.byWidgetPredicate(
                (w) => w is Wrap && w.spacing == 10 && w.runSpacing == 10,
              ),
            ),
            findsOneWidget,
          );
          expect(horizontalFilterFinder, findsNothing);
        } else {
          expect(horizontalFilterFinder, findsOneWidget);
        }
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets(
        'MedicineDetailScreen switches description tab chips & displays pinned bottom bar cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/medicines/15')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 15,
                  'name': 'Cetirizine 10mg',
                  'generic_name': 'Cetirizine',
                  'dosage': '10mg',
                  'dosage_form': 'Viên nén',
                  'unit': 'Hộp',
                  'price': 35000,
                  'stock': 30,
                  'category_name': 'Dị ứng',
                  'sale_classification': 'OTC',
                  'online_sale_allowed': 1,
                  'purchase_limit_enabled': 0,
                  'description':
                      'Công dụng: Giảm triệu chứng viêm mũi dị ứng và mày đay.\n'
                      'Cách dùng: Người lớn uống 1 viên/ngày.\n'
                      'Lưu ý: Tránh lái xe nếu buồn ngủ nhẹ.\n'
                      'Bảo quản: Nơi khô ráo dưới 30 độ C.',
                },
              }),
              200,
              headers: utf8Headers,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': {'items': [], 'total_items': 0, 'total_price': 0}}),
            200,
            headers: utf8Headers,
          );
        }),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider(client: client, storage: _FakeStorage())),
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(create: (_) => MedicineProvider(client: client)),
          ],
          child: const MaterialApp(home: MedicineDetailScreen(medicineId: 15)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QuantityStepper), findsOneWidget);
      expect(find.text('Tổng tạm tính'), findsOneWidget);
      expect(find.text('Mua ngay'), findsOneWidget);
      expect(find.text('Công dụng'), findsOneWidget);
      expect(find.text('Cách dùng'), findsOneWidget);
      expect(find.text('Lưu ý'), findsOneWidget);
      expect(find.text('Bảo quản'), findsOneWidget);

      expect(
        find.text('Giảm triệu chứng viêm mũi dị ứng và mày đay.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Bảo quản'));
      await tester.tap(find.text('Bảo quản'));
      await tester.pumpAndSettle();

      expect(find.text('Nơi khô ráo dưới 30 độ C.'), findsOneWidget);
    });

    testWidgets(
        'ScanPrescriptionScreen shows dashed empty state, scanner brackets, laser & progress ring while uploading',
        (tester) async {
      // 1. Empty state
      final client = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(
                create: (_) => PrescriptionProvider(client: client)),
          ],
          child: const MaterialApp(home: ScanPrescriptionScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chụp hoặc chọn ảnh đơn thuốc in máy'), findsOneWidget);
      expect(find.text('Mẹo để AI đọc tốt hơn'), findsOneWidget);

      // 2. Preview + uploading laser & % ring (valid 1x1 transparent PNG)
      final png1x1 = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);

      final pendingUpload = Completer<http.StreamedResponse>();
      final slowClient = _PendingUploadApiClient(pendingUpload.future);
      await tester.pumpWidget(
        MultiProvider(
          key: const ValueKey('scan-upload-root'),
          providers: [
            ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
            ChangeNotifierProvider(
                create: (_) => PrescriptionProvider(client: slowClient)),
          ],
          child: MaterialApp(
            home: ScanPrescriptionScreen(
              key: const ValueKey('preview'),
              initialPreviewBytes: png1x1,
              initialPreviewName: 'rx.png',
            ),
            routes: {
              '/prescription/review': (_) =>
                  const Scaffold(body: Text('REVIEW_OK')),
            },
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text('Ảnh đơn thuốc đã sẵn sàng trong khung ngắm AI'),
        findsOneWidget,
      );
      expect(find.byTooltip('Chọn ảnh khác'), findsOneWidget);
      expect(find.byTooltip('Xóa ảnh'), findsOneWidget);

      await tester.tap(find.text('Phân tích đơn thuốc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.text('Đang phân tích đơn thuốc bằng YOLOv8n & VietOCR...'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1));

      // Complete upload cleanly and verify 100% transition without dangling timers
      pendingUpload.complete(
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode({
            'success': true,
            'data': {
              'id': 99,
              'prescription_no': 'RX00099',
              'status': 'PROCESSED',
              'items': [
                {
                  'id': 1,
                  'detected_name': 'Paracetamol 500mg',
                  'detected_quantity': 10,
                  'status': 'MATCHED',
                  'medicine_id': 1,
                  'medicine_name': 'Paracetamol 500mg',
                  'price': 30000,
                  'stock': 50,
                },
              ],
            },
          }))),
          200,
          headers: utf8Headers,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('REVIEW_OK'), findsOneWidget);
    });
  });

  group('ReviewScreen ingredient similarity & unit mismatch warnings', () {
    testWidgets(
      'displays SAME_INGREDIENT, PARTIAL_INGREDIENT, safety notice, and preserves unit mismatch reminder after selection',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final provider = PrescriptionProvider(client: _FakeApiClient());
        // ignore: invalid_use_of_visible_for_testing_member
        provider.seedPrescriptionForTest(
          Prescription.fromJson({
            'id': 501,
            'prescription_no': 'RX00501',
            'status': 'PROCESSED',
            'items': [
              {
                'id': 11,
                'detected_name': 'Losartan 50mg',
                'detected_quantity': 2,
                'detected_unit': 'Vỉ',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'unit_warning':
                    'Lệch đơn vị: Đơn kê theo Vỉ, nhà thuốc bán theo Hộp — vui lòng kiểm tra lại số lượng',
                'suggestions': [
                  {
                    'medicine_id': 20,
                    'name': 'Losartan 50mg',
                    'unit': 'Hộp',
                    'price': 95000,
                    'stock': 40,
                    'match_score': 1.0,
                    'sale_classification': 'RX',
                    'online_sale_allowed': true,
                    'unit_mismatch': true,
                    'unit_warning':
                        'Lệch đơn vị: Đơn kê theo Vỉ, nhà thuốc bán theo Hộp — vui lòng kiểm tra lại số lượng',
                  },
                ],
              },
              {
                'id': 12,
                'detected_name': 'Vitamin E + Vitamin C + Vitamin D',
                'detected_quantity': 1,
                'detected_unit': 'Hộp',
                'status': 'NOT_FOUND',
                'suggestion_notice':
                    'Thuốc gợi ý theo thành phần — vui lòng kiểm tra hàm lượng và tham khảo dược sĩ trước khi chọn.',
                'suggestions': [
                  {
                    'medicine_id': 31,
                    'name': 'Multi E + C 500',
                    'generic_name': 'Vitamin E + Vitamin C',
                    'dosage': '400IU/500mg',
                    'unit': 'Hộp',
                    'price': 120000,
                    'stock': 18,
                    'match_score': 0.6667,
                    'match_type': 'PARTIAL_INGREDIENT',
                    'match_label': 'Tương tự thành phần (Trùng 2/3 hoạt chất)',
                    'matched_ingredients_count': 2,
                    'total_ingredients_count': 3,
                    'sale_classification': 'OTC',
                    'online_sale_allowed': true,
                  },
                  {
                    'medicine_id': 32,
                    'name': 'Vitamin C Stella 500mg',
                    'generic_name': 'Acid ascorbic',
                    'dosage': '500mg',
                    'unit': 'Hộp',
                    'price': 35000,
                    'stock': 60,
                    'match_score': 1.0,
                    'match_type': 'SAME_INGREDIENT',
                    'match_label': 'Cùng hoạt chất',
                    'sale_classification': 'OTC',
                    'online_sale_allowed': true,
                  },
                ],
              },
            ],
          }),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(
                  client: _FakeApiClient(),
                  storage: _FakeStorage(),
                ),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => OrderProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<PrescriptionProvider>.value(
                value: provider,
              ),
            ],
            child: const MaterialApp(home: ReviewScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Lệch đơn vị: Đơn kê theo Vỉ, nhà thuốc bán theo Hộp'),
          findsOneWidget,
        );
        expect(find.text('Đối chiếu 100%'), findsOneWidget);
        expect(
          find.text('Tương tự thành phần (Trùng 2/3 hoạt chất)'),
          findsOneWidget,
        );
        expect(find.text('Cùng hoạt chất'), findsOneWidget);
        expect(
          find.textContaining('Thuốc gợi ý theo thành phần'),
          findsOneWidget,
        );

        // Select the unit-mismatched suggestion -> card must still remind user to verify quantity!
        await tester.tap(find.text('Losartan 50mg').last);
        await tester.pumpAndSettle();

        final selectedLosartan =
            provider.reviewItems.firstWhere((item) => item.id == 11);
        expect(selectedLosartan.isMatched, isTrue);
        expect(selectedLosartan.unitMismatch, isTrue);
        expect(selectedLosartan.unit, 'Hộp');
        expect(
          find.textContaining('Lệch đơn vị: Đơn kê theo Vỉ, nhà thuốc bán theo Hộp'),
          findsOneWidget,
        );
      },
    );
  });

  group('Soft Medical Blue-Mint Gradient canvas & card elevation', () {
    testWidgets('AuthLayout, CustomerShell and AdminScreen render MedicalPageBackground with gradient tokens',
        (tester) async {
      expect(
        AppTheme.pageGradient.colors,
        const [Color(0xFFD6E3F8), Color(0xFFCCE0F7), Color(0xFFD1ECEA)],
      );
      expect(AppTheme.surfaceTint, const Color(0xFFF1F6FF));
      expect(AppTheme.cardBorder, const Color(0xFFFFFFFF));
      expect(AppTheme.success, const Color(0xFF0D9488));
      expect(
        AppTheme.softCardDecoration().boxShadow?.first.color,
        const Color(0x1A1E3A8A),
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeAdminClient = ApiClient(
        tokenStore: _StaticTokenStore(),
        httpClient: MockClient((req) async {
          final p = req.url.path;
          if (p.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 1,
                  'full_name': 'Admin UI',
                  'email': 'admin@aipharmacy.vn',
                  'role': 'ADMIN',
                },
              }),
              200,
            );
          }
          if (p.endsWith('/admin/orders')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          if (p.endsWith('/admin/prescriptions')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          if (p.endsWith('/medicines')) {
            return http.Response(
              jsonEncode({'success': true, 'data': [], 'meta': {'total': 0}}),
              200,
            );
          }
          if (p.endsWith('/categories')) {
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
        }),
      );

      final auth = AuthProvider(
        client: fakeAdminClient,
        storage: _PreloadedStorage(
          initialUser: const UserProfile(
            id: 1,
            fullName: 'Admin UI',
            email: 'admin@aipharmacy.vn',
            role: 'ADMIN',
          ),
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<CartProvider>(
              create: (_) => CartProvider(client: _FakeApiClient()),
            ),
            ChangeNotifierProvider<OrderProvider>(
              create: (_) => OrderProvider(client: _FakeApiClient()),
            ),
            ChangeNotifierProvider<PrescriptionProvider>(
              create: (_) => PrescriptionProvider(client: _FakeApiClient()),
            ),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(MedicalPageBackground), findsOneWidget);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<CartProvider>(
              create: (_) => CartProvider(client: _FakeApiClient()),
            ),
            ChangeNotifierProvider<OrderProvider>(
              create: (_) => OrderProvider(client: _FakeApiClient()),
            ),
            ChangeNotifierProvider<PrescriptionProvider>(
              create: (_) => PrescriptionProvider(client: _FakeApiClient()),
            ),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(MedicalPageBackground), findsOneWidget);

      await auth.bootstrap();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: fakeAdminClient),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: const MaterialApp(home: AdminScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MedicalPageBackground), findsOneWidget);
      expect(find.text('ĐIỀU HƯỚNG'), findsOneWidget);
    });

    testWidgets(
      'ReviewScreen displays original prescription viewer (2-col & collapsible), Zoom modal, and omits redundant demo copy',
      (tester) async {
        final png1x1 = Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
          0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
          0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
          0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
          0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
          0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ]);

        final provider = PrescriptionProvider(client: _FakeApiClient());
        // ignore: invalid_use_of_visible_for_testing_member
        provider.seedPrescriptionForTest(
          Prescription.fromJson({
            'id': 777,
            'prescription_no': 'RX00777',
            'status': 'PROCESSED',
            'items': [
              {
                'id': 1,
                'detected_name': 'Losartan 50mg',
                'detected_quantity': 1,
                'status': 'MATCHED',
                'medicine_id': 20,
                'medicine_name': 'Losartan 50mg',
                'price': 95000,
                'stock': 20,
                'sale_classification': 'RX',
                'online_sale_allowed': true,
              },
            ],
          }),
          previewBytes: png1x1,
        );

        Widget buildReview() => MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthProvider>(
                  create: (_) => AuthProvider(
                    client: _FakeApiClient(),
                    storage: _FakeStorage(),
                  ),
                ),
                ChangeNotifierProvider<CartProvider>(
                  create: (_) => CartProvider(client: _FakeApiClient()),
                ),
                ChangeNotifierProvider<OrderProvider>(
                  create: (_) => OrderProvider(client: _FakeApiClient()),
                ),
                ChangeNotifierProvider<PrescriptionProvider>.value(
                  value: provider,
                ),
              ],
              child: const MaterialApp(home: ReviewScreen()),
            );

        // Wide Web (1280px >= 960): pinned left column + right review column.
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildReview());
        await tester.pumpAndSettle();

        expect(find.text('Ảnh đơn thuốc gốc'), findsOneWidget);
        expect(find.text('Phóng to'), findsOneWidget);
        expect(find.text('Rx · Thuốc kê đơn'), findsOneWidget);
        expect(find.textContaining('(Demo)'), findsNothing);
        expect(
          find.textContaining('Điểm đối chiếu hỗ trợ tìm sản phẩm'),
          findsNothing,
        );

        // Open fullscreen InteractiveViewer zoom modal
        await tester.tap(find.text('Phóng to'));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsOneWidget);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // Compact Mobile (390px < 960): collapsible card toggle present.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(buildReview());
        await tester.pumpAndSettle();
        expect(find.byTooltip('Thu gọn'), findsOneWidget);
        await tester.tap(find.byTooltip('Thu gọn'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Mở rộng'), findsOneWidget);
      },
    );
  });

  group('Packaging specs, unit conversion auto-proposal & WebAppFooter', () {
    testWidgets(
      'MedicineDetailScreen shows Quy cách đóng gói and ReviewScreen auto-converts Viên/Vỉ to Hộp cleanly',
      (tester) async {
        const utf8Headers = {'content-type': 'application/json; charset=utf-8'};
        final detailClient = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/medicines/11')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 11,
                    'name': 'Canxi + Vitamin D',
                    'generic_name': 'Calcium + Cholecalciferol',
                    'dosage': '600mg',
                    'dosage_form': 'Viên nén',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'units_per_pack': 30,
                    'blisters_per_pack': 3,
                    'price': 95000,
                    'stock': 40,
                    'sale_classification': 'OTC',
                    'online_sale_allowed': true,
                  },
                }),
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

        tester.view.physicalSize = const Size(1280, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(
                  client: detailClient,
                  storage: _FakeStorage(),
                ),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: detailClient),
              ),
              ChangeNotifierProvider<MedicineProvider>(
                create: (_) => MedicineProvider(client: detailClient),
              ),
            ],
            child: const MaterialApp(
              home: MedicineDetailScreen(medicineId: 11),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quy cách đóng gói'), findsOneWidget);
        expect(find.text('Hộp 3 vỉ x 10 viên'), findsOneWidget);

        // Test auto-conversion on ReviewScreen for Viên -> Hộp and Vỉ -> Hộp
        final rxProvider = PrescriptionProvider(client: _FakeApiClient());
        // ignore: invalid_use_of_visible_for_testing_member
        rxProvider.seedPrescriptionForTest(
          Prescription.fromJson({
            'id': 808,
            'prescription_no': 'RX00808',
            'status': 'PROCESSED',
            'items': [
              {
                'id': 1,
                'detected_name': 'Paracetamol Stella 500mg',
                'detected_quantity': 53,
                'detected_unit': 'Viên',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 1,
                    'name': 'Paracetamol Stella 500mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 10 vỉ x 10 viên',
                    'units_per_pack': 100,
                    'blisters_per_pack': 10,
                    'suggested_converted_quantity': 1,
                    'price': 45000,
                    'stock': 80,
                    'match_score': 1.0,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 2,
                'detected_name': 'Losartan 50mg',
                'detected_quantity': 6,
                'detected_unit': 'Vỉ',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 20,
                    'name': 'Losartan 50mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'units_per_pack': 30,
                    'blisters_per_pack': 3,
                    'suggested_converted_quantity': 2,
                    'price': 95000,
                    'stock': 50,
                    'match_score': 1.0,
                    'unit_mismatch': true,
                  },
                ],
              },
            ],
          }),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(
                  client: _FakeApiClient(),
                  storage: _FakeStorage(),
                ),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => OrderProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<PrescriptionProvider>.value(
                value: rxProvider,
              ),
            ],
            child: const MaterialApp(home: ReviewScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quy cách: Hộp 10 vỉ x 10 viên'), findsOneWidget);
        expect(find.text('Quy cách: Hộp 3 vỉ x 10 viên'), findsOneWidget);

        await tester.ensureVisible(find.text('Paracetamol Stella 500mg').last);
        await tester.tap(find.text('Paracetamol Stella 500mg').last);
        await tester.pumpAndSettle();

        final selectedPara =
            rxProvider.reviewItems.firstWhere((item) => item.id == 1);
        expect(selectedPara.effectiveQuantity, 1);
        expect(
          find.text(
            'Đã quy đổi tự động: 53 Viên ÷ 100 viên/Hộp (Hộp 10 vỉ x 10 viên) → Đề xuất 1 Hộp',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Losartan 50mg').last);
        await tester.tap(find.text('Losartan 50mg').last);
        await tester.pumpAndSettle();

        final selectedLosartan =
            rxProvider.reviewItems.firstWhere((item) => item.id == 2);
        expect(selectedLosartan.effectiveQuantity, 2);
        expect(
          find.text(
            'Đã quy đổi tự động: 6 Vỉ ÷ 3 vỉ/Hộp (Hộp 3 vỉ x 10 viên) → Đề xuất 2 Hộp',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ReviewScreen auto-converts Ống & Gói to Hộp and displays Cùng hoạt chất for VertiCare 500mg',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final rxProvider = PrescriptionProvider(client: _FakeApiClient());
        // ignore: invalid_use_of_visible_for_testing_member
        rxProvider.seedPrescriptionForTest(
          Prescription.fromJson({
            'id': 909,
            'prescription_no': 'RX00909',
            'status': 'PROCESSED',
            'items': [
              {
                'id': 1,
                'detected_name': 'Calci lactat pentahydrat Calcolife 65mg/ml; 10ml',
                'detected_quantity': 30,
                'detected_unit': 'Ống',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 27,
                    'name': 'Calcolife 65mg/ml; 10ml',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 20 ống uống 10ml',
                    'units_per_pack': 20,
                    'suggested_converted_quantity': 2,
                    'price': 120000,
                    'stock': 80,
                    'match_score': 1.0,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 2,
                'detected_name': 'Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg',
                'detected_quantity': 10,
                'detected_unit': 'Gói',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 29,
                    'name': 'Eu-dexfen 25mg Oral Solution',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 10 gói',
                    'units_per_pack': 10,
                    'suggested_converted_quantity': 1,
                    'price': 110000,
                    'stock': 80,
                    'match_score': 1.0,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 3,
                'detected_name': 'Acetylleucine Tanganil 500mg 500mg',
                'detected_quantity': 20,
                'detected_unit': 'Viên',
                'status': 'NOT_FOUND',
                'suggestion_notice':
                    'Thuốc không khớp trực tiếp, chỉ gợi ý theo thành phần hoạt chất — vui lòng kiểm tra lại với dược sĩ/bác sĩ trước khi xác nhận',
                'suggestions': [
                  {
                    'medicine_id': 30,
                    'name': 'VertiCare 500mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'units_per_pack': 30,
                    'blisters_per_pack': 3,
                    'suggested_converted_quantity': 1,
                    'price': 95000,
                    'stock': 80,
                    'match_score': 1.0,
                    'match_type': 'SAME_INGREDIENT',
                    'match_label': 'Cùng hoạt chất',
                    'unit_mismatch': true,
                  },
                ],
              },
            ],
          }),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(
                  client: _FakeApiClient(),
                  storage: _FakeStorage(),
                ),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => OrderProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<PrescriptionProvider>.value(
                value: rxProvider,
              ),
            ],
            child: const MaterialApp(home: ReviewScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cùng hoạt chất'), findsOneWidget);
        expect(find.text('Quy cách: Hộp 20 ống uống 10ml'), findsOneWidget);
        expect(find.text('Quy cách: Hộp 10 gói'), findsOneWidget);

        await tester.ensureVisible(find.text('Calcolife 65mg/ml; 10ml').last);
        await tester.tap(find.text('Calcolife 65mg/ml; 10ml').last);
        await tester.pumpAndSettle();

        final selectedCalcolife =
            rxProvider.reviewItems.firstWhere((item) => item.id == 1);
        expect(selectedCalcolife.effectiveQuantity, 2);
        expect(
          find.text(
            'Đã quy đổi tự động: 30 Ống ÷ 20 ống/Hộp (Hộp 20 ống uống 10ml) → Đề xuất 2 Hộp',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Eu-dexfen 25mg Oral Solution').last);
        await tester.tap(find.text('Eu-dexfen 25mg Oral Solution').last);
        await tester.pumpAndSettle();

        final selectedEudexfen =
            rxProvider.reviewItems.firstWhere((item) => item.id == 2);
        expect(selectedEudexfen.effectiveQuantity, 1);
        expect(
          find.text(
            'Đã quy đổi tự động: 10 Gói ÷ 10 gói/Hộp (Hộp 10 gói) → Đề xuất 1 Hộp',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('VertiCare 500mg').last);
        await tester.tap(find.text('VertiCare 500mg').last);
        await tester.pumpAndSettle();

        final selectedVerticare =
            rxProvider.reviewItems.firstWhere((item) => item.id == 3);
        expect(selectedVerticare.effectiveQuantity, 1);
        expect(
          find.text(
            'Đã quy đổi tự động: 20 Viên ÷ 30 viên/Hộp (Hộp 3 vỉ x 10 viên) → Đề xuất 1 Hộp',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ReviewScreen counts unit-mismatched direct matches as in-stock (4/6) and separates notice categories',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final rxProvider = PrescriptionProvider(client: _FakeApiClient());
        // ignore: invalid_use_of_visible_for_testing_member
        rxProvider.seedPrescriptionForTest(
          Prescription.fromJson({
            'id': 32,
            'prescription_no': 'RX00032',
            'status': 'PROCESSED',
            'in_stock_count': 4,
            'items': [
              {
                'id': 1,
                'detected_name': 'Nizatidin NITIDINE 150mg',
                'detected_quantity': 10,
                'detected_unit': 'Ống',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 26,
                    'name': 'NITIDINE 150mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 10 ống',
                    'units_per_pack': 10,
                    'suggested_converted_quantity': 1,
                    'price': 85000,
                    'stock': 50,
                    'match_score': 0.979,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 2,
                'detected_name': 'Calci lactat pentahydrat Calcolife 65mg/ml; 10ml',
                'detected_quantity': 30,
                'detected_unit': 'Ống',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 27,
                    'name': 'Calcolife 65mg/ml; 10ml',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 20 ống uống 10ml',
                    'units_per_pack': 20,
                    'suggested_converted_quantity': 2,
                    'price': 120000,
                    'stock': 50,
                    'match_score': 0.979,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 3,
                'detected_name':
                    'Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg',
                'detected_quantity': 30,
                'detected_unit': 'Viên',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 28,
                    'name': 'Neosamin forte 500mg; 20mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'units_per_pack': 30,
                    'suggested_converted_quantity': 1,
                    'price': 150000,
                    'stock': 50,
                    'match_score': 0.979,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 4,
                'detected_name': 'Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg',
                'detected_quantity': 10,
                'detected_unit': 'Gói',
                'status': 'PARTIAL_MATCH',
                'unit_mismatch': true,
                'suggestions': [
                  {
                    'medicine_id': 29,
                    'name': 'Eu-dexfen 25mg Oral Solution',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 10 gói',
                    'units_per_pack': 10,
                    'suggested_converted_quantity': 1,
                    'price': 110000,
                    'stock': 50,
                    'match_score': 0.979,
                    'unit_mismatch': true,
                  },
                ],
              },
              {
                'id': 5,
                'detected_name': 'Vinpocetin Letrofam 10mg',
                'detected_quantity': 20,
                'detected_unit': 'Viên',
                'status': 'NOT_FOUND',
                'suggestions': [],
              },
              {
                'id': 6,
                'detected_name': 'Acetylleurine Tanganil 500mg 500m',
                'detected_quantity': 20,
                'detected_unit': 'Viên',
                'status': 'NOT_FOUND',
                'suggestions': [
                  {
                    'medicine_id': 30,
                    'name': 'VertiCare 500mg',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'units_per_pack': 30,
                    'suggested_converted_quantity': 1,
                    'price': 95000,
                    'stock': 50,
                    'match_score': 1.0,
                    'match_type': 'SAME_INGREDIENT',
                    'match_label': 'Cùng hoạt chất',
                    'unit_mismatch': true,
                  },
                ],
              },
            ],
          }),
        );

        expect(rxProvider.foundInStockCount, 4);
        expect(rxProvider.selectableCount, 0);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(
                  client: _FakeApiClient(),
                  storage: _FakeStorage(),
                ),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => OrderProvider(client: _FakeApiClient()),
              ),
              ChangeNotifierProvider<PrescriptionProvider>.value(
                value: rxProvider,
              ),
            ],
            child: const MaterialApp(home: ReviewScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('4/6'), findsOneWidget);
        expect(
          find.textContaining('4 thuốc đã có trong kho nhưng lệch đơn vị'),
          findsOneWidget,
        );
        expect(
          find.textContaining('1 thuốc có gợi ý cùng hoạt chất'),
          findsOneWidget,
        );
        expect(
          find.textContaining('1 thuốc chưa tìm thấy trong kho'),
          findsOneWidget,
        );
        expect(find.text('Xác nhận đơn vị'), findsNWidgets(4));
        expect(find.textContaining('Khớp kho: NITIDINE 150mg'), findsOneWidget);
      },
    );

    testWidgets(
      'WebAppFooter shows 4 columns on wide Web >= 900px, hides on < 900px, and Admin SCR-16 shows 3 packaging fields',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: WebAppFooter(forceShowForTest: true),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Về AI Pharmacy'), findsOneWidget);
        expect(find.text('Danh mục thuốc'), findsOneWidget);
        expect(find.text('Hỗ trợ khách hàng'), findsOneWidget);
        expect(find.text('Thanh toán & Nền tảng'), findsOneWidget);
        expect(find.text('Tổng đài hỗ trợ: 1800 6868'), findsOneWidget);

        // Mobile viewport (< 900px): hidden completely even with forceShowForTest.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: WebAppFooter(forceShowForTest: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Về AI Pharmacy'), findsNothing);

        // Default non-web VM hides WebAppFooter even at 1280px.
        tester.view.physicalSize = const Size(1280, 900);
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: WebAppFooter()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Về AI Pharmacy'), findsNothing);

        // Admin SCR-16 Add Medicine modal displays all 3 packaging fields.
        final adminClient = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            final p = req.url.path;
            if (p.endsWith('/auth/me')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 1,
                    'full_name': 'Admin UI',
                    'email': 'admin@aipharmacy.vn',
                    'role': 'ADMIN',
                  },
                }),
                200,
              );
            }
            if (p.endsWith('/medicines')) {
              return http.Response(
                jsonEncode({'success': true, 'data': [], 'meta': {'total': 0}}),
                200,
              );
            }
            if (p.endsWith('/admin/orders') ||
                p.endsWith('/admin/prescriptions') ||
                p.endsWith('/categories')) {
              return http.Response(jsonEncode({'success': true, 'data': []}), 200);
            }
            return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
          }),
        );
        final auth = AuthProvider(
          client: adminClient,
          storage: _PreloadedStorage(
            initialUser: const UserProfile(
              id: 1,
              fullName: 'Admin UI',
              email: 'admin@aipharmacy.vn',
              role: 'ADMIN',
            ),
          ),
        );
        await auth.bootstrap();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: adminClient),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ],
            child: const MaterialApp(home: AdminScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Quản lý thuốc').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Thêm thuốc'));
        await tester.pumpAndSettle();

        expect(find.text('Quy cách đóng gói'), findsOneWidget);
        expect(find.text('Tổng số viên/gói mỗi hộp'), findsOneWidget);
        expect(find.text('Số vỉ mỗi hộp'), findsOneWidget);
      },
    );
  });

  group('Medicine image upload & thumbnails across Admin & Orders', () {
    const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

    testWidgets(
      'MedicineThumbnail resolves relative URLs, memory previews, and renders fallback cleanly',
      (tester) async {
        // Minimal valid 1x1 transparent PNG bytes
        final tinyPng = Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
          0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
          0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
          0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
          0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
          0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
          0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
          0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
          0x42, 0x60, 0x82,
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Row(
                children: [
                  const MedicineThumbnail(
                    imageUrl: '/files/medicines/real_01_paracetamol_stella.jpg',
                    size: 56,
                  ),
                  MedicineThumbnail(
                    imageUrl: null,
                    memoryBytes: tinyPng,
                    size: 96,
                    borderRadius: 16,
                  ),
                  const MedicineThumbnail(
                    imageUrl: null,
                    size: 48,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, hasLength(2));
        expect((images.first.image as NetworkImage).url, endsWith('/files/medicines/real_01_paracetamol_stella.jpg'));
        expect(images.last.image, isA<MemoryImage>());
        expect(find.byIcon(Icons.medication_rounded), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'AdminScreen shows MedicineThumbnail in Medicines, Inventory & Orders, and modal uploads/clears image_url via API',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final tinyPng = Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
          0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
          0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
          0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
          0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
          0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
          0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
          0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
          0x42, 0x60, 0x82,
        ]);

        var uploadCalled = false;
        String? savedMethod;
        String? savedPath;
        Map<String, dynamic>? savedPayload;

        final sampleMedicine = {
          'id': 11,
          'name': 'Canxi + Vitamin D',
          'generic_name': 'Calcium + Cholecalciferol',
          'dosage': '600mg',
          'unit': 'Hộp',
          'packaging_spec': 'Hộp 3 vỉ x 10 viên',
          'units_per_pack': 30,
          'blisters_per_pack': 3,
          'price': 79000,
          'stock': 89,
          'image_url': '/files/medicines/real_11_canxi_vitamin_d.jpg',
          'sale_classification': 'OTC',
          'online_sale_allowed': true,
          'purchase_limit_enabled': false,
        };

        final client = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            final p = req.url.path;
            if (p.endsWith('/auth/me')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 1,
                    'full_name': 'Admin UI',
                    'email': 'admin@aipharmacy.vn',
                    'role': 'ADMIN',
                  },
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/medicines') && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [sampleMedicine],
                  'meta': {'total': 1},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/inventory') && req.method == 'GET') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      ...sampleMedicine,
                      'medicine_id': 11,
                      'medicine_name': 'Canxi + Vitamin D',
                      'quantity': 89,
                    },
                  ],
                  'meta': {'total': 1},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/orders')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 91,
                      'order_no': 'HD000091',
                      'status': 'PENDING_CONFIRMATION',
                      'total_amount': 79000,
                      'customer_name': 'Khách A',
                      'recipient_name': 'Nguyễn Nhận Hàng',
                      'recipient_phone': '0911222333',
                      'shipping_address': '12 Lê Duẩn',
                      'payment_method': 'COD',
                      'payment_status': 'PENDING',
                      'issue_status': 'NONE',
                      'created_at': '2026-12-16T10:00:00Z',
                      'items': [
                        {
                          'id': 501,
                          'medicine_id': 11,
                          'medicine_name': 'Canxi + Vitamin D',
                          'image_url': '/files/medicines/real_11_canxi_vitamin_d.jpg',
                          'quantity': 1,
                          'unit_price': 79000,
                          'total_price': 79000,
                        },
                      ],
                    },
                  ],
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/medicines/upload-image') &&
                req.method == 'POST') {
              uploadCalled = true;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'image_url': '/files/medicines/med_uploaded_999.png',
                    'size': tinyPng.length,
                  },
                }),
                201,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/medicines/11') && req.method == 'PATCH') {
              savedMethod = req.method;
              savedPath = p;
              savedPayload = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    ...sampleMedicine,
                    'image_url': savedPayload!['image_url'],
                  },
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/prescriptions') || p.endsWith('/categories')) {
              return http.Response(
                jsonEncode({'success': true, 'data': []}),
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

        final auth = AuthProvider(
          client: client,
          storage: _PreloadedStorage(
            initialUser: const UserProfile(
              id: 1,
              fullName: 'Admin UI',
              email: 'admin@aipharmacy.vn',
              role: 'ADMIN',
            ),
          ),
        );
        await auth.bootstrap();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: client),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ],
            child: MaterialApp(
              home: AdminScreen(
                pickMedicineImageForTest: () async =>
                    (bytes: tinyPng, name: 'new_box.png'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tab Tồn kho hiển thị MedicineThumbnail (48x48)
        await tester.tap(find.text('Tồn kho').first);
        await tester.pumpAndSettle();
        expect(find.byType(MedicineThumbnail), findsAtLeastNWidgets(1));
        expect(find.text('Còn 89 Hộp'), findsOneWidget);

        // 2. Tab Đơn hàng hiển thị danh sách SẢN PHẨM kèm OrderItemProductRow & MedicineThumbnail
        await tester.tap(find.text('Đơn hàng').first);
        await tester.pumpAndSettle();
        expect(find.text('SẢN PHẨM (1)'), findsOneWidget);
        expect(find.byType(OrderItemProductRow), findsOneWidget);
        expect(find.byType(MedicineThumbnail), findsAtLeastNWidgets(1));

        // 3. Tab Quản lý thuốc hiển thị MedicineThumbnail (56x56) và modal upload ảnh mới
        await tester.tap(find.text('Quản lý thuốc').first);
        await tester.pumpAndSettle();
        expect(find.byType(MedicineThumbnail), findsAtLeastNWidgets(1));

        await tester.tap(find.text('Chỉnh sửa'));
        await tester.pumpAndSettle();
        expect(find.text('Ảnh minh họa sản phẩm'), findsOneWidget);
        expect(find.text('Đang dùng ảnh hiện tại của sản phẩm'), findsOneWidget);

        await tester.tap(find.text('Chọn ảnh sản phẩm'));
        await tester.pumpAndSettle();
        expect(uploadCalled, isTrue);
        expect(find.text('Đã tải ảnh mới lên sẵn sàng lưu'), findsOneWidget);

        await tester.tap(find.text('Lưu sản phẩm'));
        await tester.pumpAndSettle();
        expect(savedMethod, 'PATCH');
        expect(savedPath, endsWith('/admin/medicines/11'));
        expect(savedPayload?['image_url'], '/files/medicines/med_uploaded_999.png');

        // 4. Kiểm tra nút "Dùng ảnh mặc định" gửi image_url = null khi lưu
        await tester.tap(find.text('Chỉnh sửa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dùng ảnh mặc định'));
        await tester.pumpAndSettle();
        expect(find.text('Đang dùng ảnh mặc định (chưa chọn ảnh)'), findsOneWidget);
        await tester.tap(find.text('Lưu sản phẩm'));
        await tester.pumpAndSettle();
        expect(savedPayload?.containsKey('image_url'), isTrue);
        expect(savedPayload?['image_url'], isNull);
      },
    );

    testWidgets(
      'Customer OrderDetailScreen renders OrderItemProductRow with MedicineThumbnail',
      (tester) async {
        final client = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/orders/91')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 91,
                    'order_no': 'HD000091',
                    'status': 'PENDING_CONFIRMATION',
                    'total_amount': 79000,
                    'payment_method': 'COD',
                    'payment_status': 'PENDING',
                    'issue_status': 'NONE',
                    'created_at': '2026-12-16T10:00:00Z',
                    'items': [
                      {
                        'id': 501,
                        'medicine_id': 11,
                        'medicine_name': 'Canxi + Vitamin D',
                        'image_url': '/files/medicines/real_11_canxi_vitamin_d.jpg',
                        'quantity': 1,
                        'unit_price': 79000,
                        'total_price': 79000,
                      },
                    ],
                  },
                }),
                200,
                headers: utf8Headers,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
          }),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: client),
              ChangeNotifierProvider<AuthProvider>(
                create: (_) => AuthProvider(client: client, storage: _FakeStorage()),
              ),
              ChangeNotifierProvider<CartProvider>(
                create: (_) => CartProvider(client: client),
              ),
              ChangeNotifierProvider<OrderProvider>(
                create: (_) => OrderProvider(client: client),
              ),
            ],
            child: const MaterialApp(home: OrderDetailScreen(orderId: 91)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrderItemProductRow), findsOneWidget);
        expect(find.byType(MedicineThumbnail), findsOneWidget);
        final img = tester.widget<Image>(find.byType(Image).first);
        expect((img.image as NetworkImage).url, endsWith('/files/medicines/real_11_canxi_vitamin_d.jpg'));
      },
    );
  });

  group('MedicineSearchBarWithSuggestions live autocomplete & screens', () {
    const utf8Headers = {'content-type': 'application/json; charset=utf-8'};

    testWidgets(
      'enforces min 2 chars, 250ms debounce, Vietnamese highlight, Esc/outside/X clear, and View All',
      (tester) async {
        final ctrl = TextEditingController();
        addTearDown(ctrl.dispose);

        final fetchCalls = <(String, int)>[];
        Medicine? selected;
        String? submitted;
        String? viewedAll;
        var cleared = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: MedicineSearchBarWithSuggestions(
                      controller: ctrl,
                      mode: MedicineSearchMode.customer,
                      fetchSuggestions: (q, limit) async {
                        fetchCalls.add((q, limit));
                        if (q == 'khongco') return const [];
                        return [
                          Medicine.fromJson({
                            'id': 1,
                            'name': 'Thuốc viêm xoang ABC',
                            'generic_name': 'Xuyên khung',
                            'packaging_spec': 'Hộp 10 lọ',
                            'unit': 'Hộp',
                            'price': 75000,
                            'stock_quantity': 25,
                            'prescription_type': 'OTC',
                          }),
                        ];
                      },
                      onSelected: (m) => selected = m,
                      onSubmitted: (q) => submitted = q,
                      onClear: () => cleared = true,
                      onViewAll: (q) => viewedAll = q,
                    ),
                  ),
                  const SizedBox(height: 200),
                  const Text('Outside tap target'),
                ],
              ),
            ),
          ),
        );

        // Under 2 chars -> no API call & no dropdown
        await tester.enterText(find.byType(TextField), 'p');
        await tester.pump(const Duration(milliseconds: 300));
        expect(fetchCalls, isEmpty);
        expect(find.textContaining('Xem tất cả kết quả'), findsNothing);

        // Debounce 250ms: not called at 100ms, called once at >=250ms
        await tester.enterText(find.byType(TextField), 'viem xoang');
        await tester.pump(const Duration(milliseconds: 100));
        expect(fetchCalls, isEmpty);

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(fetchCalls, [('viem xoang', 6)]);
        expect(
          find.textContaining("Xem tất cả kết quả cho 'viem xoang'"),
          findsOneWidget,
        );
        expect(find.text('Xuyên khung • Hộp 10 lọ'), findsOneWidget);
        expect(find.text('75.000đ'), findsOneWidget);
        expect(find.text('OTC'), findsOneWidget);

        // Highlight accent-insensitive substring inside RichText
        final highlighted = find.byWidgetPredicate((w) {
          if (w is RichText) {
            final plain = w.text.toPlainText();
            if (plain == 'Thuốc viêm xoang ABC' && w.text is TextSpan) {
              final children = (w.text as TextSpan).children ?? const [];
              return children.any(
                (span) =>
                    span is TextSpan &&
                    span.text == 'viêm xoang' &&
                    span.style?.color == AppTheme.primaryDark,
              );
            }
          }
          return false;
        });
        expect(highlighted, findsOneWidget);

        // Esc closes dropdown cleanly
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(
          find.textContaining("Xem tất cả kết quả cho 'viem xoang'"),
          findsNothing,
        );

        // Empty search shows empty message and tapping outside closes dropdown
        await tester.enterText(find.byType(TextField), 'khongco');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(
          find.text("Không tìm thấy sản phẩm phù hợp với 'khongco'"),
          findsOneWidget,
        );

        await tester.tap(find.text('Outside tap target'));
        await tester.pump();
        expect(
          find.text("Không tìm thấy sản phẩm phù hợp với 'khongco'"),
          findsNothing,
        );

        // X clears text and calls onClear; ViewAll triggers callback
        await tester.enterText(find.byType(TextField), 'viem xoang');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        await tester.tap(find.text("Xem tất cả kết quả cho 'viem xoang'"));
        await tester.pump();
        expect(viewedAll, 'viem xoang');

        await tester.tap(find.byTooltip('Xóa từ khóa'));
        await tester.pump();
        expect(ctrl.text, isEmpty);
        expect(cleared, isTrue);

        // Selecting suggestion invokes onSelected and closes dropdown
        await tester.enterText(find.byType(TextField), 'viem xoang');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        await tester.tap(find.text('Xuyên khung • Hộp 10 lọ'));
        await tester.pump();
        expect(selected?.id, 1);
        expect(
          find.textContaining("Xem tất cả kết quả cho 'viem xoang'"),
          findsNothing,
        );
        expect(submitted, isNull);
      },
    );

    testWidgets(
      'ignores stale slow API responses and cleans up safely on dispose',
      (tester) async {
        final ctrl = TextEditingController();
        addTearDown(ctrl.dispose);

        final firstCompleter = Completer<List<Medicine>>();
        final secondCompleter = Completer<List<Medicine>>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MedicineSearchBarWithSuggestions(
                controller: ctrl,
                mode: MedicineSearchMode.customer,
                fetchSuggestions: (q, limit) {
                  if (q == 'ca') return firstCompleter.future;
                  return secondCompleter.future;
                },
                onSelected: (_) {},
                onSubmitted: (_) {},
              ),
            ),
          ),
        );

        await tester.enterText(find.byType(TextField), 'ca');
        await tester.pump(const Duration(milliseconds: 260));
        await tester.enterText(find.byType(TextField), 'par');
        await tester.pump(const Duration(milliseconds: 260));

        // Second request finishes first
        secondCompleter.complete([
          Medicine.fromJson({
            'id': 1,
            'name': 'Paracetamol Stella 500mg',
            'price': 40000,
            'stock': 50,
          }),
        ]);
        await tester.pump();
        expect(
          find.text('Paracetamol Stella 500mg', findRichText: true),
          findsOneWidget,
        );

        // Slow first request arrives late -> must NOT overwrite newer results
        firstCompleter.complete([
          Medicine.fromJson({
            'id': 27,
            'name': 'Calcolife 65mg/ml; 10ml',
            'price': 120000,
            'stock': 80,
          }),
        ]);
        await tester.pump();
        expect(
          find.text('Paracetamol Stella 500mg', findRichText: true),
          findsOneWidget,
        );
        expect(
          find.text('Calcolife 65mg/ml; 10ml', findRichText: true),
          findsNothing,
        );

        // Disposing while overlay is open must cleanly remove OverlayEntry
        await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
        await tester.pump();
      },
    );

    testWidgets(
      'HomeScreen & CatalogScreen navigate to MedicineDetail and Catalog on suggestion / View All',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final seenMedicineSearches = <String?>[];
        final client = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            final p = req.url.path;
            if (p.endsWith('/categories')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {'id': 3, 'name': 'Vitamin - Khoáng chất'},
                  ],
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/medicines/suggestions')) {
              final q = req.url.queryParameters['q'] ?? '';
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    if (q.contains('canxi'))
                      {
                        'id': 11,
                        'name': 'Canxi + Vitamin D',
                        'generic_name': 'Canxi + Vitamin D3',
                        'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                        'unit': 'Hộp',
                        'price': 125000,
                        'stock_quantity': 89,
                        'prescription_type': 'OTC',
                      }
                    else
                      {
                        'id': 1,
                        'name': 'Paracetamol Stella 500mg',
                        'generic_name': 'Paracetamol',
                        'packaging_spec': 'Hộp 10 vỉ x 10 viên',
                        'unit': 'Hộp',
                        'price': 40000,
                        'stock_quantity': 120,
                        'prescription_type': 'OTC',
                      },
                  ],
                  'meta': {'total': 1},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/medicines/11')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 11,
                    'name': 'Canxi + Vitamin D',
                    'generic_name': 'Canxi + Vitamin D3',
                    'unit': 'Hộp',
                    'packaging_spec': 'Hộp 3 vỉ x 10 viên',
                    'price': 125000,
                    'stock': 89,
                    'sale_classification': 'OTC',
                    'online_sale_allowed': 1,
                  },
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/medicines/11/eligibility')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'allowed': true},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/medicines')) {
              seenMedicineSearches.add(req.url.queryParameters['search']);
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 1,
                      'name': 'Paracetamol Stella 500mg',
                      'unit': 'Hộp',
                      'price': 40000,
                      'stock': 120,
                      'sale_classification': 'OTC',
                    },
                  ],
                  'meta': {'total': 1},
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

        final authProvider = AuthProvider(
          client: client,
          storage: _PreloadedStorage(
            initialUser: const UserProfile(
              id: 2,
              fullName: 'Khách Demo',
              email: 'user@aipharmacy.vn',
            ),
          ),
        );
        await authProvider.bootstrap();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: client),
              ChangeNotifierProvider.value(value: authProvider),
              ChangeNotifierProvider(create: (_) => MedicineProvider(client: client)),
              ChangeNotifierProvider(create: (_) => CartProvider(client: client)),
              ChangeNotifierProvider(create: (_) => OrderProvider(client: client)),
            ],
            child: MaterialApp(
              routes: {
                '/': (_) => const HomeScreen(),
                '/catalog': (_) => const HomeScreen(initialSection: 1),
              },
              onGenerateRoute: (settings) {
                if (settings.name == '/medicine/11') {
                  return MaterialPageRoute(
                    builder: (_) => const MedicineDetailScreen(medicineId: 11),
                  );
                }
                return null;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'canxi');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(find.text('Canxi + Vitamin D3 • Hộp 3 vỉ x 10 viên'), findsOneWidget);
        await tester.tap(find.text('Canxi + Vitamin D3 • Hộp 3 vỉ x 10 viên'));
        await tester.pumpAndSettle();

        expect(find.byType(MedicineDetailScreen), findsOneWidget);
        expect(find.text('Canxi + Vitamin D'), findsWidgets);

        // Return to HomeScreen and click "Xem tất cả kết quả..." -> opens CatalogScreen
        Navigator.of(tester.element(find.byType(MedicineDetailScreen))).pop();
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'paracetamol');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        await tester.tap(find.text("Xem tất cả kết quả cho 'paracetamol'"));
        await tester.pumpAndSettle();

        expect(seenMedicineSearches, contains('paracetamol'));
        expect(find.text('Danh mục sản phẩm'), findsOneWidget);
      },
    );

    testWidgets(
      'AdminScreen Medicines & Inventory live search shows Đang ẩn / Stock and opens edit modals cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final hiddenMedicine = {
          'id': 88,
          'category_id': 1,
          'name': 'Thuốc Cũ Ngừng Bán',
          'generic_name': 'Hoạt chất cũ',
          'unit': 'Hộp',
          'packaging_spec': 'Hộp 2 vỉ x 10 viên',
          'price': 48000,
          'stock_quantity': 12,
          'stock': 12,
          'is_active': false,
          'sale_classification': 'OTC',
          'prescription_type': 'OTC',
          'online_sale_allowed': 1,
        };
        final canxiMedicine = {
          'id': 11,
          'category_id': 3,
          'medicine_id': 11,
          'medicine_name': 'Canxi + Vitamin D',
          'name': 'Canxi + Vitamin D',
          'generic_name': 'Canxi + D3',
          'unit': 'Hộp',
          'packaging_spec': 'Hộp 3 vỉ x 10 viên',
          'price': 125000,
          'stock_quantity': 89,
          'stock': 89,
          'quantity': 89,
          'is_active': true,
          'sale_classification': 'OTC',
          'prescription_type': 'OTC',
        };

        final client = ApiClient(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((req) async {
            final p = req.url.path;
            if (p.endsWith('/auth/me')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'id': 1,
                    'full_name': 'Admin Search',
                    'email': 'admin@aipharmacy.vn',
                    'role': 'ADMIN',
                  },
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/medicines')) {
              final q = req.url.queryParameters['q'] ?? '';
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': q == 'cu' ? [hiddenMedicine] : [canxiMedicine],
                  'meta': {'total': 1},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/admin/inventory')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [canxiMedicine],
                  'meta': {'total': 1},
                }),
                200,
                headers: utf8Headers,
              );
            }
            if (p.endsWith('/categories')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {'id': 1, 'name': 'Giảm đau'},
                    {'id': 3, 'name': 'Vitamin - Khoáng chất'},
                  ],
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

        final authProvider = AuthProvider(
          client: client,
          storage: _PreloadedStorage(
            initialUser: const UserProfile(
              id: 1,
              fullName: 'Admin Search',
              email: 'admin@aipharmacy.vn',
              role: 'ADMIN',
            ),
          ),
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

        // Tab Quản lý thuốc -> search "cu" -> displays hidden medicine & Đang ẩn -> opens Chỉnh sửa thuốc
        await tester.tap(find.widgetWithText(ListTile, 'Quản lý thuốc'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('admin-medicines-search-bar')),
            matching: find.byType(TextField),
          ),
          'cu',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(find.text('Đang ẩn'), findsOneWidget);
        expect(find.text('Tồn: 12'), findsOneWidget);
        await tester.tap(find.text('Tồn: 12'));
        await tester.pumpAndSettle();

        expect(find.text('Chỉnh sửa thuốc'), findsOneWidget);
        expect(find.text("Xem tất cả kết quả cho 'cu'"), findsNothing);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // Tab Tồn kho -> search "canxi" -> displays Còn 89 Hộp -> opens Cập nhật tồn kho
        await tester.tap(find.widgetWithText(ListTile, 'Tồn kho'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byKey(const ValueKey('admin-inventory-search-bar')),
            matching: find.byType(TextField),
          ),
          'canxi',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(find.text('Còn 89 Hộp'), findsWidgets);
        await tester.tap(find.text('Canxi + D3 • Hộp 3 vỉ x 10 viên'));
        await tester.pumpAndSettle();

        expect(find.text('Tồn kho · Canxi + Vitamin D'), findsOneWidget);
        expect(find.text('Lưu tồn kho'), findsOneWidget);
      },
    );
  });
}

class _PendingUploadApiClient extends ApiClient {
  _PendingUploadApiClient(this._future)
      : super(
          tokenStore: _StaticTokenStore(),
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );

  final Future<http.StreamedResponse> _future;

  @override
  Future<Map<String, dynamic>> uploadPrescriptionImage({
    required Uint8List bytes,
    required String filename,
    bool authenticated = true,
  }) async {
    final streamed = await _future;
    final raw = await streamed.stream.bytesToString();
    return jsonDecode(raw) as Map<String, dynamic>;
  }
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
