import 'dart:convert';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/utils/jwt.dart';
import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

const String testSecret = 'test-secret-test-secret-at-least-32-chars';

/// Dựng token có chữ ký HMAC-SHA256 hợp lệ với secret cho trước.
///
/// Dùng để kiểm tra các trường hợp `JwtService` phải từ chối
/// (alg sai, iss sai, hết hạn) — những trường hợp mà service tạo token
/// bình thường không sinh ra được.
String _forgeToken(Map<String, dynamic> header, Map<String, dynamic> payload) {
  String b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  final signingInput =
      '${b64(utf8.encode(jsonEncode(header)))}.${b64(utf8.encode(jsonEncode(payload)))}';

  final hmac = Hmac(sha256, utf8.encode(testSecret));
  return '$signingInput.${b64(hmac.convert(utf8.encode(signingInput)).bytes)}';
}

Map<String, dynamic> _payload({
  int userId = 1,
  String issuer = 'ai-pharmacy-test',
  String email = 'a@b.vn',
  String role = 'USER',
  int? expiresAtSeconds,
}) =>
    {
      'iss': issuer,
      'sub': userId.toString(),
      'email': email,
      'role': role,
      'iat': 1700000000,
      'exp': expiresAtSeconds ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600,
    };

void main() {
  final jwt = JwtService(AppConfig.forTesting(jwtSecret: testSecret));

  group('tạo & xác thực access token', () {
    test('token hợp lệ trả về đúng claims', () {
      final token = jwt.createAccessToken(
        userId: 42,
        email: 'user@aipharmacy.vn',
        role: 'USER',
      );

      final claims = jwt.verifyAccessToken(token);
      expect(claims, isNotNull);
      expect(claims!.userId, 42);
      expect(claims.email, 'user@aipharmacy.vn');
      expect(claims.role, 'USER');
    });

    test('token có đúng 3 phần header.payload.signature', () {
      final token = jwt.createAccessToken(
        userId: 1,
        email: 'a@b.vn',
        role: 'USER',
      );
      expect(token.split('.'), hasLength(3));
    });

    test('mỗi token có iat/exp riêng, hợp lệ theo thời gian', () {
      final token = jwt.createAccessToken(
        userId: 1,
        email: 'a@b.vn',
        role: 'USER',
      );
      final payloadSegment = token.split('.')[1];
      final padded = payloadSegment + '=' * ((4 - payloadSegment.length % 4) % 4);
      final payload = jsonDecode(utf8.decode(base64Url.decode(padded)))
          as Map<String, dynamic>;

      expect(payload['exp'], isA<int>());
      expect(payload['exp'] as int, greaterThan(payload['iat'] as int));
    });
  });

  group('từ chối token không hợp lệ', () {
    test('rỗng / sai định dạng', () {
      expect(jwt.verifyAccessToken(''), isNull);
      expect(jwt.verifyAccessToken('abc'), isNull);
      expect(jwt.verifyAccessToken('a.b'), isNull);
      expect(jwt.verifyAccessToken('....'), isNull);
    });

    test('payload bị sửa đổi sau khi ký', () {
      final token = jwt.createAccessToken(
        userId: 1,
        email: 'a@b.vn',
        role: 'USER',
      );
      final parts = token.split('.');

      // Nâng quyền lên ADMIN nhưng giữ nguyên chữ ký cũ.
      final forgedPayload = _payload(role: 'ADMIN');
      final forged = '${parts[0]}.'
          '${base64Url.encode(utf8.encode(jsonEncode(forgedPayload))).replaceAll('=', '')}'
          '.${parts[2]}';

      expect(jwt.verifyAccessToken(forged), isNull);
    });

    test('ký bằng secret khác', () {
      final other = JwtService(
        AppConfig.forTesting(jwtSecret: 'another-secret-another-secret-32-chars'),
      );
      final token = other.createAccessToken(
        userId: 7,
        email: 'x@y.vn',
        role: 'ADMIN',
      );
      expect(jwt.verifyAccessToken(token), isNull);
    });

    test('alg = none (chống algorithm confusion)', () {
      final token = _forgeToken(
        {'alg': 'none', 'typ': 'JWT'},
        _payload(role: 'ADMIN'),
      );
      expect(jwt.verifyAccessToken(token), isNull);
    });

    test('issuer sai', () {
      final token = _forgeToken(
        {'alg': 'HS256', 'typ': 'JWT'},
        _payload(issuer: 'khac'),
      );
      expect(jwt.verifyAccessToken(token), isNull);
    });

    test('đã hết hạn', () {
      final token = _forgeToken(
        {'alg': 'HS256', 'typ': 'JWT'},
        _payload(expiresAtSeconds: 1700000000), // 2023-11-14
      );
      expect(jwt.verifyAccessToken(token), isNull);
    });

    test('thiếu exp', () {
      final payload = _payload()..remove('exp');
      final token = _forgeToken({'alg': 'HS256', 'typ': 'JWT'}, payload);
      expect(jwt.verifyAccessToken(token), isNull);
    });

    test('sub không phải số', () {
      final payload = _payload()..['sub'] = 'khong-phai-so';
      final token = _forgeToken({'alg': 'HS256', 'typ': 'JWT'}, payload);
      expect(jwt.verifyAccessToken(token), isNull);
    });
  });

  group('refresh token', () {
    test('là chuỗi ngẫu nhiên, khác nhau mỗi lần', () {
      expect(jwt.generateRefreshToken(), isNot(equals(jwt.generateRefreshToken())));
      expect(jwt.generateRefreshToken().length, greaterThan(40));
    });

    test('hạn dùng nằm trong tương lai', () {
      expect(jwt.refreshTokenExpiry().isAfter(DateTime.now().toUtc()), isTrue);
    });
  });
}
