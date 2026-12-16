/// Đăng ký / đăng nhập / JWT (mục 30, 52).
library;

import '../config/app_config.dart';
import '../db/database.dart';
import '../models/enums.dart';
import '../models/models.dart';
import '../utils/jwt.dart';
import '../utils/password.dart';
import '../utils/response.dart';

class AuthService {
  const AuthService({
    required Database db,
    required JwtService jwt,
    required AppConfig config,
  })  : _db = db,
        _jwt = jwt,
        _config = config;

  final Database _db;
  final JwtService _jwt;
  final AppConfig _config;

  /// Đăng ký tài khoản mới (mặc định role USER).
  Future<({UserProfile user, TokenPair tokens})> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? address,
  }) async {
    final duplicate = await _db.query(
      'SELECT id FROM users WHERE email = ?',
      [email],
    );
    if (duplicate.isNotEmpty) {
      throw AppException.conflict(
        'Email đã được sử dụng',
        code: 'EMAIL_EXISTS',
      );
    }

    final roleId = await _roleIdOf(UserRole.user);
    final passwordHash = hashPassword(password);

    final result = await _db.query(
      '''
      INSERT INTO users (full_name, email, password_hash, phone, address, role_id)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [fullName, email, passwordHash, phone, address, roleId],
    );

    final userId = result.insertedId;
    final tokens = await _issueTokens(userId: userId, email: email);
    final user = await findProfile(userId);

    return (user: user, tokens: tokens);
  }

  /// Đăng nhập. Trả về thông báo chung cho sai email lẫn sai mật khẩu
  /// để không lộ tài khoản nào tồn tại.
  Future<({UserProfile user, TokenPair tokens})> login({
    required String email,
    required String password,
  }) async {
    final result = await _db.query(
      '''
      SELECT u.id, u.full_name, u.email, u.phone, u.address,
             u.password_hash, u.is_active, r.name AS role_name
      FROM users u
      JOIN roles r ON r.id = u.role_id
      WHERE u.email = ?
      ''',
      [email.toLowerCase()],
    );

    if (result.isEmpty) {
      // Vẫn chạy một lần verify để thời gian phản hồi không lộ việc
      // email có tồn tại hay không.
      verifyPassword(password, hashPassword('dummy-placeholder'));
      throw AppException(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu sai');
    }

    final row = result.firstRow!;
    final storedHash = row['password_hash'] as String;

    if (!verifyPassword(password, storedHash)) {
      throw AppException(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu sai');
    }
    if (((row['is_active'] as int?) ?? 1) != 1) {
      throw AppException.forbidden('Tài khoản đã bị khoá');
    }

    final userId = row['id'] as int;
    final tokens = await _issueTokens(
      userId: userId,
      email: row['email'] as String,
    );

    return (
      user: UserProfile.fromRow(row),
      tokens: tokens,
    );
  }

  Future<UserProfile> findProfile(int userId) async {
    final result = await _db.query(
      '''
      SELECT u.id, u.full_name, u.email, u.phone, u.address, r.name AS role_name
      FROM users u
      JOIN roles r ON r.id = u.role_id
      WHERE u.id = ?
      ''',
      [userId],
    );
    if (result.isEmpty) {
      throw AppException.notFound('Không tìm thấy người dùng');
    }
    return UserProfile.fromRow(result.firstRow!);
  }

  Future<UserProfile> updateProfile(
    int userId, {
    String? fullName,
    String? phone,
    bool clearPhone = false,
    String? address,
    bool clearAddress = false,
  }) async {
    final fields = <String>[];
    final params = <Object?>[];
    if (fullName != null) {
      fields.add('full_name = ?');
      params.add(fullName);
    }
    if (phone != null) {
      fields.add('phone = ?');
      params.add(phone);
    } else if (clearPhone) {
      fields.add('phone = NULL');
    }
    if (address != null) {
      fields.add('address = ?');
      params.add(address);
    } else if (clearAddress) {
      fields.add('address = NULL');
    }
    if (fields.isEmpty) {
      throw AppException.badRequest('Không có thông tin nào để cập nhật');
    }
    params.add(userId);
    await _db.query(
      'UPDATE users SET ${fields.join(', ')} WHERE id = ?',
      params,
    );
    return findProfile(userId);
  }

  Future<void> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    final result = await _db.query(
      'SELECT password_hash FROM users WHERE id = ?',
      [userId],
    );
    if (result.isEmpty) {
      throw AppException.notFound('Không tìm thấy người dùng');
    }
    final storedHash = result.first['password_hash'] as String;
    if (!verifyPassword(currentPassword, storedHash)) {
      throw AppException.badRequest(
        'Mật khẩu hiện tại không đúng',
        code: 'WRONG_PASSWORD',
      );
    }
    await _db.query(
      'UPDATE users SET password_hash = ? WHERE id = ?',
      [hashPassword(newPassword), userId],
    );
    // Đổi mật khẩu -> thu hồi mọi refresh token cũ.
    await _revokeAllTokens(userId);
  }

  /// Đổi access token bằng refresh token.
  ///
  /// Refresh token bị xoá sau khi dùng (rotate) để hạn chế tái sử dụng.
  Future<TokenPair> refresh(String refreshToken) async {
    final tokenHash = hashToken(refreshToken);
    final result = await _db.query(
      '''
      SELECT rt.id, rt.user_id, rt.expires_at, rt.revoked_at, u.email, u.is_active
      FROM refresh_tokens rt
      JOIN users u ON u.id = rt.user_id
      WHERE rt.token_hash = ?
      ''',
      [tokenHash],
    );

    if (result.isEmpty) {
      throw AppException.unauthorized('Refresh token không hợp lệ');
    }

    final row = result.firstRow!;
    final expiresAt = row['expires_at'];
    final expired = expiresAt is DateTime && expiresAt.isBefore(DateTime.now());
    if (row['revoked_at'] != null || expired) {
      throw AppException.unauthorized('Refresh token đã hết hạn');
    }
    if (((row['is_active'] as int?) ?? 1) != 1) {
      throw AppException.forbidden('Tài khoản đã bị khoá');
    }

    await _db.query(
      'UPDATE refresh_tokens SET revoked_at = NOW() WHERE id = ?',
      [row['id']],
    );

    return _issueTokens(
      userId: row['user_id'] as int,
      email: row['email'] as String,
    );
  }

  /// Logout: thu hồi refresh token cụ thể (nếu có).
  Future<void> logout(String? refreshToken) async {
    if (refreshToken == null || refreshToken.isEmpty) return;
    await _db.query(
      'UPDATE refresh_tokens SET revoked_at = NOW() WHERE token_hash = ?',
      [hashToken(refreshToken)],
    );
  }

  Future<void> _revokeAllTokens(int userId) async {
    await _db.query(
      'UPDATE refresh_tokens SET revoked_at = NOW() '
      'WHERE user_id = ? AND revoked_at IS NULL',
      [userId],
    );
  }

  Future<TokenPair> _issueTokens({
    required int userId,
    required String email,
  }) async {
    final role = await _roleNameOf(userId);
    final accessToken = _jwt.createAccessToken(
      userId: userId,
      email: email,
      role: role,
    );
    final refreshToken = _jwt.generateRefreshToken();
    await _db.query(
      '''
      INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
      VALUES (?, ?, ?)
      ''',
      [userId, hashToken(refreshToken), _jwt.refreshTokenExpiry()],
    );

    return TokenPair(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresIn: _config.accessTokenTtl.inSeconds,
    );
  }

  Future<int> _roleIdOf(UserRole role) async {
    final result = await _db.query(
      'SELECT id FROM roles WHERE name = ?',
      [role.value],
    );
    if (result.isEmpty) {
      throw StateError('Bảng roles thiếu giá trị ${role.value}');
    }
    return result.first['id'] as int;
  }

  Future<String> _roleNameOf(int userId) async {
    final result = await _db.query(
      'SELECT r.name FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = ?',
      [userId],
    );
    if (result.isEmpty) return UserRole.user.value;
    return result.first['name'] as String;
  }
}
