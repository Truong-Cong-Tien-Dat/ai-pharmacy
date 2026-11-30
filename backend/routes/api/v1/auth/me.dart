import 'package:backend/src/middleware/context.dart';

import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/auth/me — thông tin người dùng hiện tại (mục 30, mục 6.7).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return methodNotAllowed();
  }

  final app = context.app;
  final claims = await context.requireAuth();

  final user = await app.authService.findProfile(claims.userId);
  return okResponse(user.toJson());
}
