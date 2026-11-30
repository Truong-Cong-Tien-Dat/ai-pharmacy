import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET /api/v1/pharmacist/prescriptions — review queue.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed();
  await context.requirePharmacist();
  final app = context.app;
  final rows = await app.db.query(
    "SELECT id FROM prescriptions WHERE status = 'CONFIRMED' "
    "AND review_status IN ('PENDING_REVIEW','NEEDS_CLARIFICATION') "
    'ORDER BY created_at ASC LIMIT 100',
  );
  final details = <Map<String, dynamic>>[];
  for (final row in rows.rowMaps) {
    final detail = await app.prescriptionService.findById(row['id'] as int);
    if (detail != null) details.add(detail.toJson());
  }
  return okResponse(details);
}
