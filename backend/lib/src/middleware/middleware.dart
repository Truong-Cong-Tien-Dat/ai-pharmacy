import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:logging/logging.dart';

final Logger _logger = Logger('ai_pharmacy');

/// Khởi tạo AppContext một lần rồi cấp cho mọi request.
///
/// Middleware này áp dụng cho toàn bộ route, bao gồm cả các route con.
Handler middleware(Handler handler) {
  // AppContext (và theo đó là connection MySQL) phải được tạo MỘT LẦN cho
  // cả vòng đời server.
  //
  // Nếu tạo trong callback của `provider` thì nó chạy lại mỗi request, mỗi
  // lần một connection MySQL mới và connection cũ không bao giờ được đóng.
  // Sau khoảng trăm request là hết `max_connections`, các connection cũ bị
  // MySQL ngắt và các request sau rơi vào lỗi "Got packets out of order".
  final appContext = AppContext.create(AppConfig.instance);

  return handler
      // `errorHandler` phải nằm trong `_cors` để mọi exception từ route (401,
      // 403, 404, 409, 500...) được chuyển thành JSON Response trước rồi mới
      // đi qua `_cors` gắn header CORS cho trình duyệt (Flutter Web).
      .use(errorHandler)
      .use(_cors)
      .use(requestLogger(logger: _logRequest))
      .use(provider<AppContext>((_) => appContext));
}

Handler _cors(Handler handler) => (context) async {
  final origin = context.request.headers['origin'];
  final configured = Platform.environment['CORS_ALLOWED_ORIGINS'];
  final allowed =
      (configured == null || configured.isEmpty
              ? 'http://127.0.0.1:8765,http://localhost:8765'
              : configured)
          .split(',')
          .map((value) => value.trim())
          .contains(origin);
  if (origin == null || !allowed) return handler(context);
  const headers = {
    'access-control-allow-methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'access-control-allow-headers': 'Content-Type, Authorization',
    'access-control-max-age': '600',
    'vary': 'Origin',
  };
  if (context.request.method == HttpMethod.options) {
    return Response(
      statusCode: 204,
      headers: {
        ...headers,
        'access-control-allow-origin': origin,
      },
    );
  }
  final response = await handler(context);
  return response.copyWith(
    headers: {
      ...response.headers,
      ...headers,
      'access-control-allow-origin': origin,
    },
  );
};

void _logRequest(String message, bool isError) {
  if (isError) {
    _logger.severe(message);
  } else {
    _logger.info(message);
  }
}

/// Cấu hình log một lần khi khởi động.
///
/// Không cấu hình thì `Logger` mặc định không in gì, khiến lỗi 500 im lặng
/// và rất khó chẩn đoán trên server thật.
void setupLogging() {
  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((record) {
    final line =
        '${record.time.toIso8601String()} '
        '[${record.level.name}] ${record.loggerName}: ${record.message}';
    if (record.error != null) {
      stderr.writeln('$line\n${record.error}\n${record.stackTrace}');
    } else {
      stderr.writeln(line);
    }
  });
}
