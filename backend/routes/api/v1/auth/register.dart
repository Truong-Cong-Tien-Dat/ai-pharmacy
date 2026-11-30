import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/auth/register — đăng ký tài khoản (mục 30).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  final body = await Validator.jsonBody(context);

  final fullName = Validator.requireString(body, 'full_name', min: 2, max: 120);
  final email = Validator.requireEmail(body, 'email');
  final password = Validator.requirePassword(body, 'password');
  final phone = Validator.optionalString(body, 'phone', max: 32);
  final address = Validator.optionalString(body, 'address');

  final result = await app.authService.register(
    fullName: fullName,
    email: email,
    password: password,
    phone: phone,
    address: address,
  );

  return jsonResponse(
    {
      'user': result.user.toJson(),
      'access_token': result.tokens.accessToken,
      'refresh_token': result.tokens.refreshToken,
      'token_type': 'Bearer',
      'expires_in': result.tokens.expiresIn,
    },
    statusCode: HttpStatus.created,
  );
}
