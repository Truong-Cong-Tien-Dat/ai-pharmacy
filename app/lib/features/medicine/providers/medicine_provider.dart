/// Quản lý danh sách & tìm kiếm thuốc (mục 6.3).
library;

import 'package:flutter/foundation.dart';
import '../../../core/api/api_client.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/api_services.dart';


class MedicineProvider extends ChangeNotifier {
  MedicineProvider({required ApiClient client})
      : _api = MedicineApi(client);

  final MedicineApi _api;

  List<Medicine> _medicines = [];
  List<MedicineCategory> _categories = [];

  String? _search;
  int? _categoryId;
  bool _inStockOnly = false;
  int _page = 1;
  int _totalPages = 1;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;

  List<Medicine> get medicines => _medicines;
  List<MedicineCategory> get categories => _categories;
  String? get searchKeyword => _search;
  int? get categoryId => _categoryId;
  bool get inStockOnly => _inStockOnly;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get error => _error;

  bool get hasMore => _page < _totalPages;
  bool get isEmpty => _medicines.isEmpty && !_isLoading;

  /// Danh mục đang được chọn, dùng cho tiêu đề màn hình.
  MedicineCategory? get selectedCategory {
    if (_categoryId == null) return null;
    for (final category in _categories) {
      if (category.id == _categoryId) return category;
    }
    return null;
  }

  static const int _pageSize = 20;

  /// Tải trang đầu, áp dụng bộ lọc hiện tại.
  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _page = 1;
    notifyListeners();

    try {
      final result = await _api.list(
        search: _search,
        categoryId: _categoryId,
        inStockOnly: _inStockOnly,
        page: 1,
        limit: _pageSize,
      );

      _medicines = result.items;
      _totalPages = (result.total / _pageSize).ceil().clamp(1, 999);

      // Danh mục chỉ tải một lần, không phụ thuộc bộ lọc.
      if (_categories.isEmpty) {
        _categories = await _api.categories();
      }
    } on ApiException catch (e) {
      _error = e.message;
      _medicines = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Tải trang tiếp theo (cuộn vô hạn).
  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore || _isLoading) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final nextPage = _page + 1;
      final result = await _api.list(
        search: _search,
        categoryId: _categoryId,
        inStockOnly: _inStockOnly,
        page: nextPage,
        limit: _pageSize,
      );

      _medicines = [..._medicines, ...result.items];
      _page = nextPage;
      _totalPages = (result.total / _pageSize).ceil().clamp(1, 999);
    } on ApiException {
      // Cuộn tiếp thất bại không cần báo ngay: người dùng cuộn lại sẽ thử nữa.
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Tìm kiếm thuốc.
  Future<void> search(String keyword) async {
    _search = keyword.trim().isEmpty ? null : keyword.trim();
    await load();
  }

  /// Gợi ý tìm kiếm tức thì tối đa [limit] sản phẩm đang bán.
  Future<List<Medicine>> suggest(String query, {int limit = 6}) =>
      _api.suggestions(query, limit: limit);

  /// Lọc theo danh mục. Truyền null để bỏ lọc.
  Future<void> filterByCategory(int? categoryId) async {
    _categoryId = categoryId;
    await load();
  }

  /// Chỉ hiện thuốc còn hàng.
  Future<void> toggleInStock(bool value) async {
    _inStockOnly = value;
    await load();
  }

  /// Xoá mọi bộ lọc.
  Future<void> clearFilters() async {
    _search = null;
    _categoryId = null;
    _inStockOnly = false;
    await load();
  }

  Future<Medicine?> detail(int id) async {
    try {
      return await _api.detail(id);
    } on ApiException {
      return null;
    }
  }

  Future<PurchaseEligibility?> eligibility(int id, {int quantity = 1}) async {
    try {
      return await _api.eligibility(id, quantity: quantity);
    } on ApiException {
      return null;
    }
  }
}
