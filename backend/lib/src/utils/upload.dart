/// Xử lý upload ảnh đơn thuốc multipart/form-data (mục 34, mục 52).
///
/// Validate file trước khi ghi xuống đĩa:
/// - chỉ nhận ảnh (jpg/png/webp/heic)
/// - giới hạn kích thước (mặc định 8MB)
/// - kiểm tra magic bytes, không chỉ dựa vào tên file hay content-type
library;

import 'dart:io';
import 'dart:math';

import 'package:backend/src/utils/response.dart';
import 'package:path/path.dart' as p;

/// Định dạng ảnh được phép upload -> magic bytes tương ứng.
const Map<String, List<int>> _allowedSignatures = {
  '.jpg': [0xFF, 0xD8, 0xFF],
  '.jpeg': [0xFF, 0xD8, 0xFF],
  '.png': [0x89, 0x50, 0x4E, 0x47],
  '.webp': [0x52, 0x49, 0x46, 0x46], // 'RIFF' + 'WEBP' ở offset 8
  '.bmp': [0x42, 0x4D],
};

class UploadResult {
  const UploadResult({
    required this.relativePath,
    required this.absolutePath,
    required this.publicUrl,
    required this.size,
  });

  /// Đường dẫn tương đối lưu vào DB (prescriptions.image_url).
  final String relativePath;

  /// Đường dẫn tuyệt đối trên server để gửi cho AI Service.
  final String absolutePath;

  /// URL public trả về cho client.
  final String publicUrl;
  final int size;
}

/// Lưu file ảnh vào thư mục upload.
///
/// [bytes] là nội dung file đã đọc, [filename] là tên file client gửi lên.
Future<UploadResult> savePrescriptionImage({
  required List<int> bytes,
  required String filename,
  required String uploadDir,
  required int maxBytes,
  required String publicBaseUrl,
}) async {
  if (bytes.isEmpty) {
    throw AppException.badRequest(
      'Tệp ảnh rỗng',
      code: 'EMPTY_FILE',
    );
  }

  if (bytes.length > maxBytes) {
    final mb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
    throw AppException.unprocessable(
      'Ảnh vượt quá giới hạn $mb MB',
      code: 'FILE_TOO_LARGE',
      details: {'max_bytes': maxBytes, 'received_bytes': bytes.length},
    );
  }

  // Chỉ dựa vào phần mở rộng sau khi đã kiểm tra magic bytes bên dưới.
  final extension = p
      .extension(filename)
      .toLowerCase()
      .replaceAll('.', '');
  if (extension.isEmpty || !_allowedSignatures.containsKey('.$extension')) {
    throw AppException.unprocessable(
      'Chỉ chấp nhận ảnh JPG, PNG, WEBP hoặc BMP',
      code: 'INVALID_FILE_TYPE',
      details: {
        'received': extension,
        'allowed': _allowedSignatures.keys.toList(),
      },
    );
  }

  if (!_matchesSignature(bytes, '.$extension')) {
    throw AppException.unprocessable(
      'Nội dung tệp không khớp với định dạng ảnh khai báo',
      code: 'INVALID_FILE_SIGNATURE',
    );
  }

  // Tên file sinh bằng random để tránh path traversal và ghi đè.
  final directory = Directory(uploadDir);
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }

  final random = Random.secure();
  final suffix =
      List.generate(8, (_) => random.nextInt(16).toRadixString(16)).join();
  final fileName = '${DateTime.now().millisecondsSinceEpoch}_$suffix.$extension';
  final file = File(p.join(uploadDir, fileName));

  await file.writeAsBytes(bytes, flush: true);

  final relativePath = p.join(uploadDir, fileName).replaceAll(r'\', '/');

  return UploadResult(
    relativePath: relativePath,
    absolutePath: file.absolute.path,
    publicUrl: '$publicBaseUrl/files/prescriptions/$fileName',
    size: bytes.length,
  );
}

bool _matchesSignature(List<int> bytes, String extension) {
  final signature = _allowedSignatures[extension];
  if (signature == null) return false;

  if (extension == '.webp') {
    if (bytes.length < 12) return false;
    final riff = bytes.sublist(0, 4);
    final webp = bytes.sublist(8, 12);
    return _startsWith(riff, [0x52, 0x49, 0x46, 0x46]) &&
        _startsWith(webp, [0x57, 0x45, 0x42, 0x50]);
  }

  return _startsWith(bytes, signature);
}

bool _startsWith(List<int> bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}
