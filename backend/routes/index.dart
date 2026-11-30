import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// GET / — mô tả API và các endpoint chính (mục 29-38).
Future<Response> onRequest(RequestContext context) async {
  return okResponse({
    'name': 'AI Pharmacy API',
    'version': '1.0.0',
    'description': 'Core Backend API cho ứng dụng bán thuốc tích hợp AI '
        'nhận diện đơn thuốc',
    'base_url': '/api/v1',
    'endpoints': {
      'auth': {
        'POST /api/v1/auth/register': 'Đăng ký tài khoản',
        'POST /api/v1/auth/login': 'Đăng nhập',
        'POST /api/v1/auth/logout': 'Đăng xuất',
        'GET  /api/v1/auth/me': 'Thông tin người dùng hiện tại',
        'POST /api/v1/auth/refresh': 'Lấy access token mới',
      },
      'medicines': {
        'GET    /api/v1/medicines': 'Danh sách + search + filter',
        'GET    /api/v1/medicines/{id}': 'Chi tiết thuốc',
        'POST   /api/v1/medicines': 'Tạo thuốc (admin)',
        'PUT    /api/v1/medicines/{id}': 'Cập nhật thuốc (admin)',
        'DELETE /api/v1/medicines/{id}': 'Ngừng kinh doanh / xoá (admin)',
      },
      'categories': {
        'GET    /api/v1/categories': 'Danh sách danh mục',
        'POST   /api/v1/categories': 'Tạo danh mục (admin)',
        'PUT    /api/v1/categories/{id}': 'Cập nhật (admin)',
        'DELETE /api/v1/categories/{id}': 'Xoá (admin)',
      },
      'inventory': {
        'GET /api/v1/inventory/{medicine_id}': 'Xem tồn kho',
        'PUT /api/v1/inventory/{medicine_id}': 'Cập nhật tồn kho (admin)',
      },
      'cart': {
        'GET    /api/v1/cart': 'Xem giỏ hàng',
        'POST   /api/v1/cart/items': 'Thêm vào giỏ',
        'PUT    /api/v1/cart/items/{id}': 'Đổi số lượng',
        'DELETE /api/v1/cart/items/{id}': 'Xoá khỏi giỏ',
      },
      'orders': {
        'POST /api/v1/orders': 'Tạo đơn từ giỏ hàng',
        'GET  /api/v1/orders': 'Đơn của tôi',
        'GET  /api/v1/orders/{id}': 'Chi tiết đơn',
        'POST /api/v1/orders/{id}/checkout': 'Draft -> chờ thanh toán',
        'POST /api/v1/orders/{id}/pay': 'Thanh toán (giả lập)',
      },
      'prescriptions': {
        'POST /api/v1/prescriptions': 'Upload đơn thuốc + chạy AI',
        'GET  /api/v1/prescriptions': 'Đơn thuốc của tôi',
        'GET  /api/v1/prescriptions/{id}': 'Kết quả scan',
        'POST /api/v1/prescriptions/{id}/confirm': 'Xác nhận kết quả AI',
        'POST /api/v1/prescriptions/{id}/create-order': 'Tạo draft order',
      },
      'admin': {
        'GET /api/v1/admin/orders': 'Danh sách đơn hàng',
        'PUT /api/v1/admin/orders/{id}/status': 'Cập nhật trạng thái đơn',
        'GET /api/v1/admin/prescriptions': 'Kết quả & lỗi scan',
      },
    },
  });
}
