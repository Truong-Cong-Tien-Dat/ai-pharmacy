import 'package:backend/src/utils/medicine_routes.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET  /api/v1/admin/medicines — danh sách thuốc cho quản trị.
/// POST /api/v1/admin/medicines — tạo thuốc (admin).
Future<Response> onRequest(RequestContext context) =>
    handleMedicinesCollection(context, requireAdminOnGet: true);
