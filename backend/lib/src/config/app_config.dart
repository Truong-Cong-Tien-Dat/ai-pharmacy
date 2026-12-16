/// Cấu hình ứng dụng, đọc từ biến môi trường (mục 58 Phase 1).
///
/// Mọi giá trị nhạy cảm đều lấy từ ENV, không hardcode trong code.
library;

import 'dart:io';

import 'package:dotenv/dotenv.dart';
import 'package:meta/meta.dart';

class AppConfig {
  /// Cấu hình tối thiểu chỉ dùng cho unit test: không cần .env, không cần DB.
  @visibleForTesting
  factory AppConfig.forTesting({
    String jwtSecret = 'test-secret-test-secret-at-least-32-chars',
    String publicBaseUrl = 'http://localhost:8080',
    int port = 8080,
  }) {
    return AppConfig._(
      mysqlHost: '127.0.0.1',
      mysqlPort: 3306,
      mysqlUser: 'root',
      mysqlPassword: '',
      mysqlDatabase: 'ai_pharmacy_test',
      jwtSecret: jwtSecret,
      jwtIssuer: 'ai-pharmacy-test',
      accessTokenTtl: const Duration(minutes: 5),
      refreshTokenTtl: const Duration(days: 1),
      aiServiceUrl: 'http://127.0.0.1:8000',
      aiTimeout: const Duration(seconds: 5),
      uploadDir: 'storage/test',
      publicBaseUrl: publicBaseUrl,
      maxUploadBytes: 8 * 1024 * 1024,
      port: port,
    );
  }
  AppConfig._({
    required this.mysqlHost,
    required this.mysqlPort,
    required this.mysqlUser,
    required this.mysqlPassword,
    required this.mysqlDatabase,
    required this.jwtSecret,
    required this.jwtIssuer,
    required this.accessTokenTtl,
    required this.refreshTokenTtl,
    required this.aiServiceUrl,
    required this.aiTimeout,
    required this.uploadDir,
    required this.publicBaseUrl,
    required this.maxUploadBytes,
    required this.port,
  });

  final String mysqlHost;
  final int mysqlPort;
  final String mysqlUser;
  final String mysqlPassword;
  final String mysqlDatabase;

  final String jwtSecret;
  final String jwtIssuer;
  final Duration accessTokenTtl;
  final Duration refreshTokenTtl;

  /// Base URL của AI Microservice (Python FastAPI). AI luôn nằm sau backend,
  /// frontend không gọi trực tiếp (mục 52).
  final String aiServiceUrl;
  final Duration aiTimeout;

  /// Nơi lưu ảnh đơn thuốc đã upload.
  final String uploadDir;

  /// Base URL public để trả về cho client (ảnh, v.v).
  final String publicBaseUrl;

  /// Giới hạn kích thước upload (mục 52).
  final int maxUploadBytes;

  final int port;

  /// Instance dùng chung, khởi tạo lười (lazy) để middleware có thể lấy
  /// đồng bộ khi xử lý request đầu tiên.
  static AppConfig? _instance;

  static AppConfig get instance => _instance ??= loadSync();

  /// Nạp cấu hình. Đồng bộ vì middleware cần giá trị ngay khi khởi tạo.
  static AppConfig loadSync() {
    // File .env là tuỳ chọn; biến môi trường của hệ điều hành luôn được
    // đọc và ghi đè lên giá trị trong .env.
    final env = DotEnv(includePlatformEnvironment: true, quiet: true)..load();

    // DotEnv.load can overwrite keys already present in the process. Explicit
    // environment overrides must win, especially when selecting a test DB.
    String read(String key, String fallback) =>
        Platform.environment[key] ?? env[key] ?? fallback;

    final maxUploadMb = int.tryParse(read('MAX_UPLOAD_MB', '8')) ?? 8;
    final port = int.tryParse(read('PORT', '8080')) ?? 8080;

    return AppConfig._(
      mysqlHost: read('MYSQL_HOST', '127.0.0.1'),
      mysqlPort: int.tryParse(read('MYSQL_PORT', '3306')) ?? 3306,
      mysqlUser: read('MYSQL_USER', 'root'),
      mysqlPassword: read('MYSQL_PASSWORD', ''),
      mysqlDatabase: read('MYSQL_DATABASE', 'ai_pharmacy'),
      jwtSecret: read('JWT_SECRET', ''),
      jwtIssuer: read('JWT_ISSUER', 'ai-pharmacy'),
      accessTokenTtl: Duration(
        seconds: int.tryParse(read('ACCESS_TOKEN_TTL_SECONDS', '3600')) ?? 3600,
      ),
      refreshTokenTtl: Duration(
        days: int.tryParse(read('REFRESH_TOKEN_TTL_DAYS', '7')) ?? 7,
      ),
      aiServiceUrl: read('AI_SERVICE_URL', 'http://127.0.0.1:8000'),
      aiTimeout: Duration(
        seconds: int.tryParse(read('AI_TIMEOUT_SECONDS', '60')) ?? 60,
      ),
      uploadDir: read('UPLOAD_DIR', 'storage/prescriptions'),
      publicBaseUrl: read('PUBLIC_BASE_URL', 'http://localhost:8080'),
      maxUploadBytes: maxUploadMb * 1024 * 1024,
      port: port,
    );
  }

  /// Báo lỗi sớm lúc khởi động thay vì chạy với secret yếu.
  void validate() {
    final problems = <String>[];
    if (jwtSecret.isEmpty) {
      problems.add('JWT_SECRET chưa được đặt');
    } else if (jwtSecret.length < 32 && !jwtSecret.contains('dev-secret')) {
      problems.add('JWT_SECRET quá ngắn (cần >= 32 ký tự)');
    }
    if (problems.isNotEmpty) {
      throw StateError('Cấu hình không hợp lệ: ${problems.join('; ')}');
    }
  }
}
