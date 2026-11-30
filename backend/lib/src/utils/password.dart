/// Hash & kiểm tra mật khẩu (mục 52 – security cơ bản).
///
/// Dùng PBKDF2-HMAC-SHA256 với salt ngẫu nhiên cho mỗi user.
/// Định dạng lưu trong DB: `pbkdf2_sha256$<iterations>$<saltHex>$<hashHex>`
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const int _defaultIterations = 210000;
const int _keyLength = 32;
const int _saltLength = 16;

final Random _random = Random.secure();

/// Tạo hash mật khẩu mới.
String hashPassword(
  String password, {
  int iterations = _defaultIterations,
  Uint8List? salt,
}) {
  final saltBytes = salt ?? _randomBytes(_saltLength);
  final derived = _pbkdf2(
    utf8.encode(password),
    saltBytes,
    iterations,
    _keyLength,
  );
  return 'pbkdf2_sha256\$$iterations\$${_toHex(saltBytes)}\$${_toHex(derived)}';
}

/// Kiểm tra mật khẩu có khớp với hash đã lưu không.
///
/// So sánh bằng thời gian cố định để tránh rò rỉ thông tin qua timing.
bool verifyPassword(String password, String stored) {
  final parts = stored.split(r'$');
  if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;

  final iterations = int.tryParse(parts[1]);
  if (iterations == null || iterations <= 0) return false;

  final salt = _fromHex(parts[2]);
  final expected = _fromHex(parts[3]);
  if (salt == null || expected == null) return false;

  final actual = _pbkdf2(utf8.encode(password), salt, iterations, expected.length);
  return _constantTimeEquals(actual, expected);
}

/// Hash token (dùng cho refresh token trong DB, không lưu token dạng rõ).
String hashToken(String token) => sha256.convert(utf8.encode(token)).toString();

// ---------------------------------------------------------------------------
// Nội bộ
// ---------------------------------------------------------------------------

Uint8List _randomBytes(int length) {
  final bytes = Uint8List(length);
  for (var i = 0; i < length; i++) {
    bytes[i] = _random.nextInt(256);
  }
  return bytes;
}

/// PBKDF2-HMAC-SHA256 theo RFC 2898.
Uint8List _pbkdf2(
  Uint8List password,
  Uint8List salt,
  int iterations,
  int keyLength,
) {
  final hmac = Hmac(sha256, password);
  final blockCount = (keyLength / 32).ceil();
  final output = Uint8List(blockCount * 32);

  for (var block = 1; block <= blockCount; block++) {
    // U1 = PRF(password, salt || INT_32_BE(block))
    final u1Input = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..buffer.asByteData().setUint32(salt.length, block);
    var u = Uint8List.fromList(hmac.convert(u1Input).bytes);
    final acc = Uint8List.fromList(u);

    for (var i = 1; i < iterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var j = 0; j < acc.length; j++) {
        acc[j] ^= u[j];
      }
    }
    output.setRange((block - 1) * 32, block * 32, acc);
  }

  return Uint8List.sublistView(output, 0, keyLength);
}

bool _constantTimeEquals(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

String _toHex(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List? _fromHex(String hex) {
  if (hex.length.isOdd) return null;
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    if (byte == null) return null;
    out[i] = byte;
  }
  return out;
}
