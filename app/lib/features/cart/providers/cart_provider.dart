/// Quản lý giỏ hàng (mục 6.5).
///
/// Giỏ được lưu ở server nên số lượng thực do backend quyết định; app
/// chỉ giữ bản sao để hiển thị và gửi thay đổi lên.
library;

import 'package:flutter/foundation.dart';
import '../../../core/api/api_client.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/api_services.dart';


class CartProvider extends ChangeNotifier {
  CartProvider({required ApiClient client}) : _cartApi = CartApi(client);

  final CartApi _cartApi;

  Cart _cart = const Cart();
  bool _isLoading = false;
  String? _error;
  int _sessionGeneration = 0;

  Cart get cart => _cart;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Tổng số lượng sản phẩm, dùng cho badge trên icon giỏ.
  int get totalItems => _cart.totalItems;

  Future<void> load() async {
    final generation = _sessionGeneration;
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _cartApi.get();
      if (generation != _sessionGeneration) return;
      _cart = result;
      _error = null;
    } on ApiException catch (e) {
      if (generation == _sessionGeneration) _error = e.message;
    } finally {
      if (generation == _sessionGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Thêm thuốc vào giỏ.
  ///
  /// Trả về null nếu thành công, ngược lại trả về thông báo lỗi để UI
  /// hiển thị (ví dụ hết hàng, thuốc đã ngừng kinh doanh).
  Future<String?> addItem(Medicine medicine, {int quantity = 1}) async {
    final generation = _sessionGeneration;
    try {
      final result = await _cartApi.addItem(
        medicineId: medicine.id,
        quantity: quantity,
      );
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      _cart = result;
      _error = null;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> updateQuantity({
    required int itemId,
    required int quantity,
  }) async {
    final generation = _sessionGeneration;
    try {
      final result = await _cartApi.updateQuantity(
        itemId: itemId,
        quantity: quantity,
      );
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      _cart = result;
      _error = null;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> removeItem(int itemId) async {
    final generation = _sessionGeneration;
    try {
      final result = await _cartApi.removeItem(itemId);
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      _cart = result;
      _error = null;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Xoá toàn bộ giỏ hàng.
  Future<String?> clear() async {
    final generation = _sessionGeneration;
    try {
      final result = await _cartApi.clear();
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      _cart = result;
      _error = null;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Đặt lại giỏ cục bộ sau khi checkout, tránh hiển thị sản phẩm đã mua.
  void clearAfterCheckout() {
    _cart = const Cart();
    notifyListeners();
  }

  /// Clear account-specific state on logout or account switch.
  void reset() {
    _sessionGeneration++;
    _cart = const Cart();
    _error = null;
    _isLoading = false;
    notifyListeners();
  }
}
