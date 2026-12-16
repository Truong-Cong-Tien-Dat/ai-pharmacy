import 'package:backend/src/middleware/context.dart';
import 'package:backend/src/utils/response.dart';
import 'package:backend/src/utils/validator.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET   /api/v1/auth/me — thông tin người dùng hiện tại.
/// PATCH /api/v1/auth/me — cập nhật hồ sơ liên hệ mặc định (full_name, phone, address).
Future<Response> onRequest(RequestContext context) async {
  final app = context.app;
  final claims = await context.requireAuth();

  switch (context.request.method) {
    case HttpMethod.get:
      final user = await app.authService.findProfile(claims.userId);
      return okResponse(user.toJson());

    case HttpMethod.patch:
      final body = await Validator.jsonBody(context);
      final hasName = body.containsKey('full_name');
      final hasPhone = body.containsKey('phone');
      final hasAddress = body.containsKey('address');
      if (!hasName && !hasPhone && !hasAddress) {
        throw AppException.badRequest('Không có thông tin nào để cập nhật');
      }

      final fullName = hasName
          ? Validator.requireString(body, 'full_name', min: 2, max: 120)
          : null;
      final phone = hasPhone ? Validator.optionalPhone(body, 'phone') : null;
      final clearPhone = hasPhone && phone == null;
      final address = hasAddress
          ? Validator.optionalString(body, 'address', max: 500)
          : null;
      final clearAddress = hasAddress && address == null;

      final updated = await app.authService.updateProfile(
        claims.userId,
        fullName: fullName,
        phone: phone,
        clearPhone: clearPhone,
        address: address,
        clearAddress: clearAddress,
      );
      return okResponse(updated.toJson());

    default:
      return methodNotAllowed();
  }
}
