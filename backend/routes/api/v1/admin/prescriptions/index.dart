import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/admin/prescriptions — admin xem kết quả & lỗi scan (mục 57).
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final status = context.request.uri.queryParameters['status']?.trim();
  final limit = Validator.limitParam(context, fallback: 50, max: 200);

  final prescriptions = await app.prescriptionService.listAll(
    status: (status == null || status.isEmpty) ? null : status,
    limit: limit,
  );

  return okResponse(prescriptions.map((e) => e.toJson()).toList());
}
