import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/models/models.dart';
import 'package:backend/src/services/order_service.dart';
import 'package:backend/src/utils/network.dart';
import 'package:backend/src/utils/qr_payment_html.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:test/test.dart';

void main() {
  group('LAN IP detection & QR URL builder', () {
    test('prefers 192.168.x.x over 10.x.x.x and 172.16-31.x.x, ignoring docker/virtual/loopback', () {
      final ip = selectPreferredLanIpv4([
        const LanInterfaceAddress(
          interfaceName: 'lo',
          address: '127.0.0.1',
          isLoopback: true,
        ),
        const LanInterfaceAddress(
          interfaceName: 'docker0',
          address: '172.17.0.1',
        ),
        const LanInterfaceAddress(
          interfaceName: 'br-7e76122bdda2',
          address: '192.168.49.1',
        ),
        const LanInterfaceAddress(
          interfaceName: 'eth0',
          address: '172.20.10.4',
        ),
        const LanInterfaceAddress(
          interfaceName: 'eth1',
          address: '10.0.0.15',
        ),
        const LanInterfaceAddress(
          interfaceName: 'wlp45s0',
          address: '192.168.1.42',
        ),
      ]);

      expect(ip, '192.168.1.42');
    });

    test('falls back to 10.x.x.x or 172.16-31.x.x when 192.168 is absent', () {
      expect(
        selectPreferredLanIpv4([
          const LanInterfaceAddress(interfaceName: 'docker0', address: '172.17.0.1'),
          const LanInterfaceAddress(interfaceName: 'eth0', address: '172.24.0.8'),
          const LanInterfaceAddress(interfaceName: 'wlan0', address: '10.12.0.99'),
        ]),
        '10.12.0.99',
      );
      expect(
        selectPreferredLanIpv4([
          const LanInterfaceAddress(interfaceName: 'veth123', address: '192.168.100.2'),
          const LanInterfaceAddress(interfaceName: 'enp3s0', address: '172.24.0.8'),
        ]),
        '172.24.0.8',
      );
      expect(
        selectPreferredLanIpv4([
          const LanInterfaceAddress(interfaceName: 'lo', address: '127.0.0.1', isLoopback: true),
          const LanInterfaceAddress(interfaceName: 'docker0', address: '172.17.0.1'),
        ]),
        isNull,
      );
    });

    test('resolveQrBaseUrl ignores localhost fallback and builds LAN IP with actual port', () async {
      final config = AppConfig.forTesting(
        publicBaseUrl: 'http://localhost:8080',
        port: 8081,
      );
      final base = await resolveQrBaseUrl(
        config,
        detectIp: () async => '192.168.88.173',
      );
      expect(base, 'http://192.168.88.173:8081');
      expect(
        buildQrPaymentUrl(baseUrl: base, transactionCode: 'QR1_1234'),
        'http://192.168.88.173:8081/pay/qr/QR1_1234',
      );
    });

    test('resolveQrBaseUrl allows non-loopback PUBLIC_BASE_URL override', () async {
      final config = AppConfig.forTesting(
        publicBaseUrl: 'https://demo.aipharmacy.vn/',
        port: 8081,
      );
      final base = await resolveQrBaseUrl(
        config,
        detectIp: () async => '192.168.88.173',
      );
      expect(base, 'https://demo.aipharmacy.vn');
    });
  });

  group('Order statuses, payment methods & HTML formatting', () {
    test('OrderStatus maps Shopee statuses and legacy database values cleanly', () {
      expect(OrderStatus.fromValue('PENDING_CONFIRMATION'), OrderStatus.pendingConfirmation);
      expect(OrderStatus.fromValue('PREPARING'), OrderStatus.preparing);
      expect(OrderStatus.fromValue('SHIPPING'), OrderStatus.shipping);
      expect(OrderStatus.fromValue('DELIVERED'), OrderStatus.delivered);
      expect(OrderStatus.fromValue('PAID'), OrderStatus.pendingConfirmation);
      expect(OrderStatus.fromValue('PROCESSING'), OrderStatus.preparing);
      expect(OrderStatus.fromValue('COMPLETED'), OrderStatus.delivered);
    });

    test('OrderService.normalizePaymentMethod defaults to QR and validates QR/COD', () {
      expect(OrderService.normalizePaymentMethod(null), 'QR');
      expect(OrderService.normalizePaymentMethod(''), 'QR');
      expect(OrderService.normalizePaymentMethod('qr'), 'QR');
      expect(OrderService.normalizePaymentMethod('cod'), 'COD');
      expect(
        () => OrderService.normalizePaymentMethod('BANK'),
        throwsA(isA<AppException>()),
      );
    });

    test('QR mobile HTML escapes input and formats VND', () {
      expect(formatVnd(135000), '135.000 đ');
      final html = renderQrCheckoutPage(
        transactionCode: 'QR1_999',
        orderNo: 'HD000001',
        amount: 135000,
        customerName: '<script>alert(1)</script>',
        itemCount: 2,
      );
      expect(html, contains('Nhà thuốc AI Pharmacy'));
      expect(html, contains('135.000 đ'));
      expect(html, contains('Xác nhận thanh toán'));
      expect(html, isNot(contains('<script>alert(1)</script>')));

      final okHtml = renderQrSuccessPage(
        transactionCode: 'QR1_999',
        orderNo: 'HD000001',
        amount: 135000,
      );
      expect(okHtml, contains('Thanh toán thành công!'));
    });

    test('Validator.optionalPhone and Order JSON preserve recipient fields', () {
      expect(Validator.optionalPhone({}, 'recipient_phone'), isNull);
      expect(
        Validator.optionalPhone({'recipient_phone': '   '}, 'recipient_phone'),
        isNull,
      );
      expect(
        Validator.optionalPhone(
          {'recipient_phone': ' +84 901-234-567 '},
          'recipient_phone',
        ),
        '+84 901-234-567',
      );
      expect(
        () => Validator.optionalPhone(
          {'recipient_phone': '123'},
          'recipient_phone',
        ),
        throwsA(isA<AppException>()),
      );

      final order = Order.fromRow({
        'id': 9,
        'user_id': 2,
        'status': 'DRAFT',
        'total_amount': 55000,
        'recipient_name': 'Trần Thị B',
        'recipient_phone': '0912345678',
        'shipping_address': '25 Bạch Đằng',
        'issue_status': 'NONE',
        'created_at': DateTime.utc(2026, 12, 16),
      });
      final json = order.toJson();
      expect(json['recipient_name'], 'Trần Thị B');
      expect(json['recipient_phone'], '0912345678');
      expect(json['shipping_address'], '25 Bạch Đằng');
    });
  });
}
