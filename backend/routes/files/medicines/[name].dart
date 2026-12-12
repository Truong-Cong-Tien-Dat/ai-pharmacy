import 'dart:io';

import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:path/path.dart' as path;

/// GET /files/medicines/{name} — phục vụ ảnh minh họa sản phẩm thuốc (công khai).
Future<Response> onRequest(RequestContext context, String name) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed();
  if (name.isEmpty ||
      name.contains('..') ||
      !RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(name)) {
    throw AppException.badRequest('Tên file ảnh không hợp lệ');
  }
  final root = path.normalize(path.absolute('assets/medicines'));
  final imagePath = path.normalize(path.join(root, name));
  if (!path.isWithin(root, imagePath)) {
    throw AppException.forbidden('Đường dẫn ảnh không hợp lệ');
  }
  final file = File(imagePath);
  if (!await file.exists()) {
    throw AppException.notFound('Không tìm thấy ảnh sản phẩm');
  }
  final mime = switch (path.extension(imagePath).toLowerCase()) {
    '.png' => 'image/png',
    '.jpg' || '.jpeg' => 'image/jpeg',
    '.webp' => 'image/webp',
    '.svg' => 'image/svg+xml',
    _ => 'application/octet-stream',
  };
  return Response.bytes(
    body: await file.readAsBytes(),
    headers: {
      'content-type': mime,
      'cache-control': 'public, max-age=86400',
    },
  );
}
