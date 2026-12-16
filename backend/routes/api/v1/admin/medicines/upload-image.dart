import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/upload.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/admin/medicines/upload-image — upload ảnh sản phẩm thuốc.
///
/// Yêu cầu quyền ADMIN/PHARMACIST, nhận `multipart/form-data` với field `image`
/// (.jpg, .jpeg, .png, .webp), lưu vào `assets/medicines/` và trả về
/// `image_url: "/files/medicines/<file_name>"`.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return methodNotAllowed();
  }

  final app = context.app;
  await context.requireAdmin();

  final contentType = context.request.headers['content-type'] ?? '';
  if (!contentType.toLowerCase().contains('multipart/form-data')) {
    throw AppException.badRequest(
      'Yêu cầu phải là multipart/form-data',
      code: 'INVALID_CONTENT_TYPE',
    );
  }

  final form = await context.request.formData();
  final imagePart = form.files['image'];
  if (imagePart == null) {
    throw AppException.badRequest(
      'Thiếu trường "image" trong form',
      code: 'MISSING_IMAGE',
    );
  }

  final bytes = await imagePart.readAsBytes();
  final uploaded = await saveMedicineImage(
    bytes: bytes,
    filename: _resolveUploadFilename(imagePart),
    uploadDir: 'assets/medicines',
    maxBytes: app.config.maxUploadBytes,
    publicBaseUrl: app.config.publicBaseUrl,
  );

  return jsonResponse(
    {
      'success': true,
      'data': {
        'image_url': uploaded.relativePath,
        'size': uploaded.size,
      },
      'image_url': uploaded.relativePath,
    },
    statusCode: HttpStatus.created,
  );
}

String _resolveUploadFilename(UploadedFile part) {
  final rawName = part.name.trim();
  if (rawName.contains('.')) return rawName;
  final ext = switch (part.contentType.mimeType.toLowerCase()) {
    'image/jpeg' || 'image/jpg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => '',
  };
  if (ext.isEmpty) return rawName;
  return rawName.isEmpty ? 'medicine.$ext' : '$rawName.$ext';
}
