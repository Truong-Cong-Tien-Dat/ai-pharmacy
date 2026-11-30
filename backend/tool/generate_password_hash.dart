/// Sinh hash mật khẩu thật cho tài khoản seed.
///
/// Chạy:  dart run tool/generate_password_hash.dart [mật khẩu]
///
/// File seed.sql chứa placeholder, vì không thể hardcode hash PBKDF2
/// cố định mà vẫn dùng được — mỗi hash gắn với một salt ngẫu nhiên.
/// Script này tạo file db/seed_passwords.sql mà setup.sh nạp sau.
library;

import 'dart:io';

import 'package:backend/src/utils/password.dart';

/// Tài khoản seed — khớp với db/seed.sql.
const Map<String, String> accounts = {
  'admin@aipharmacy.vn': 'Password123',
  'pharmacist@aipharmacy.vn': 'Password123',
  'user@aipharmacy.vn': 'Password123',
};

void main(List<String> args) {
  final password = args.isNotEmpty ? args.first : 'Password123';

  if (password.length < 8) {
    stderr.writeln('Mật khẩu phải có ít nhất 8 ký tự');
    exit(1);
  }

  final buffer = StringBuffer()
    ..writeln('-- Sinh tự động bởi tool/generate_password_hash.dart')
    ..writeln('-- ĐỔI MẬT KHẨU NÀY TRƯỚC KHI ĐƯA LÊN PRODUCTION.')
    ..writeln('USE ai_pharmacy;')
    ..writeln();

  // Cùng một mật khẩu nhưng mỗi user một salt khác nhau (an toàn hơn).
  accounts.forEach((email, _) {
    buffer.writeln(
      'UPDATE users SET password_hash = ${_sql(hashPassword(password))} '
      'WHERE email = ${_sql(email)};',
    );
  });

  // Đường dẫn tương đối từ thư mục script (tool/) để chạy được từ bất kỳ
  // thư mục làm việc nào, không phụ thuộc đang `cd` ở đâu.
  final scriptDir = File.fromUri(Platform.script).parent;
  final dbDir = Directory('${scriptDir.parent.parent.path}/db');
  final output = File('${dbDir.path}/seed_passwords.sql');
  output.writeAsStringSync(buffer.toString());

  stdout
    ..writeln('Đã tạo ${output.path}')
    ..writeln()
    ..writeln('Tài khoản (mật khẩu: $password):');
  for (final email in accounts.keys) {
    stdout.writeln('  - $email');
  }
}

/// Bọc chuỗi trong dấu nháy đơn và escape cho MySQL.
String _sql(String value) => "'${value.replaceAll("'", "''")}'";
