import 'package:backend/src/utils/medicine_routes.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/admin/medicines/{id}
/// PUT    /api/v1/admin/medicines/{id}
/// PATCH  /api/v1/admin/medicines/{id}
/// DELETE /api/v1/admin/medicines/{id}
Future<Response> onRequest(RequestContext context, String id) =>
    handleMedicineItem(context, id, requireAdminOnGet: true);
