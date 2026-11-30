import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/auth/logout — thu hồi refresh token (mục 30).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  // Bắt buộc đăng nhập: token phải còn hiệu lực mới logout được.
  await context.requireAuth();

  final body = await _safeJson(context);
  await app.authService.logout(body['refresh_token'] as String?);

  return okResponse({'message': 'Đăng xuất thành công'});
}

Future<Map<String, dynamic>> _safeJson(RequestContext context) async {
  try {
    final raw = await context.request.json();
    if (raw is Map) return Map<String, dynamic>.from(raw);
  } catch (_) {
    // Body rỗng hoặc sai định dạng -> coi như không có refresh token.
  }
  return <String, dynamic>{};
}
