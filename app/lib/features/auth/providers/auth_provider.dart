/// Quản lý phiên đăng nhập (mục 6.1, mục 6.7).
library;

import 'package:flutter/foundation.dart';
import '../../../core/api/api_client.dart';
import '../../../core/storage/storage_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/api_services.dart';


enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this._storage, required ApiClient client})
      : _authApi = AuthApi(client);

  final StorageService _storage;
  final AuthApi _authApi;

  AuthStatus _status = AuthStatus.unknown;
  UserProfile? _user;
  bool _isBusy = false;

  AuthStatus get status => _status;
  UserProfile? get user => _user;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isBusy => _isBusy;

  /// Khởi động app: đọc token đã lưu để giữ phiên đăng nhập.
  ///
  /// Nếu token còn hợp lệ thì vào thẳng app; nếu không thì xác thực lại
  /// với backend để chắc chắn tài khoản còn tồn tại và chưa bị khoá.
  Future<void> bootstrap() async {
    final accessToken = await _storage.getAccessToken();
    if (accessToken == null) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    // Hiển thị thông tin user đã lưu ngay để UI không trống trong lúc
    // gọi mạng, rồi xác thực lại ở nền.
    _user = await _storage.getUser();
    notifyListeners();

    try {
      final fresh = await _authApi.me();
      _user = fresh;
      await _storage.saveUser(fresh);
      _status = AuthStatus.authenticated;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        // Token hết hạn và không refresh được -> đăng xuất.
        await _clearSession();
        _status = AuthStatus.unauthenticated;
      } else {
        // Lỗi mạng: giữ phiên đăng nhập, không xoá token của người dùng.
        _status = AuthStatus.authenticated;
      }
    }

    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    notifyListeners();

    try {
      final result = await _authApi.login(
        email: email.trim(),
        password: password,
      );

      await _storage.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      await _storage.saveUser(result.user);

      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? address,
  }) async {
    _isBusy = true;
    notifyListeners();

    try {
      final result = await _authApi.register(
        fullName: fullName.trim(),
        email: email.trim(),
        password: password,
        phone: phone,
        address: address,
      );

      await _storage.saveTokens(
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
      );
      await _storage.saveUser(result.user);

      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> updateProfile({
    required String fullName,
    String? phone,
    String? address,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final updated = await _authApi.updateProfile(
        fullName: fullName.trim(),
        phone: phone?.trim(),
        address: address?.trim(),
      );
      _user = updated;
      await _storage.saveUser(updated);
      return null;
    } on ApiException catch (e) {
      _error = e.message;
      return e.message;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final refreshToken = await _storage.getRefreshToken();
    await _authApi.logout(refreshToken);
    await _clearSession();
    notifyListeners();
  }

  Future<void> _clearSession() async {
    await _storage.clear();
    _user = null;
    _status = AuthStatus.unauthenticated;
  }

  String? _error;
  String? get error => _error;
  void clearError() {
    _error = null;
  }
}
