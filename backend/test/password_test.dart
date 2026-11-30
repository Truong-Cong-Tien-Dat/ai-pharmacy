import 'package:backend/src/utils/password.dart';
import 'package:test/test.dart';

void main() {
  group('hashPassword / verifyPassword', () {
    test('mật khẩu đúng được xác thực', () {
      final hash = hashPassword('Password123');
      expect(verifyPassword('Password123', hash), isTrue);
    });

    test('mật khẩu sai bị từ chối', () {
      final hash = hashPassword('Password123');
      expect(verifyPassword('Password1234', hash), isFalse);
    });

    test('mỗi lần hash cho ra kết quả khác nhau (salt ngẫu nhiên)', () {
      final a = hashPassword('Password123');
      final b = hashPassword('Password123');
      expect(a, isNot(equals(b)));
      expect(verifyPassword('Password123', a), isTrue);
      expect(verifyPassword('Password123', b), isTrue);
    });

    test('định dạng hash lưu trong DB đúng 4 phần', () {
      final parts = hashPassword('Password123').split(r'$');
      expect(parts.length, 4);
      expect(parts[0], 'pbkdf2_sha256');
      expect(int.tryParse(parts[1]), isNotNull);
    });

    test('hash hỏng / sai định dạng bị từ chối thay vì ném lỗi', () {
      expect(verifyPassword('x', ''), isFalse);
      expect(verifyPassword('x', 'abc'), isFalse);
      expect(verifyPassword('x', r'pbkdf2_sha256$abc$aa$bb'), isFalse);
      expect(verifyPassword('x', r'bcrypt$10$aa$bb'), isFalse);
    });
  });

  group('hashToken', () {
    test('cùng token cho cùng hash, khác token cho khác hash', () {
      expect(hashToken('abc'), hashToken('abc'));
      expect(hashToken('abc'), isNot(equals(hashToken('abd'))));
    });
  });
}
