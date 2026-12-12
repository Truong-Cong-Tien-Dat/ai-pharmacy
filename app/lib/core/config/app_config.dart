/// Cấu hình ứng dụng.
///
/// Base URL trỏ tới Core Backend, KHÔNG phải MySQL (mục 53) và không
/// phải AI service (AI luôn nằm sau backend — mục 52).
///
/// Ghi đè khi build bằng:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
library;

class AppConfig {
  const AppConfig._();

  /// Backend API.
  ///
  /// Lưu ý khi chạy Android emulator:
  ///   - Android emulator: dùng `http://10.0.2.2:8080` (alias của host)
  ///   - iOS simulator / Web:  dùng `http://localhost:8080`
  ///   - Thiết bị thật:        dùng IP LAN của máy tính
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  static const String apiPrefix = '/api/v1';

  /// Số lần thử lại khi request thất bại do mạng (mục 50).
  static const int maxRetries = 2;

  static const Duration requestTimeout = Duration(seconds: 30);

  /// Timeout riêng cho upload + chờ AI xử lý (AI chậm hơn API thường).
  static const Duration uploadTimeout = Duration(seconds: 90);

  /// Chuyển đường dẫn ảnh tương đối (`/files/...`) sang URL đầy đủ của Backend.
  static String? resolveImageUrl(String? rawUrl) {
    if (rawUrl == null) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) return '$apiBaseUrl$trimmed';
    return '$apiBaseUrl/$trimmed';
  }
}
