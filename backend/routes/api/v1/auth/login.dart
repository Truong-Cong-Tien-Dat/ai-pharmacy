import 'package:backend/src/middleware/context.dart';

import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/auth/login — đăng nhập (mục 30).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final body = await Validator.jsonBody(context);

  final email = Validator.requireEmail(body, 'email');
  final password = Validator.requireString(body, 'password', trim: false);

  final result = await app.authService.login(email: email, password: password);

  return jsonResponse({
    'user': result.user.toJson(),
    'access_token': result.tokens.accessToken,
    'refresh_token': result.tokens.refreshToken,
    'token_type': 'Bearer',
    'expires_in': result.tokens.expiresIn,
  });
}
