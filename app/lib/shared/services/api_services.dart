/// Lớp truy cập dữ liệu: bọc ApiClient, trả về model.
///
/// Tách lớp này khỏi Provider để UI không bao giờ gọi thẳng ApiClient:
/// khi API đổi, chỉ sửa file này.
library;

import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/config/app_config.dart';
import '../models/models.dart';

class MedicineApi {
  MedicineApi(this._client);

  final ApiClient _client;

  /// Danh sách thuốc có phân trang, search, filter danh mục (mục 31).
  ///
  /// Dùng `getRaw` vì cần `meta.total` để biết còn bao nhiêu trang;
  /// `get` chỉ trả về phần `data`.
  Future<({List<Medicine> items, int total})> list({
    String? search,
    int? categoryId,
    bool inStockOnly = false,
    int page = 1,
    int limit = 20,
  }) async {
    final raw = await _client.getRaw(
      '/medicines',
      query: {
        'search': search,
        'category_id': categoryId,
        'in_stock': inStockOnly ? '1' : null,
        'page': page,
        'limit': limit,
      },
    );

    final items = _parseList(raw['data'], Medicine.fromJson);

    return (
      items: items,
      // Không có meta.total thì coi như chỉ có một trang.
      total: _parseTotal(raw['meta']) ?? items.length,
    );
  }

  Future<Medicine> detail(int id) async {
    final data = await _client.get('/medicines/$id', authenticated: true);
    return Medicine.fromJson(data);
  }

  Future<PurchaseEligibility> eligibility(int id, {int quantity = 1}) async {
    final data = await _client.get(
      '/medicines/$id/eligibility',
      query: {'quantity': quantity},
      authenticated: true,
    );
    return PurchaseEligibility.fromJson(data);
  }

  Future<List<MedicineCategory>> categories() async {
    final data = await _client.get('/categories');
    return _parseList(data, MedicineCategory.fromJson);
  }

  /// Gợi ý tìm kiếm sản phẩm tức thì cho khách hàng (chỉ thuốc đang bán).
  Future<List<Medicine>> suggestions(String query, {int limit = 6}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final raw = await _client.getRaw(
      '/medicines/suggestions',
      query: {'q': q, 'limit': limit},
    );
    return _parseList(raw['data'], Medicine.fromJson);
  }
}

/// Đọc một danh sách JSON thành model, bỏ qua phần tử sai kiểu.
///
/// Chấp nhận cả hai dạng: danh sách trực tiếp, hoặc đã bị ApiClient bọc
/// trong `{'value': [...]}` khi `data` của envelope là một List chứ không
/// phải object.
List<T> _parseList<T>(Object? raw, T Function(Map<String, dynamic>) fromJson) {
  final list = switch (raw) {
    List<dynamic> value => value,
    Map<String, dynamic>() => raw['value'],
    _ => null,
  };

  if (list is! List) return [];

  final result = <T>[];
  for (final item in list) {
    if (item is Map<String, dynamic>) result.add(fromJson(item));
  }
  return result;
}

/// Đọc `meta.total` từ envelope phân trang.
int? _parseTotal(Object? meta) {
  if (meta is Map && meta['total'] is int) return meta['total'] as int;
  return null;
}

class CartApi {
  CartApi(this._client);

  final ApiClient _client;

  Future<Cart> get() async {
    final data = await _client.get('/cart', authenticated: true);
    return Cart.fromJson(data);
  }

  Future<Cart> addItem({
    required int medicineId,
    int quantity = 1,
  }) async {
    final data = await _client.post(
      '/cart/items',
      body: {'medicine_id': medicineId, 'quantity': quantity},
      authenticated: true,
    );
    return Cart.fromJson(data);
  }

  Future<Cart> updateQuantity({
    required int itemId,
    required int quantity,
  }) async {
    final data = await _client.put(
      '/cart/items/$itemId',
      body: {'quantity': quantity},
      authenticated: true,
    );
    return Cart.fromJson(data);
  }

  Future<Cart> removeItem(int itemId) async {
    final data = await _client.delete(
      '/cart/items/$itemId',
      authenticated: true,
    );
    return Cart.fromJson(data);
  }

  /// Xoá toàn bộ giỏ.
  Future<Cart> clear() async {
    final data = await _client.delete('/cart', authenticated: true);
    return Cart.fromJson(data);
  }
}

class OrderApi {
  OrderApi(this._client);

  final ApiClient _client;

  /// Tạo đơn từ giỏ hàng (QR mặc định hoặc COD).
  Future<Order> createFromCart({
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
    String paymentMethod = 'QR',
  }) async {
    final data = await _client.post(
      '/orders',
      body: {
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipient_name': recipientName.trim(),
        if (recipientPhone != null && recipientPhone.trim().isNotEmpty)
          'recipient_phone': recipientPhone.trim(),
        if (shippingAddress != null && shippingAddress.trim().isNotEmpty)
          'shipping_address': shippingAddress.trim(),
        'payment_method': paymentMethod,
      },
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  Future<List<Order>> list({String? status, int page = 1, int limit = 20}) async {
    final raw = await _client.getRaw(
      '/orders',
      query: {'status': status, 'page': page, 'limit': limit},
      authenticated: true,
    );

    return _parseList(raw['data'], Order.fromJson);
  }

  Future<Order> detail(int id) async {
    final data = await _client.get('/orders/$id', authenticated: true);
    return Order.fromJson(data);
  }

  /// Cập nhật thông tin người nhận riêng cho đơn nháp (`DRAFT`).
  Future<Order> updateDraftRecipient(
    int id, {
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final data = await _client.patch(
      '/orders/$id/recipient',
      body: {
        'recipient_name': recipientName?.trim() ?? '',
        'recipient_phone': recipientPhone?.trim() ?? '',
        'shipping_address': shippingAddress?.trim() ?? '',
      },
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  /// Chọn/xác nhận phương thức thanh toán cho đơn nháp hoặc chờ thanh toán.
  Future<Order> checkoutDraft(
    int id, {
    String paymentMethod = 'QR',
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final data = await _client.post(
      '/orders/$id/checkout',
      body: {
        'payment_method': paymentMethod,
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipient_name': recipientName.trim(),
        if (recipientPhone != null && recipientPhone.trim().isNotEmpty)
          'recipient_phone': recipientPhone.trim(),
        if (shippingAddress != null && shippingAddress.trim().isNotEmpty)
          'shipping_address': shippingAddress.trim(),
      },
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  /// Xác nhận thanh toán QR qua API (dự phòng nút Demo hoặc quét nhanh).
  Future<Order> pay(int id, {String method = 'QR'}) async {
    final data = await _client.post(
      '/orders/$id/pay',
      body: {'method': method},
      authenticated: true,
    );

    // Endpoint trả về {status, order, payment}.
    final order = data['order'];
    if (order is Map<String, dynamic>) return Order.fromJson(order);
    return Order.fromJson(data);
  }

  /// Khách hàng báo cáo sự cố (chỉ áp dụng khi đơn đã giao).
  Future<Order> reportIssue(int id, {required String issueReportText}) async {
    final data = await _client.post(
      '/orders/$id/report-issue',
      body: {'issue_report_text': issueReportText},
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  Future<Order> cancel(int id) async {
    final data = await _client.delete('/orders/$id', authenticated: true);
    return Order.fromJson(data);
  }
}

class PrescriptionApi {
  PrescriptionApi(this._client);

  final ApiClient _client;

  /// Upload ảnh đơn thuốc, backend chạy AI và trả về kết quả (mục 34).
  Future<Prescription> upload(Uint8List bytes, String filename) async {
    final raw =
        await _client.uploadPrescriptionImage(bytes: bytes, filename: filename);
    final data = raw['data'];
    if (data is! Map<String, dynamic>) {
      throw ApiException('Máy chủ trả về kết quả đơn thuốc không hợp lệ',
          code: 'INVALID_RESPONSE');
    }
    return Prescription.fromJson(data);
  }

  Future<Prescription> detail(int id) async {
    final data = await _client.get('/prescriptions/$id', authenticated: true);
    return Prescription.fromJson(data);
  }

  Future<List<Prescription>> list() async {
    final data = await _client.get('/prescriptions', authenticated: true);
    return _parseList(data, Prescription.fromJson);
  }

  /// Xác nhận kết quả AI (mục 48).
  ///
  /// [items] là danh sách người dùng đã chỉnh: đổi số lượng, chọn sản
  /// phẩm thay thế, hoặc bỏ dòng (medicineId = null).
  Future<Prescription> confirm({
    required int prescriptionId,
    required List<ConfirmItemPayload> items,
  }) async {
    final data = await _client.post(
      '/prescriptions/$prescriptionId/confirm',
      body: {
        'items': items
            .map(
              (item) => {
                'item_id': item.itemId,
                'medicine_id': item.medicineId,
                'quantity': item.quantity,
              },
            )
            .toList(),
      },
      authenticated: true,
    );
    return Prescription.fromJson(data);
  }

  /// Tạo draft order từ đơn thuốc (mục 13).
  Future<Order> createOrder(
    int prescriptionId, {
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final data = await _client.post(
      '/prescriptions/$prescriptionId/create-order',
      body: {
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipient_name': recipientName.trim(),
        if (recipientPhone != null && recipientPhone.trim().isNotEmpty)
          'recipient_phone': recipientPhone.trim(),
        if (shippingAddress != null && shippingAddress.trim().isNotEmpty)
          'shipping_address': shippingAddress.trim(),
      },
      authenticated: true,
    );
    return Order.fromJson(data);
  }
}

/// Một dòng xác nhận gửi lên backend.
class ConfirmItemPayload {
  const ConfirmItemPayload({
    required this.itemId,
    this.medicineId,
    this.quantity = 0,
  });

  final int itemId;

  /// null nghĩa là người dùng bỏ dòng thuốc này.
  final int? medicineId;
  final int quantity;
}

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<({UserProfile user, String accessToken, String refreshToken})>
      register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? address,
  }) async {
    final data = await _client.post(
      '/auth/register',
      body: {
        'full_name': fullName,
        'email': email,
        'password': password,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (address != null && address.isNotEmpty) 'address': address,
      },
    );

    return (
      user: UserProfile.fromJson(data['user'] as Map<String, dynamic>),
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
  }

  Future<({UserProfile user, String accessToken, String refreshToken})> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/login',
      body: {'email': email, 'password': password},
    );

    return (
      user: UserProfile.fromJson(data['user'] as Map<String, dynamic>),
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
  }

  Future<void> logout(String? refreshToken) async {
    try {
      await _client.post(
        '/auth/logout',
        body: {
          if (refreshToken != null) 'refresh_token': refreshToken,
        },
        authenticated: true,
      );
    } catch (_) {
      // Logout thất bại vẫn xoá token cục bộ: người dùng không được
      // giữ phiên đăng nhập chỉ vì mạng lỗi.
    }
  }

  Future<UserProfile> me() async {
    final data = await _client.get('/auth/me', authenticated: true);
    return UserProfile.fromJson(data);
  }

  /// Cập nhật hồ sơ liên hệ mặc định (`full_name`, `phone`, `address`).
  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
    String? address,
  }) async {
    final data = await _client.patch(
      '/auth/me',
      body: {
        'full_name': fullName.trim(),
        'phone': phone?.trim() ?? '',
        'address': address?.trim() ?? '',
      },
      authenticated: true,
    );
    return UserProfile.fromJson(data);
  }
}

class AdminApi {
  AdminApi(this._client);

  final ApiClient _client;

  Future<({List<Medicine> items, int total})> listMedicines({
    String? search,
    int page = 1,
    int limit = 50,
  }) async {
    final raw = await _client.getRaw(
      '/admin/medicines',
      query: {'q': search, 'search': search, 'page': page, 'limit': limit},
      authenticated: true,
    );
    final items = _parseList(raw['data'], Medicine.fromJson);
    return (items: items, total: _parseTotal(raw['meta']) ?? items.length);
  }

  Future<List<Medicine>> suggestMedicines(String query, {int limit = 6}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final res = await listMedicines(search: q, page: 1, limit: limit);
    return res.items;
  }

  Future<({List<Medicine> items, int total})> listInventory({
    String? search,
    int page = 1,
    int limit = 50,
  }) async {
    final raw = await _client.getRaw(
      '/admin/inventory',
      query: {'q': search, 'search': search, 'page': page, 'limit': limit},
      authenticated: true,
    );
    final items = _parseList(raw['data'], Medicine.fromJson);
    return (items: items, total: _parseTotal(raw['meta']) ?? items.length);
  }

  Future<List<Medicine>> suggestInventory(String query, {int limit = 6}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final res = await listInventory(search: q, page: 1, limit: limit);
    return res.items;
  }

  Future<String> uploadMedicineImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    final raw = await _client.uploadMultipartImage(
      path: '/admin/medicines/upload-image',
      fieldName: 'image',
      bytes: bytes,
      filename: filename,
      timeout: AppConfig.requestTimeout,
    );
    final data = raw['data'];
    final path = (data is Map ? data['image_url'] : raw['image_url'])
        ?.toString()
        .trim();
    if (path == null || path.isEmpty) {
      throw ApiException('Máy chủ không trả về đường dẫn ảnh sản phẩm');
    }
    return path;
  }

  Future<List<MedicineCategory>> listCategories() async {
    final data = await _client.get('/categories', authenticated: true);
    return _parseList(data, MedicineCategory.fromJson);
  }

  Future<Medicine> saveMedicine(Map<String, dynamic> body, {int? id}) async {
    final data = id == null
        ? await _client.post('/admin/medicines', body: body, authenticated: true)
        : await _client.patch(
            '/admin/medicines/$id',
            body: body,
            authenticated: true,
          );
    return Medicine.fromJson(data);
  }

  Future<MedicineCategory> saveCategory(
      {int? id, required String name, String? description}) async {
    final body = {'name': name, 'description': description};
    final data = id == null
        ? await _client.post('/categories', body: body, authenticated: true)
        : await _client.put('/categories/$id', body: body, authenticated: true);
    return MedicineCategory.fromJson(data);
  }

  Future<List<Order>> listOrders({String? status, String? issueStatus}) async {
    final raw = await _client.getRaw(
      '/admin/orders',
      query: {
        'status': status,
        'issue_status': issueStatus,
        'limit': 100,
      },
      authenticated: true,
    );

    final data = raw['data'];
    return _parseList(data, Order.fromJson);
  }

  Future<Order> updateOrderStatus({
    required int orderId,
    required String status,
  }) async {
    final data = await _client.put(
      '/admin/orders/$orderId/status',
      body: {'status': status},
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  Future<Order> resolveOrderIssue(int orderId) async {
    final data = await _client.patch(
      '/admin/orders/$orderId/resolve-issue',
      authenticated: true,
    );
    return Order.fromJson(data);
  }

  Future<List<Prescription>> listPrescriptions({String? status}) async {
    final data = await _client.get(
      '/admin/prescriptions',
      query: {'status': status},
      authenticated: true,
    );
    return _parseList(data, Prescription.fromJson);
  }

  Future<Medicine> updateStock({
    required int medicineId,
    required int quantity,
  }) async {
    final data = await _client.put(
      '/inventory/$medicineId',
      body: {'quantity': quantity},
      authenticated: true,
    );

    // Endpoint trả về thông tin kho, cần thêm tên/giá để dựng Medicine.
    return Medicine(
      id: _asInt(data['medicine_id'], fallback: medicineId),
      name: data['medicine_name']?.toString() ?? '',
      unit: data['unit']?.toString() ?? 'Hộp',
      packagingSpec: data['packaging_spec']?.toString(),
      imageUrl: AppConfig.resolveImageUrl(data['image_url']?.toString()),
      price: 0,
      stock: _asInt(data['quantity']),
    );
  }

  Future<Medicine> createMedicine({
    required String name,
    required double price,
    int? categoryId,
    String? genericName,
    String? brandName,
    String? dosage,
    String unit = 'Hộp',
    String? packagingSpec,
    int? unitsPerPack,
    int? blistersPerPack,
    String? imageUrl,
    String? description,
    int stock = 0,
  }) async {
    final data = await _client.post(
      '/admin/medicines',
      body: {
        'name': name,
        'price': price,
        'category_id': categoryId,
        'generic_name': genericName,
        'brand_name': brandName,
        'dosage': dosage,
        'unit': unit,
        if (packagingSpec != null) 'packaging_spec': packagingSpec,
        if (unitsPerPack != null) 'units_per_pack': unitsPerPack,
        if (blistersPerPack != null) 'blisters_per_pack': blistersPerPack,
        if (imageUrl != null) 'image_url': imageUrl,
        'description': description,
        'stock': stock,
      },
      authenticated: true,
    );
    return Medicine.fromJson(data);
  }
}

int _asInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return fallback;
}
