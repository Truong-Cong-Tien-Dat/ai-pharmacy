import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:path/path.dart' as path;

/// GET /api/v1/prescriptions/{id}/image — private source image.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed();
  final claims = await context.requireAuth();
  final role = UserRole.fromValue(claims.role);
  final prescriptionId = int.tryParse(id);
  if (prescriptionId == null || prescriptionId <= 0) {
    throw AppException.badRequest('Id đơn thuốc không hợp lệ');
  }
  if (role == UserRole.admin) {
    throw AppException.forbidden('Không có quyền xem ảnh đơn thuốc');
  }
  final detail = await context.app.prescriptionService.findById(
    prescriptionId,
    userId: role == UserRole.pharmacist ? null : claims.userId,
  );
  if (detail == null || detail.imageUrl == null) {
    throw AppException.notFound('Không tìm thấy ảnh đơn thuốc');
  }
  final root = path.normalize(path.absolute(context.app.config.uploadDir));
  final imagePath = path.normalize(path.absolute(detail.imageUrl!));
  if (!path.isWithin(root, imagePath)) {
    throw AppException.forbidden('Đường dẫn ảnh không hợp lệ');
  }
  final file = File(imagePath);
  if (!await file.exists()) {
    throw AppException.notFound('Không tìm thấy ảnh đơn thuốc');
  }
  final mime = switch (path.extension(imagePath).toLowerCase()) {
    '.jpg' || '.jpeg' => 'image/jpeg',
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.bmp' => 'image/bmp',
    _ => 'application/octet-stream',
  };
  return Response.bytes(
    body: await file.readAsBytes(),
    headers: {'content-type': mime, 'cache-control': 'private, no-store'},
  );
}
