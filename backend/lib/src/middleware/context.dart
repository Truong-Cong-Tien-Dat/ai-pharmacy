/// Application context được inject cho mọi route qua `provider`.
library;

import 'package:dart_frog/dart_frog.dart';

import '../config/app_config.dart';
import '../db/database.dart';
import '../models/enums.dart';
import '../repositories/cart_repository.dart';
import '../repositories/medicine_repository.dart';
import '../services/ai_service_client.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../services/prescription_service.dart';
import '../utils/jwt.dart';
import '../utils/medicine_matcher.dart';
import '../utils/response.dart';

/// Tất cả dependency dùng chung của ứng dụng.
class AppContext {
  AppContext({
    required this.config,
    required this.db,
    required this.jwt,
    required this.authService,
    required this.aiClient,
    required this.prescriptionService,
    required this.orderService,
    required this.medicineRepository,
    required this.categoryRepository,
    required this.cartRepository,
    required this.matcher,
  });

  /// Tạo context từ config (dùng khi khởi tạo app).
  factory AppContext.create(AppConfig config) {
    final db = Database(config);
    final jwt = JwtService(config);
    const matcher = MedicineMatcher();
    final aiClient = AiServiceClient(config);

    return AppContext(
      config: config,
      db: db,
      jwt: jwt,
      authService: AuthService(db: db, jwt: jwt, config: config),
      aiClient: aiClient,
      prescriptionService: PrescriptionService(
        db: db,
        aiClient: aiClient,
        matcher: matcher,
      ),
      orderService: OrderService(db, config: config),
      medicineRepository: MedicineRepository(db),
      categoryRepository: CategoryRepository(db),
      cartRepository: CartRepository(db),
      matcher: matcher,
    );
  }

  final AppConfig config;
  final Database db;
  final JwtService jwt;
  final AuthService authService;
  final AiServiceClient aiClient;
  final PrescriptionService prescriptionService;
  final OrderService orderService;
  final MedicineRepository medicineRepository;
  final CategoryRepository categoryRepository;
  final CartRepository cartRepository;
  final MedicineMatcher matcher;

  /// Lấy [AppContext] từ request context.
  ///
  /// Phải đọc bằng đúng `AppContext` chứ không phải `AppContext?`:
  /// dart_frog tra provider theo `Type`, mà `AppContext?` là một type khác
  /// nên sẽ không tìm thấy và luôn trả về null.
  static AppContext of(RequestContext context) {
    final value = context.read<AppContext>();
    return value;
  }
}

/// Tiện ích đọc dependency + auth từ route handler.
extension RouteContextX on RequestContext {
  AppContext get app => AppContext.of(this);

  /// Đọc Bearer token từ header Authorization.
  String? get bearerToken {
    final header = request.headers['authorization'];
    if (header == null) return null;
    if (!header.toLowerCase().startsWith('bearer ')) return null;
    final token = header.substring(7).trim();
    return token.isEmpty ? null : token;
  }

  /// Bắt buộc đăng nhập -> 401 nếu token thiếu/sai/hết hạn.
  Future<AuthClaims> requireAuth() async {
    final token = bearerToken;
    if (token == null) {
      throw AppException.unauthorized('Thiếu token xác thực');
    }
    final claims = app.jwt.verifyAccessToken(token);
    if (claims == null) {
      throw AppException(
        401,
        'INVALID_TOKEN',
        'Token không hợp lệ hoặc hết hạn',
      );
    }
    return claims;
  }

  /// Đọc user hiện tại; trả null nếu chưa đăng nhập (cho API public).
  Future<AuthClaims?> optionalAuth() async {
    final token = bearerToken;
    if (token == null) return null;
    return app.jwt.verifyAccessToken(token);
  }

  /// Bắt buộc có quyền admin/pharmacist (mục 52).
  Future<AuthClaims> requireAdmin() async {
    final claims = await requireAuth();
    final role = UserRole.fromValue(claims.role);
    if (!role.canManage) {
      throw AppException.forbidden('Chỉ quản trị viên được phép thực hiện');
    }
    return claims;
  }

  /// Only active customer accounts may start or complete a V5 purchase.
  /// Legacy PHARMACIST accounts remain stored for historical audit records.
  Future<AuthClaims> requireCustomer() async {
    final claims = await requireAuth();
    if (UserRole.fromValue(claims.role) != UserRole.user) {
      throw AppException.forbidden('Chỉ tài khoản khách hàng được mua thuốc');
    }
    return claims;
  }

  Future<AuthClaims> requirePharmacist() async {
    final claims = await requireAuth();
    if (UserRole.fromValue(claims.role) != UserRole.pharmacist) {
      throw AppException.forbidden('Chỉ dược sĩ được phép kiểm tra đơn thuốc');
    }
    return claims;
  }
}
