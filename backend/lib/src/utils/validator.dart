/// Validation input (mục 52).
library;

import 'package:dart_frog/dart_frog.dart';

import 'response.dart';

class Validator {
  /// Đọc JSON body, trả về Map rỗng nếu body rỗng.
  static Future<Map<String, dynamic>> jsonBody(RequestContext context) async {
    final raw = await context.request.json();
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  static String requireString(
    Map<String, dynamic> body,
    String field, {
    int min = 1,
    int max = 255,
    bool trim = true,
  }) {
    final value = body[field];
    if (value == null) {
      throw AppException.badRequest('Thiếu trường "$field"');
    }
    if (value is! String) {
      throw AppException.badRequest('Trường "$field" phải là chuỗi');
    }
    final result = trim ? value.trim() : value;
    if (result.isEmpty) {
      throw AppException.badRequest('Trường "$field" không được để trống');
    }
    if (result.length < min) {
      throw AppException.badRequest(
        'Trường "$field" phải có ít nhất $min ký tự',
      );
    }
    if (result.length > max) {
      throw AppException.badRequest('Trường "$field" tối đa $max ký tự');
    }
    return result;
  }

  static String? optionalString(
    Map<String, dynamic> body,
    String field, {
    int max = 5000,
  }) {
    final value = body[field];
    if (value == null) return null;
    if (value is! String) {
      throw AppException.badRequest('Trường "$field" phải là chuỗi');
    }
    final result = value.trim();
    if (result.isEmpty) return null;
    if (result.length > max) {
      throw AppException.badRequest('Trường "$field" tối đa $max ký tự');
    }
    return result;
  }

  /// Kiểm tra số điện thoại tuỳ chọn (8-20 ký tự, cho phép số, +, -, khoảng trắng, ngoặc).
  static String? optionalPhone(Map<String, dynamic> body, String field) {
    final phone = optionalString(body, field, max: 32);
    if (phone == null) return null;
    if (!RegExp(r'^[0-9+\-\s()]{8,20}$').hasMatch(phone)) {
      throw AppException.badRequest(
        'Số điện thoại không hợp lệ',
        code: 'INVALID_PHONE',
      );
    }
    return phone;
  }

  static int requireInt(
    Map<String, dynamic> body,
    String field, {
    int min = 1,
    int? max,
  }) {
    final value = body[field];
    if (value == null) {
      throw AppException.badRequest('Thiếu trường "$field"');
    }
    final parsed = value is int
        ? value
        : (value is num
            ? value.toInt()
            : (value is String ? int.tryParse(value) : null));
    if (parsed == null) {
      throw AppException.badRequest('Trường "$field" phải là số nguyên');
    }
    if (parsed < min) {
      throw AppException.badRequest('Trường "$field" phải >= $min');
    }
    if (max != null && parsed > max) {
      throw AppException.badRequest('Trường "$field" phải <= $max');
    }
    return parsed;
  }

  static int? optionalInt(
    Map<String, dynamic> body,
    String field, {
    int? min,
    int? max,
  }) {
    if (body[field] == null) return null;
    return requireInt(body, field, min: min ?? 0, max: max);
  }

  static double requireDouble(
    Map<String, dynamic> body,
    String field, {
    double min = 0,
  }) {
    final value = body[field];
    if (value == null) {
      throw AppException.badRequest('Thiếu trường "$field"');
    }
    final parsed = value is num
        ? value.toDouble()
        : double.tryParse(value.toString());
    if (parsed == null) {
      throw AppException.badRequest('Trường "$field" phải là số');
    }
    if (parsed < min) {
      throw AppException.badRequest('Trường "$field" phải >= $min');
    }
    return parsed;
  }

  static double? optionalDouble(Map<String, dynamic> body, String field) {
    if (body[field] == null) return null;
    return requireDouble(body, field);
  }

  /// Email đơn giản, đủ dùng cho MVP.
  static String requireEmail(Map<String, dynamic> body, String field) {
    final email = requireString(body, field, max: 160).toLowerCase();
    final regex = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
    if (!regex.hasMatch(email)) {
      throw AppException.badRequest('Email không hợp lệ', code: 'INVALID_EMAIL');
    }
    return email;
  }

  /// Mật khẩu tối thiểu 8 ký tự.
  static String requirePassword(Map<String, dynamic> body, String field) {
    final password = requireString(body, field, max: 128, trim: false);
    if (password.length < 8) {
      throw AppException.badRequest(
        'Mật khẩu phải có ít nhất 8 ký tự',
        code: 'WEAK_PASSWORD',
      );
    }
    return password;
  }

  /// Đọc path param dạng số, 404 nếu không hợp lệ.
  static int idParam(RequestContext context, String name) {
    final value = context.request.uri.queryParameters[name];
    if (value == null) {
      throw AppException.badRequest('Thiếu tham số $name');
    }
    final id = int.tryParse(value);
    if (id == null || id <= 0) {
      throw AppException.badRequest('Tham số $name không hợp lệ');
    }
    return id;
  }

  /// Trang hiện tại (mặc định 1).
  static int pageParam(RequestContext context, {int fallback = 1}) {
    final value = context.request.uri.queryParameters['page'];
    if (value == null) return fallback;
    final page = int.tryParse(value);
    if (page == null || page < 1) {
      throw AppException.badRequest('Tham số page không hợp lệ');
    }
    return page;
  }

  static int limitParam(
    RequestContext context, {
    int fallback = 20,
    int max = 100,
  }) {
    final value = context.request.uri.queryParameters['limit'];
    if (value == null) return fallback;
    final limit = int.tryParse(value);
    if (limit == null || limit < 1) {
      throw AppException.badRequest('Tham số limit không hợp lệ');
    }
    return limit > max ? max : limit;
  }
}
