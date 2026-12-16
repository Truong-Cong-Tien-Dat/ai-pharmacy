/// Client gọi Core Backend REST API (mục 29-38).
///
/// Ba trách nhiệm chính:
/// 1. Gắn Bearer token tự động vào mọi request cần xác thực.
/// 2. Tự động refresh token khi access token hết hạn.
/// 3. Chuyển lỗi HTTP thành [ApiException] có mã ổn định để UI xử lý.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// Lỗi từ API, mang theo mã ổn định backend trả về.
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode = 0,
    this.code = 'UNKNOWN',
    this.details,
  });

  final String message;
  final int statusCode;

  /// Mã nghiệp vụ, ví dụ `INSUFFICIENT_STOCK`, `MEDICINE_NOT_FOUND`.
  final String code;
  final Map<String, dynamic>? details;

  /// Lỗi do mạng, không phải do server từ chối.
  bool get isNetworkError => statusCode == 0;

  /// Người dùng chưa đăng nhập / token không hợp lệ.
  bool get isUnauthorized => statusCode == 401;

  bool get isNotFound => statusCode == 404;

  @override
  String toString() => message;
}

/// Lưu & quản lý token.
///
/// Tách riêng khỏi API client để tránh phụ thuộc vòng: client cần đọc token,
/// và khi token hết hạn thì cần gọi chính nó để refresh.
abstract class TokenStore {
  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> clear();
}

class ApiClient {
  ApiClient({required this._tokenStore, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final TokenStore _tokenStore;
  final http.Client _http;

  /// Chặn refresh chồng nhau khi nhiều request cùng hết hạn.
  Future<bool>? _refreshInFlight;

  // -------------------------------------------------------------------------
  // GET / POST / PUT / DELETE
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    bool authenticated = false,
  }) =>
      _send(
        'GET',
        path,
        query: query,
        authenticated: authenticated,
      );

  /// Giữ nguyên toàn bộ envelope, kể cả `meta` (thông tin phân trang).
  ///
  /// Hầu hết API chỉ cần phần `data` nên dùng [get]. Riêng các endpoint
  /// có phân trang cần đến `meta.total` để biết còn bao nhiêu trang.
  Future<Map<String, dynamic>> getRaw(
    String path, {
    Map<String, dynamic>? query,
    bool authenticated = false,
  }) async {
    final raw = await _sendRaw(
      'GET',
      path,
      query: query,
      authenticated: authenticated,
    );
    return raw;
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    bool authenticated = false,
  }) =>
      _send(
        'POST',
        path,
        body: body,
        authenticated: authenticated,
      );

  Future<Map<String, dynamic>> put(
    String path, {
    Object? body,
    bool authenticated = false,
  }) =>
      _send(
        'PUT',
        path,
        body: body,
        authenticated: authenticated,
      );

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? body,
    bool authenticated = false,
  }) =>
      _send(
        'PATCH',
        path,
        body: body,
        authenticated: authenticated,
      );

  Future<Map<String, dynamic>> delete(
    String path, {
    bool authenticated = false,
  }) =>
      _send('DELETE', path, authenticated: authenticated);

  // -------------------------------------------------------------------------
  // Upload ảnh multipart/form-data (đơn thuốc & ảnh sản phẩm)
  // -------------------------------------------------------------------------

  /// Gửi ảnh đơn thuốc lên backend dưới dạng `multipart/form-data`.
  ///
  /// Timeout dài hơn vì backend gọi AI xử lý trước khi trả kết quả.
  Future<Map<String, dynamic>> uploadPrescriptionImage({
    required Uint8List bytes,
    required String filename,
    bool authenticated = true,
  }) => uploadMultipartImage(
    path: '/prescriptions',
    fieldName: 'image',
    bytes: bytes,
    filename: filename,
    authenticated: authenticated,
    timeout: AppConfig.uploadTimeout,
  );

  /// Gửi file ảnh dưới dạng `multipart/form-data` tới một endpoint backend.
  Future<Map<String, dynamic>> uploadMultipartImage({
    required String path,
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    bool authenticated = true,
    Duration? timeout,
  }) async {
    final request = http.MultipartRequest('POST', _buildUri(path));

    final token = await _tokenStore.getAccessToken();
    if (authenticated && token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    request.files.add(
      http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
    );

    try {
      final streamed = await _http
          .send(request)
          .timeout(timeout ?? AppConfig.uploadTimeout);
      final response = await http.Response.fromStream(streamed);
      return _parseResponse(response);
    } on TimeoutException {
      throw ApiException(
        'Quá thời gian chờ tải ảnh lên máy chủ, vui lòng thử lại.',
        code: 'TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không kết nối được máy chủ. Kiểm tra kết nối mạng.',
        code: 'NETWORK_ERROR',
      );
    } on http.ClientException {
      throw ApiException(
        'Không kết nối được máy chủ. Vui lòng thử lại.',
        code: 'NETWORK_ERROR',
      );
    }
  }

  // -------------------------------------------------------------------------
  // Nội bộ
  // -------------------------------------------------------------------------

  Uri _buildUri(String path, [Map<String, dynamic>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('${AppConfig.apiBaseUrl}${AppConfig.apiPrefix}$normalized');

    if (query == null || query.isEmpty) return uri;

    // Bỏ tham số null để URL gọn.
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value != null) params[key] = value.toString();
    });
    return uri.replace(queryParameters: params);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool authenticated = false,
    bool allowRetry = true,
  }) async {
    final raw = await _sendRaw(
      method,
      path,
      body: body,
      query: query,
      authenticated: authenticated,
      allowRetry: allowRetry,
    );

    // Bóc envelope `data` cho phần lớn API.
    if (raw.containsKey('data')) {
      final data = raw['data'];
      return data is Map<String, dynamic> ? data : {'value': data};
    }
    return raw;
  }

  /// Gửi request và trả về envelope đầy đủ (giữ `success`, `data`, `meta`).
  Future<Map<String, dynamic>> _sendRaw(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool authenticated = false,
    bool allowRetry = true,
  }) async {
    final uri = _buildUri(path, query);

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json; charset=utf-8',
    };

    if (authenticated) {
      final token = await _tokenStore.getAccessToken();
      if (token == null) {
        throw ApiException(
          'Bạn cần đăng nhập để tiếp tục',
          statusCode: 401,
          code: 'UNAUTHORIZED',
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    late final http.Response response;
    try {
      response = await _dispatch(method, uri, headers, body)
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException(
        'Máy chủ phản hồi quá chậm, vui lòng thử lại',
        code: 'TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không kết nối được máy chủ. Kiểm tra kết nối mạng.',
        code: 'NETWORK_ERROR',
      );
    } on http.ClientException {
      throw ApiException(
        'Không kết nối được máy chủ. Vui lòng thử lại.',
        code: 'NETWORK_ERROR',
      );
    }

    // Access token hết hạn -> refresh rồi thử lại đúng một lần.
    if (response.statusCode == 401 && authenticated && allowRetry) {
      final refreshed = await _refreshAccessToken();
      if (refreshed) {
        // Phải gọi lại `_sendRaw` chứ không phải `_send`: `_send` chỉ trả về
        // phần `data`, làm mất `meta` (tổng số trang) của request gốc.
        // `allowRetry: false` chặn lặp vô hạn nếu token vừa refresh vẫn bị 401.
        return _sendRaw(
          method,
          path,
          body: body,
          query: query,
          authenticated: authenticated,
          allowRetry: false,
        );
      }
    }

    return _parseResponse(response);
  }

  Future<http.Response> _dispatch(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body,
  ) {
    final encoded = body == null ? null : jsonEncode(body);

    return switch (method) {
      'GET' => _http.get(uri, headers: headers),
      'POST' => _http.post(uri, headers: headers, body: encoded),
      'PUT' => _http.put(uri, headers: headers, body: encoded),
      'PATCH' => _http.patch(uri, headers: headers, body: encoded),
      'DELETE' => _http.delete(uri, headers: headers, body: encoded),
      _ => throw ArgumentError('HTTP method không hỗ trợ: $method'),
    };
  }

  /// Đổi refresh token lấy access token mới.
  ///
  /// Dùng chung một Future để khi 5 request cùng gặp 401, chỉ có 1 lần
  /// gọi refresh thật.
  Future<bool> _refreshAccessToken() {
    return _refreshInFlight ??= _doRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<bool> _doRefresh() async {
    final refreshToken = await _tokenStore.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return false;

    try {
      final response = await _http
          .post(
            _buildUri('/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(AppConfig.requestTimeout);

      if (response.statusCode != 200) return false;

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      await _tokenStore.saveTokens(
        accessToken: body['access_token'] as String,
        refreshToken: body['refresh_token'] as String,
      );
      return true;
    } catch (_) {
      // Refresh thất bại -> coi như phiên đăng nhập đã hết.
      return false;
    }
  }

  /// Chuyển response HTTP thành Map, ném [ApiException] khi có lỗi.
  Map<String, dynamic> _parseResponse(http.Response response) {
    Map<String, dynamic> body = const {};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) body = decoded;
      } on FormatException {
        if (response.statusCode >= 400) {
          throw ApiException(
            'Máy chủ trả về dữ liệu không hợp lệ',
            statusCode: response.statusCode,
            code: 'INVALID_RESPONSE',
          );
        }
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    final error = body['error'];
    if (error is Map<String, dynamic>) {
      throw ApiException(
        error['message']?.toString() ?? 'Đã có lỗi xảy ra',
        statusCode: response.statusCode,
        code: error['code']?.toString() ?? 'ERROR',
        details: error['details'] as Map<String, dynamic>?,
      );
    }

    throw ApiException(
      'Đã có lỗi xảy ra (HTTP ${response.statusCode})',
      statusCode: response.statusCode,
      code: 'HTTP_${response.statusCode}',
    );
  }

  Future<String?> getAccessToken() => _tokenStore.getAccessToken();

  void close() => _http.close();
}
