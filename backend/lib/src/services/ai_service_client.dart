/// Client gọi AI Microservice (Python FastAPI) — mục 34, 35.
///
/// AI chỉ trích xuất trường nhìn thấy từ đơn in máy; trường thiếu giữ null.
/// AI KHÔNG tự chọn thuốc bán, không tự xác nhận đơn (mục 10, 63).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../config/app_config.dart';

/// Một dòng thuốc do AI đọc được từ đơn.
class AiDetectedMedicine {
  const AiDetectedMedicine({
    required this.name,
    required this.quantity,
    this.rawText,
    this.confidence,
    this.strength,
    this.unit,
    this.dosageForm,
    this.rowId,
    this.bbox,
    this.warnings = const [],
  });

  factory AiDetectedMedicine.fromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'];
    return AiDetectedMedicine(
      name: (json['name'] ?? '').toString().trim(),
      quantity: quantity is int
          ? quantity
          : (quantity is num
                ? quantity.toInt()
                : int.tryParse(quantity?.toString() ?? '')),
      rawText: json['raw_text']?.toString(),
      confidence: (json['confidence'] as num?)?.toDouble(),
      strength: json['strength']?.toString(),
      unit: json['unit']?.toString(),
      dosageForm: json['dosage_form']?.toString(),
      rowId: json['row_id']?.toString(),
      bbox: json['bbox'] is List ? List<int>.from(json['bbox'] as List) : null,
      warnings: json['warnings'] is List
          ? List<String>.from(json['warnings'] as List)
          : const [],
    );
  }

  final String name;
  final int? quantity;
  final String? rawText;
  final double? confidence;
  final String? strength;
  final String? unit;
  final String? dosageForm;
  final String? rowId;
  final List<int>? bbox;
  final List<String> warnings;

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    if (rawText != null) 'raw_text': rawText,
    'strength': strength,
    'unit': unit,
    'dosage_form': dosageForm,
    'row_id': rowId,
    'bbox': bbox,
    'warnings': warnings,
    if (confidence != null) 'confidence': confidence,
  };
}

/// Kết quả scan từ AI Service.
class AiScanResult {
  const AiScanResult({
    required this.medicines,
    this.rawText,
    this.engine,
    this.processingMs,
    this.schemaVersion = '1.0',
    this.warnings = const [],
  });

  final List<AiDetectedMedicine> medicines;
  final String? rawText;

  /// Tên engine thực sự chạy (ví dụ 'yolov8+vietocr' hoặc 'fallback-regex').
  final String? engine;
  final int? processingMs;
  final String schemaVersion;
  final List<String> warnings;

  bool get isEmpty => medicines.isEmpty;
}

/// Lỗi khi gọi AI thất bại (mục 50 – AI timeout, OCR không đọc được...).
class AiServiceException implements Exception {
  const AiServiceException(this.message, {this.code = 'AI_SERVICE_ERROR'});

  final String message;
  final String code;

  @override
  String toString() => 'AiServiceException($code): $message';
}

class AiServiceClient {
  const AiServiceClient(this._config);

  final AppConfig _config;

  /// Gửi ảnh đơn thuốc tới AI Service.
  ///
  /// Timeout -> [AiServiceException]; lỗi mạng hoặc phản hồi sai định dạng
  /// cũng được gom về cùng một loại lỗi để route xử lý thống nhất.
  Future<AiScanResult> scanPrescription({
    required String imagePath,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);

    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        throw const AiServiceException(
          'Không đọc được file ảnh',
          code: 'IMAGE_NOT_READABLE',
        );
      }

      final request = await client.postUrl(
        Uri.parse('${_config.aiServiceUrl}/ai/prescription/scan'),
      );
      request.headers.set(HttpHeaders.contentTypeHeader, 'multipart/form-data');

      // multipart/form-data: image = <bytes>
      final boundary =
          '----AiPharmacyBoundary${DateTime.now().microsecondsSinceEpoch}';
      request.headers.set(
        'content-type',
        'multipart/form-data; boundary=$boundary',
      );

      final builder = BytesBuilder();
      builder
        ..add(_header(boundary, 'image', imagePath))
        ..add(await file.readAsBytes())
        ..add('\r\n--$boundary--\r\n'.codeUnits);
      request.contentLength = builder.length;
      request.add(builder.takeBytes());

      final response = await request.close().timeout(_config.aiTimeout);
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != HttpStatus.ok) {
        throw AiServiceException(
          _extractError(body) ?? 'AI Service trả về lỗi',
          code: 'AI_SERVICE_ERROR',
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const AiServiceException(
          'AI Service trả về dữ liệu không đúng định dạng',
          code: 'AI_INVALID_RESPONSE',
        );
      }

      final rawMedicines = decoded['medicines'];
      final version = decoded['schema_version']?.toString() ?? '1.0';
      if (version != '1.0' && version != '2.0') {
        throw const AiServiceException(
          'Phiên bản AI contract không hỗ trợ',
          code: 'AI_UNSUPPORTED_SCHEMA',
        );
      }
      final list = <AiDetectedMedicine>[];
      if (rawMedicines is List) {
        for (final item in rawMedicines) {
          if (item is Map) {
            final medicine = AiDetectedMedicine.fromJson(
              Map<String, dynamic>.from(item),
            );
            // Giữ dòng thiếu trường để người dùng thấy và rà soát.
            list.add(medicine);
          }
        }
      }

      return AiScanResult(
        medicines: list,
        rawText: decoded['raw_text']?.toString(),
        engine: decoded['engine'] is Map
            ? (decoded['engine'] as Map)['ocr']?.toString()
            : decoded['engine']?.toString(),
        processingMs: (decoded['processing_ms'] as num?)?.toInt(),
        schemaVersion: version,
        warnings: decoded['warnings'] is List
            ? List<String>.from(decoded['warnings'] as List)
            : const [],
      );
    } on TimeoutException {
      throw const AiServiceException(
        'AI xử lý quá thời gian cho phép, vui lòng thử lại',
        code: 'AI_TIMEOUT',
      );
    } on SocketException catch (e) {
      throw AiServiceException(
        'Không kết nối được AI Service: ${e.message}',
        code: 'AI_UNAVAILABLE',
      );
    } on HttpException {
      throw const AiServiceException(
        'AI Service không trả lời',
        code: 'AI_UNAVAILABLE',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Kiểm tra AI Service còn sống hay không (dùng cho health check).
  Future<bool> isHealthy() async {
    final client = HttpClient();
    try {
      final request = await client
          .getUrl(Uri.parse('${_config.aiServiceUrl}/health'))
          .timeout(const Duration(seconds: 3));
      final response = await request.close();
      return response.statusCode == HttpStatus.ok;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  List<int> _header(String boundary, String field, String filename) =>
      '\r\n--$boundary\r\n'
              'Content-Disposition: form-data; name="$field"; '
              'filename="${filename.split('/').last}"\r\n'
              'Content-Type: image/jpeg\r\n\r\n'
          .codeUnits;

  String? _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {
      // Không parse được -> dùng body thô.
    }
    return body.isEmpty ? null : body;
  }
}
