import 'package:backend/src/utils/medicine_routes.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/medicines/{id} — chi tiết thuốc (mục 6.3).
/// PUT    /api/v1/medicines/{id} — cập nhật (admin).
/// PATCH  /api/v1/medicines/{id} — cập nhật (admin).
/// DELETE /api/v1/medicines/{id} — xoá (admin).
Future<Response> onRequest(RequestContext context, String id) =>
    handleMedicineItem(context, id);
