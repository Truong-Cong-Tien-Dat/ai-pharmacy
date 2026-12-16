/// Tiện ích dò địa chỉ IP mạng LAN của máy chủ để điện thoại quét QR truy cập.
library;

import 'dart:io';

import '../config/app_config.dart';

/// Thông tin một card mạng IPv4 dùng cho bộ lọc LAN (thuận tiện unit test).
class LanInterfaceAddress {
  const LanInterfaceAddress({
    required this.interfaceName,
    required this.address,
    this.isLoopback = false,
  });

  final String interfaceName;
  final String address;
  final bool isLoopback;
}

const _virtualInterfacePrefixes = <String>[
  'lo',
  'docker',
  'br-',
  'veth',
  'virbr',
  'vmnet',
  'vboxnet',
  'tun',
  'tap',
  'podman',
  'cni',
  'flannel',
  'kube',
  'wg',
  'zt',
  'tailscale',
];

bool isVirtualInterfaceName(String name) {
  final lower = name.trim().toLowerCase();
  return _virtualInterfacePrefixes.any(lower.startsWith);
}

int _privateIpv4Priority(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return 0;
  final a = int.tryParse(parts[0]);
  final b = int.tryParse(parts[1]);
  final c = int.tryParse(parts[2]);
  final d = int.tryParse(parts[3]);
  if (a == null || b == null || c == null || d == null) return 0;
  if (a < 0 || a > 255 || b < 0 || b > 255 || c < 0 || c > 255 || d < 0 || d > 255) {
    return 0;
  }
  if (a == 127) return 0;
  if (a == 192 && b == 168) return 3;
  if (a == 10) return 2;
  if (a == 172 && b >= 16 && b <= 31) return 1;
  return 0;
}

int _interfacePreference(String name) {
  final lower = name.trim().toLowerCase();
  if (lower.startsWith('wl') || lower.startsWith('wifi')) return 2;
  if (lower.startsWith('en') || lower.startsWith('eth')) return 1;
  return 0;
}

/// Chọn địa chỉ IPv4 LAN ưu tiên nhất (`192.168.x.x` > `10.x.x.x` > `172.16-31.x.x`),
/// bỏ qua loopback và các interface ảo docker/bridge.
String? selectPreferredLanIpv4(Iterable<LanInterfaceAddress> candidates) {
  LanInterfaceAddress? best;
  var bestIpScore = -1;
  var bestIfScore = -1;

  for (final candidate in candidates) {
    if (candidate.isLoopback) continue;
    if (isVirtualInterfaceName(candidate.interfaceName)) continue;

    final ipScore = _privateIpv4Priority(candidate.address);
    if (ipScore == 0) continue;

    final ifScore = _interfacePreference(candidate.interfaceName);
    if (ipScore > bestIpScore ||
        (ipScore == bestIpScore && ifScore > bestIfScore)) {
      best = candidate;
      bestIpScore = ipScore;
      bestIfScore = ifScore;
    }
  }

  return best?.address;
}

/// Tự động dò địa chỉ IPv4 LAN nội bộ hiện tại của máy chủ.
Future<String?> detectLanIpv4() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
  );
  final candidates = <LanInterfaceAddress>[];
  for (final iface in interfaces) {
    for (final addr in iface.addresses) {
      candidates.add(
        LanInterfaceAddress(
          interfaceName: iface.name,
          address: addr.address,
          isLoopback: addr.isLoopback,
        ),
      );
    }
  }
  return selectPreferredLanIpv4(candidates);
}

bool _isLoopbackHost(String? host) {
  if (host == null || host.isEmpty) return true;
  final lower = host.toLowerCase();
  return lower == 'localhost' ||
      lower == '127.0.0.1' ||
      lower == '::1' ||
      lower == '0.0.0.0';
}

/// Trả về base URL cho QR code điện thoại truy cập.
///
/// Nếu `PUBLIC_BASE_URL` được cấu hình tới một host không phải loopback (ví dụ
/// IP LAN hoặc domain ngrok/production) thì dùng giá trị đó để ghi đè.
/// Ngược lại tự động dò IPv4 LAN + cổng thực tế của server.
Future<String> resolveQrBaseUrl(
  AppConfig config, {
  Future<String?> Function() detectIp = detectLanIpv4,
}) async {
  final configured = config.publicBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(configured);
  if (configured.isNotEmpty && uri != null && !_isLoopbackHost(uri.host)) {
    return configured;
  }

  final lanIp = await detectIp();
  if (lanIp != null && lanIp.isNotEmpty) {
    return 'http://$lanIp:${config.port}';
  }

  return configured.isNotEmpty ? configured : 'http://127.0.0.1:${config.port}';
}

String buildQrPaymentUrl({
  required String baseUrl,
  required String transactionCode,
}) {
  final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  return '$cleanBase/pay/qr/$transactionCode';
}
