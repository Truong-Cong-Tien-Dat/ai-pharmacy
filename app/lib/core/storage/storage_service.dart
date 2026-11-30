/// Lưu token đăng nhập bằng SharedPreferences.
///
/// SharedPreferences phù hợp cho MVP: đơn giản, hoạt động trên cả
/// Android, iOS và Web. Nếu sau này cần bảo mật cao hơn thì chuyển sang
/// `flutter_secure_storage`.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../../shared/models/models.dart';

class StorageService implements TokenStore {
  StorageService._(this._prefs);

  static const _kAccessToken = 'auth.access_token';
  static const _kRefreshToken = 'auth.refresh_token';
  static const _kUser = 'auth.user';

  final SharedPreferences _prefs;

  static Future<StorageService> create() async =>
      StorageService._(await SharedPreferences.getInstance());

  @override
  Future<String?> getAccessToken() async => _prefs.getString(_kAccessToken);

  @override
  Future<String?> getRefreshToken() async => _prefs.getString(_kRefreshToken);

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _prefs.setString(_kAccessToken, accessToken);
    await _prefs.setString(_kRefreshToken, refreshToken);
  }

  Future<void> saveUser(UserProfile user) async {
    await _prefs.setString(_kUser, jsonEncode(_userToJson(user)));
  }

  /// Đọc lại thông tin user đã lưu để hiển thị ngay khi mở app.
  Future<UserProfile?> getUser() async {
    final raw = _prefs.getString(_kUser);
    if (raw == null) return null;

    try {
      return UserProfile.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      // Dữ liệu lưu hỏng -> xoá để không lặp lại lỗi.
      await _prefs.remove(_kUser);
      return null;
    }
  }

  @override
  Future<void> clear() async {
    await _prefs.remove(_kAccessToken);
    await _prefs.remove(_kRefreshToken);
    await _prefs.remove(_kUser);
  }

  static Map<String, dynamic> _userToJson(UserProfile user) => {
        'id': user.id,
        'full_name': user.fullName,
        'email': user.email,
        'phone': user.phone,
        'address': user.address,
        'role': user.role,
      };
}