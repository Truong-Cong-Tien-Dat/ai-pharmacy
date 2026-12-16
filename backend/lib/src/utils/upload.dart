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

/// Định dạng ảnh sản phẩm thuốc được phép upload (không nhận BMP).
const Set<String> _medicineAllowedExtensions = {'.jpg', '.jpeg', '.png', '.webp'};

/// Lưu file ảnh đơn thuốc vào thư mục upload.
///
/// [bytes] là nội dung file đã đọc, [filename] là tên file client gửi lên.
Future<UploadResult> savePrescriptionImage({
  required List<int> bytes,
  required String filename,
  required String uploadDir,
  required int maxBytes,
  required String publicBaseUrl,
}) => _validateAndWriteImage(
  bytes: bytes,
  filename: filename,
  uploadDir: uploadDir,
  maxBytes: maxBytes,
  allowedExtensions: _allowedSignatures.keys.toSet(),
  allowedMessage: 'Chỉ chấp nhận ảnh JPG, PNG, WEBP hoặc BMP',
  urlBuilder: (fileName) => '$publicBaseUrl/files/prescriptions/$fileName',
  pathBuilder: (dir, fileName) => p.join(dir, fileName).replaceAll(r'\', '/'),
);

/// Lưu file ảnh minh họa sản phẩm thuốc (chấp nhận JPG, JPEG, PNG, WEBP).
Future<UploadResult> saveMedicineImage({
  required List<int> bytes,
  required String filename,
  required String uploadDir,
  required int maxBytes,
  required String publicBaseUrl,
}) => _validateAndWriteImage(
  bytes: bytes,
  filename: filename,
  uploadDir: uploadDir,
  maxBytes: maxBytes,
  filePrefix: 'med_',
  allowedExtensions: _medicineAllowedExtensions,
  allowedMessage: 'Chỉ chấp nhận ảnh JPG, JPEG, PNG hoặc WEBP',
  urlBuilder: (fileName) => '$publicBaseUrl/files/medicines/$fileName',
  pathBuilder: (_, fileName) => '/files/medicines/$fileName',
);

Future<UploadResult> _validateAndWriteImage({
  required List<int> bytes,
  required String filename,
  required String uploadDir,
  required int maxBytes,
  required Set<String> allowedExtensions,
  required String allowedMessage,
  required String Function(String fileName) urlBuilder,
  required String Function(String uploadDir, String fileName) pathBuilder,
  String filePrefix = '',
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

  final extension = p
      .extension(filename)
      .toLowerCase()
      .replaceAll('.', '');
  if (extension.isEmpty || !allowedExtensions.contains('.$extension')) {
    throw AppException.unprocessable(
      allowedMessage,
      code: 'INVALID_FILE_TYPE',
      details: {
        'received': extension,
        'allowed': allowedExtensions.toList(),
      },
    );
  }

  if (!_matchesSignature(bytes, '.$extension')) {
    throw AppException.unprocessable(
      'Nội dung tệp không khớp với định dạng ảnh khai báo',
      code: 'INVALID_FILE_SIGNATURE',
    );
  }

  final directory = Directory(uploadDir);
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }

  final random = Random.secure();
  final suffix =
      List.generate(8, (_) => random.nextInt(16).toRadixString(16)).join();
  final fileName =
      '$filePrefix${DateTime.now().millisecondsSinceEpoch}_$suffix.$extension';
  final file = File(p.join(uploadDir, fileName));

  await file.writeAsBytes(bytes, flush: true);

  return UploadResult(
    relativePath: pathBuilder(uploadDir, fileName),
    absolutePath: file.absolute.path,
    publicUrl: urlBuilder(fileName),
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
