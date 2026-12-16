/// Điểm khởi động ứng dụng AI Pharmacy.
///
/// Dựng dependency ở đây rồi đưa xuống cây widget qua Provider,
/// không dùng service locator để luồng phụ thuộc luôn nhìn thấy rõ.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/storage/storage_service.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/admin_screen.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/register_screen.dart';
import 'features/cart/providers/cart_provider.dart';
import 'features/cart/screens/cart_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/medicine/providers/medicine_provider.dart';
import 'features/medicine/screens/medicine_detail_screen.dart';
import 'features/order/providers/order_provider.dart';
import 'features/order/screens/order_detail_screen.dart';
import 'features/order/screens/orders_screen.dart';
import 'features/prescription/providers/prescription_provider.dart';
import 'features/prescription/screens/prescription_history_screen.dart';
import 'features/prescription/screens/review_screen.dart';
import 'features/prescription/screens/scan_screen.dart';
import 'features/profile/profile_screen.dart';
import 'shared/widgets/common_widgets.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Nạp cấu hình trước khi dựng cây widget để tránh nháy màn hình trắng.
  final storage = await StorageService.create();
  final apiClient = ApiClient(tokenStore: storage);

  runApp(AIpharmacyApp(storage: storage, apiClient: apiClient));
}

class AIpharmacyApp extends StatelessWidget {
  const AIpharmacyApp({
    super.key,
    required this.storage,
    required this.apiClient,
  });

  final StorageService storage;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(storage: storage, client: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => MedicineProvider(client: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => CartProvider(client: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => OrderProvider(client: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => PrescriptionProvider(client: apiClient),
        ),
      ],
      child: MaterialApp(
        title: 'AI Pharmacy',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // Dùng onGenerateRoute thay vì `routes` vì có route lấy tham số
        // từ đường dẫn (ví dụ /medicine/15).
        onGenerateRoute: (settings) => _buildRoute(settings),
        home: const _AppGate(),
      ),
    );
  }
}

/// Bảng định tuyến tập trung: tên route phải khớp với các
/// `Navigator.pushNamed` trong từng feature.
Route<dynamic>? _buildRoute(RouteSettings settings) {
  final path = settings.name ?? '/';
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();

  Widget page() => const HomeScreen();
  MaterialPageRoute<dynamic> route(Widget child,
          {bool requiresAuth = true, bool adminOnly = false}) =>
      MaterialPageRoute(
        builder: (_) => requiresAuth
            ? _ProtectedRoute(adminOnly: adminOnly, child: child)
            : child,
        settings: settings,
      );

  switch (segments) {
    case []:
      return route(page());

    case ['catalog']:
      return route(const HomeScreen(initialSection: 1));

    case ['register']:
      return route(const RegisterScreen(), requiresAuth: false);

    case ['cart']:
      return route(const CartScreen());

    case ['orders']:
      return route(const OrdersScreen());

    case ['orders', final id]:
      final orderId = int.tryParse(id);
      if (orderId == null) return _notFoundRoute();
      final args = settings.arguments;
      final autoOpenQr = args is Map && args['autoOpenQr'] == true;
      return route(OrderDetailScreen(orderId: orderId, autoOpenQr: autoOpenQr));

    case ['prescription', 'scan']:
      return route(const ScanPrescriptionScreen());

    case ['prescription', 'review']:
      return route(const ReviewScreen());

    case ['prescriptions']:
      return route(const PrescriptionHistoryScreen());

    case ['medicine', final id]:
      final medicineId = int.tryParse(id);
      if (medicineId == null) return _notFoundRoute();
      return route(MedicineDetailScreen(medicineId: medicineId));

    case ['profile']:
      return route(const ProfileScreen());

    case ['admin']:
      return route(const AdminScreen(), adminOnly: true);

    default:
      return _notFoundRoute();
  }
}

/// Giữ deep link trên Web nhưng chỉ dựng màn có dữ liệu sau khi xác thực.
class _ProtectedRoute extends StatefulWidget {
  const _ProtectedRoute({required this.child, required this.adminOnly});

  final Widget child;
  final bool adminOnly;

  @override
  State<_ProtectedRoute> createState() => _ProtectedRouteState();
}

class _ProtectedRouteState extends State<_ProtectedRoute> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthProvider>().status == AuthStatus.unknown) {
        context.read<AuthProvider>().bootstrap();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return switch (auth.status) {
      AuthStatus.unknown => const _SplashScreen(),
      AuthStatus.unauthenticated => const LoginScreen(),
      AuthStatus.authenticated => widget.adminOnly
          ? (auth.user?.isAdmin == true
              ? widget.child
              : const _RoleAccessScreen(requestedAdmin: true))
          : (auth.user?.role == 'USER'
              ? widget.child
              : const _RoleAccessScreen()),
    };
  }
}

Route<dynamic> _notFoundRoute() => MaterialPageRoute(
      builder: (_) => const Scaffold(
        body: MedicalPageBackground(
          child: Center(child: Text('Không tìm thấy trang')),
        ),
      ),
    );

/// Quyết định mở app hay màn hình đăng nhập dựa trên phiên hiện tại.
class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  @override
  void initState() {
    super.initState();
    // Kiểm tra token đã lưu trước khi quyết định vào app hay login.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().bootstrap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final status = auth.status;

    return switch (status) {
      // Đang kiểm tra phiên -> hiện splash trong lúc gọi /auth/me.
      AuthStatus.unknown => const _SplashScreen(),
      AuthStatus.authenticated => auth.user?.isAdmin == true
          ? const AdminScreen()
          : auth.user?.role == 'USER'
              ? const HomeScreen()
              : const _RoleAccessScreen(),
      AuthStatus.unauthenticated => const LoginScreen(),
    };
  }
}

class _RoleAccessScreen extends StatelessWidget {
  const _RoleAccessScreen({this.requestedAdmin = false});

  final bool requestedAdmin;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Quyền truy cập')),
      body: MedicalPageBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusLg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 48, color: AppTheme.primary),
                    const SizedBox(height: 16),
                    Text('Không có quyền truy cập',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      requestedAdmin
                          ? 'Tài khoản khách hàng không có quyền quản trị.'
                          : auth.user?.isAdmin == true
                              ? 'Tài khoản quản trị không thực hiện mua hàng.'
                              : 'Tài khoản dược sĩ cũ không tham gia quy trình mua hàng mới.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (auth.user?.isAdmin == true)
                      FilledButton(
                        onPressed: () => Navigator.pushNamed(context, '/admin'),
                        child: const Text('Mở trang quản trị'),
                      )
                    else if (auth.user?.role == 'USER')
                      FilledButton(
                        onPressed: () => Navigator.pushReplacementNamed(context, '/'),
                        child: const Text('Về trang chủ'),
                      )
                    else
                      OutlinedButton(
                        onPressed: auth.logout,
                        child: const Text('Đăng xuất'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.local_pharmacy_rounded,
              size: 72,
              color: Colors.white,
            ),
            const SizedBox(height: 20),
            const Text(
              'AI Pharmacy',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
