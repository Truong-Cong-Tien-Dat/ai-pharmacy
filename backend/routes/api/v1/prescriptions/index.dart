import 'dart:io';

import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/upload.dart';
import 'package:dart_frog/dart_frog.dart';

/// POST /api/v1/prescriptions — upload/chụp đơn thuốc (mục 34)
/// GET  /api/v1/prescriptions — danh sách đơn thuốc của tôi
///
/// POST nhận `multipart/form-data` với field `image`, lưu ảnh rồi chạy
/// AI scan và trả về kết quả đã khớp thuốc.
Future<Response> onRequest(RequestContext context) async {
  switch (context.request.method) {
    case HttpMethod.get:
      final app = context.app;
      final claims = await context.requireCustomer();

      final prescriptions = await app.prescriptionService.listOf(claims.userId);
      return okResponse(prescriptions.map((e) => e.toJson()).toList());

    case HttpMethod.post:
      return _upload(context);

    default:
      return methodNotAllowed();
  }
}

Future<Response> _upload(RequestContext context) async {
  final app = context.app;
  final claims = await context.requireCustomer();

  final contentType = context.request.headers['content-type'] ?? '';
  if (!contentType.toLowerCase().contains('multipart/form-data')) {
    throw AppException.badRequest(
      'Yêu cầu phải là multipart/form-data',
      code: 'INVALID_CONTENT_TYPE',
    );
  }

  // Đọc toàn bộ form, lấy đúng field `image`.
  final form = await context.request.formData();
  final imagePart = form.files['image'];

  if (imagePart == null) {
    throw AppException.badRequest(
      'Thiếu trường "image" trong form',
      code: 'MISSING_IMAGE',
    );
  }

  // Kiểm tra kích thước trước khi ghi xuống đĩa (mục 52).
  final declaredLength = imagePart.contentType;
  if (declaredLength.mimeType.isEmpty) {
    throw AppException.badRequest(
      'Tệp upload không hợp lệ',
      code: 'INVALID_FILE_TYPE',
    );
  }

  final bytes = await imagePart.readAsBytes();

  final uploaded = await savePrescriptionImage(
    bytes: bytes,
    filename: imagePart.name,
    uploadDir: app.config.uploadDir,
    maxBytes: app.config.maxUploadBytes,
    publicBaseUrl: app.config.publicBaseUrl,
  );

  final prescriptionId = await app.prescriptionService.createFromImage(
    userId: claims.userId,
    // AI service đọc file từ đường dẫn local trên server.
    imagePath: uploaded.absolutePath,
    imageUrl: uploaded.relativePath,
  );

  final detail = await app.prescriptionService.findById(
    prescriptionId,
    userId: claims.userId,
  );

  return jsonResponse(
    {
      'success': true,
      'data': {
        'prescription_id': prescriptionId,
        'status': detail?.status.value ?? 'FAILED',
        'image_url': '/api/v1/prescriptions/$prescriptionId/image',
        'image_size': uploaded.size,
        'error_message': detail?.errorMessage,
        'estimated_total': detail?.estimatedTotal ?? 0,
        'items': detail?.items.map((e) => e.toJson()).toList() ?? [],
      },
    },
    statusCode: HttpStatus.created,
  );
}
