import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /health — kiểm tra backend + DB + AI Service.
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;

  var databaseOk = false;
  String? databaseError;
  String? databaseName;
  try {
    final result = await app.db.query('SELECT DATABASE() AS database_name');
    databaseName = result.first['database_name'] as String?;
    databaseOk = true;
  } catch (e) {
    databaseError = e.toString();
  }

  // AI Service có thể tạm thời không chạy — không làm hỏng health check.
  final aiOk = await app.aiClient.isHealthy();

  final healthy = databaseOk;
  return jsonResponse(
    {
      'success': healthy,
      'data': {
        'status': healthy ? 'ok' : 'degraded',
        'service': 'ai-pharmacy-backend',
        'version': '1.0.0',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'dependencies': {
          'mysql': {
            'status': databaseOk ? 'up' : 'down',
            'database': databaseName,
            'error': databaseError,
          },
          'ai_service': {
            'status': aiOk ? 'up' : 'down',
            'url': app.config.aiServiceUrl,
          },
        },
      },
    },
    statusCode: healthy ? HttpStatus.ok : HttpStatus.serviceUnavailable,
  );
}
