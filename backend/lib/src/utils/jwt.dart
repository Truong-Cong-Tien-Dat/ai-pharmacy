/// Phát hành & xác thực JWT HS256 (mục 52).
///
/// Tự implement HS256 bằng HMAC-SHA256 (package:crypto) để không phụ thuộc
/// API của thư viện JWT bên ngoài — payload và chữ ký đều là base64url.
///
/// Access token: JWT ngắn hạn (mặc định 1h).
/// Refresh token: chuỗi ngẫu nhiên, chỉ lưu SHA-256 trong DB để thu hồi được.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../config/app_config.dart';

class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;
}

class AuthClaims {
  const AuthClaims({
    required this.userId,
    required this.email,
    required this.role,
  });

  final int userId;
  final String email;
  final String role;
}

class JwtService {
  JwtService(this._config);

  final AppConfig _config;

  /// Tạo access token chứa userId (sub), email, role.
  String createAccessToken({
    required int userId,
    required String email,
    required String role,
  }) {
    final issuedAt = DateTime.now().toUtc();
    final expiresAt = issuedAt.add(_config.accessTokenTtl);

    final header = {'alg': 'HS256', 'typ': 'JWT'};
    final payload = {
      'iss': _config.jwtIssuer,
      'sub': userId.toString(),
      'email': email,
      'role': role,
      'iat': _epochSeconds(issuedAt),
      'exp': _epochSeconds(expiresAt),
    };

    return _sign(header, payload);
  }

  /// Xác thực access token. Trả về null nếu token sai, sai chữ ký hoặc hết hạn.
  ///
  /// So sánh chữ ký bằng thời gian cố định để không rò rỉ thông tin.
  AuthClaims? verifyAccessToken(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;

    final signingInput = '${parts[0]}.${parts[1]}';
    final expected = _signature(signingInput);
    final actual = _base64UrlDecode(parts[2]);
    if (actual == null) return null;
    if (!_constantTimeEquals(expected, actual)) return null;

    final headerJson = _decodeSegment(parts[0]);
    final payloadJson = _decodeSegment(parts[1]);
    if (headerJson == null || payloadJson == null) return null;

    // Chống thuật toán confusion: chỉ chấp nhận HS256.
    if (headerJson['alg'] != 'HS256') return null;
    if (payloadJson['iss'] != _config.jwtIssuer) return null;

    final exp = payloadJson['exp'];
    if (exp is! int) return null;
    if (DateTime.now().toUtc().isAfter(
      DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true),
    )) {
      return null;
    }

    final userId = int.tryParse(payloadJson['sub']?.toString() ?? '');
    if (userId == null) return null;

    return AuthClaims(
      userId: userId,
      email: payloadJson['email']?.toString() ?? '',
      role: payloadJson['role']?.toString() ?? 'USER',
    );
  }

  /// Refresh token là chuỗi random, không phải JWT (để thu hồi được).
  String generateRefreshToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(48, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  DateTime refreshTokenExpiry() =>
      DateTime.now().toUtc().add(_config.refreshTokenTtl);

  // ---------------------------------------------------------------
  // Nội bộ
  // ---------------------------------------------------------------

  String _sign(Map<String, dynamic> header, Map<String, dynamic> payload) {
    final signingInput =
        '${_encodeSegment(header)}.${_encodeSegment(payload)}';
    return '$signingInput.${_base64UrlEncode(_signature(signingInput))}';
  }

  Uint8List _signature(String signingInput) {
    final hmac = Hmac(sha256, utf8.encode(_config.jwtSecret));
    return Uint8List.fromList(
      hmac.convert(utf8.encode(signingInput)).bytes,
    );
  }

  int _epochSeconds(DateTime value) =>
      value.millisecondsSinceEpoch ~/ 1000;

  String _encodeSegment(Map<String, dynamic> value) =>
      _base64UrlEncode(utf8.encode(jsonEncode(value)));

  Map<String, dynamic>? _decodeSegment(String segment) {
    try {
      final decoded = utf8.decode(_base64UrlDecode(segment)!);
      final json = jsonDecode(decoded);
      return json is Map ? Map<String, dynamic>.from(json) : null;
    } catch (_) {
      return null;
    }
  }

  String _base64UrlEncode(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  Uint8List? _base64UrlDecode(String value) {
    try {
      // base64Url yêu cầu padding đúng số ký tự.
      final padding = (4 - (value.length % 4)) % 4;
      return base64Url.decode(value + ('=' * padding));
    } catch (_) {
      return null;
    }
  }

  bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
