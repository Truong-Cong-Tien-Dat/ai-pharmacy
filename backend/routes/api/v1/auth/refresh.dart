import 'package:backend/src/middleware/context.dart';

import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/auth/refresh — lấy access token mới từ refresh token.
///
/// Không nằm trong tài liệu nhưng cần thiết để access token hết hạn
/// (1h) mà user không bị đẩy ra khỏi ứng dụng.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final body = await Validator.jsonBody(context);
  final refreshToken = Validator.requireString(body, 'refresh_token');

  final tokens = await app.authService.refresh(refreshToken);

  return jsonResponse({
    'access_token': tokens.accessToken,
    'refresh_token': tokens.refreshToken,
    'token_type': 'Bearer',
    'expires_in': tokens.expiresIn,
  });
}
