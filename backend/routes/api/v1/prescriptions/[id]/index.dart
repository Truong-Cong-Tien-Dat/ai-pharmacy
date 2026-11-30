import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET    /api/v1/prescriptions/{id} — kết quả scan + matching (mục 12)
/// DELETE /api/v1/prescriptions/{id} — xoá đơn thuốc của tôi
Future<Response> onRequest(RequestContext context, String id) async {
  final app = context.app;
  final claims = await context.requireAuth();

  final prescriptionId = int.tryParse(id);
  if (prescriptionId == null || prescriptionId <= 0) {
    throw AppException.badRequest('Id đơn thuốc không hợp lệ');
  }

  switch (context.request.method) {
    case HttpMethod.get:
      final detail = await app.prescriptionService.findById(
        prescriptionId,
        userId: claims.userId,
      );
      if (detail == null) {
        throw AppException.notFound('Không tìm thấy đơn thuốc');
      }
      return okResponse(detail.toJson());

    case HttpMethod.delete:
      throw AppException.conflict(
        'Chưa thể xoá đơn thuốc khi chưa có chính sách lưu trữ và bảo toàn lịch sử',
        code: 'PRESCRIPTION_RETENTION_POLICY_REQUIRED',
      );

    default:
      return methodNotAllowed();
  }
}
