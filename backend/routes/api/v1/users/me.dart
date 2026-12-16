import 'package:dart_frog/dart_frog.dart';

import '../auth/me.dart' as auth_me;

/// GET / PATCH /api/v1/users/me — alias đồng bộ với /api/v1/auth/me.
Future<Response> onRequest(RequestContext context) =>
    auth_me.onRequest(context);
