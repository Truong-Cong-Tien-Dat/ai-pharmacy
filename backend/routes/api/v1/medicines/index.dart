import 'package:backend/src/utils/medicine_routes.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET  /api/v1/medicines — danh sách + search + filter (mục 31).
/// POST /api/v1/medicines — tạo thuốc (admin, mục 57).
Future<Response> onRequest(RequestContext context) =>
    handleMedicinesCollection(context);
