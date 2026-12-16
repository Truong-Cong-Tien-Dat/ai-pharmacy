/// Quản lý đơn hàng (mục 6.6, mục 14).
library;

import 'package:flutter/foundation.dart';
import '../../../core/api/api_client.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/api_services.dart';


class OrderProvider extends ChangeNotifier {
  OrderProvider({required ApiClient client})
      : _api = OrderApi(client);

  final OrderApi _api;

  List<Order> _orders = [];
  bool _isLoading = false;
  String? _error;
  String? _detailError;
  String? _statusFilter;
  int _sessionGeneration = 0;

  List<Order> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get detailError => _detailError;
  String? get statusFilter => _statusFilter;

  /// Đơn chờ thanh toán — nhóm người dùng cần hành động (mục 14).
  List<Order> get pendingPaymentOrders =>
      _orders.where((order) => order.canPay).toList();

  List<Order> get draftOrders => _orders.where((order) => order.isDraft).toList();

  List<Order> get paidOrders => _orders
      .where((order) => order.status == Order.statusPendingConfirmation ||
          order.status == Order.statusPreparing ||
          order.status == Order.statusShipping ||
          order.status == Order.statusDelivered)
      .toList();

  Future<void> load({String? status}) async {
    final generation = _sessionGeneration;
    _isLoading = true;
    _error = null;
    _statusFilter = status;
    notifyListeners();

    try {
      final result = await _api.list(status: status);
      if (generation != _sessionGeneration) return;
      _orders = result;
    } on ApiException catch (e) {
      if (generation == _sessionGeneration) {
        _error = e.message;
        _orders = [];
      }
    } finally {
      if (generation == _sessionGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tạo đơn từ giỏ hàng theo phương thức thanh toán đã chọn (`QR` hoặc `COD`).
  Future<Order?> checkout({
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
    String paymentMethod = 'QR',
  }) async {
    final generation = _sessionGeneration;
    try {
      final order = await _api.createFromCart(
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        shippingAddress: shippingAddress,
        paymentMethod: paymentMethod,
      );
      if (generation != _sessionGeneration) return null;
      _error = null;
      await load(status: _statusFilter);
      return order;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    }
  }

  /// Cập nhật thông tin người nhận riêng cho đơn nháp (`DRAFT`).
  Future<({Order? order, String? error})> updateDraftRecipient(
    int orderId, {
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final generation = _sessionGeneration;
    try {
      final order = await _api.updateDraftRecipient(
        orderId,
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        shippingAddress: shippingAddress,
      );
      if (generation != _sessionGeneration) {
        return (order: null, error: 'Phiên đã kết thúc');
      }
      await load(status: _statusFilter);
      return (order: order, error: null);
    } on ApiException catch (e) {
      return (order: null, error: e.message);
    }
  }

  /// Chuyển draft/pending -> QR hoặc COD, trả về bản ghi đơn mới nhất.
  Future<({Order? order, String? error})> checkoutDraftWithResult(
    int orderId, {
    String paymentMethod = 'QR',
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final generation = _sessionGeneration;
    try {
      final order = await _api.checkoutDraft(
        orderId,
        paymentMethod: paymentMethod,
        recipientName: recipientName,
        recipientPhone: recipientPhone,
        shippingAddress: shippingAddress,
      );
      if (generation != _sessionGeneration) {
        return (order: null, error: 'Phiên đã kết thúc');
      }
      await load(status: _statusFilter);
      return (order: order, error: null);
    } on ApiException catch (e) {
      return (order: null, error: e.message);
    }
  }

  /// Chuyển draft -> chờ thanh toán.
  Future<String?> checkoutDraft(
    int orderId, {
    String paymentMethod = 'QR',
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
  }) async {
    final res = await checkoutDraftWithResult(
      orderId,
      paymentMethod: paymentMethod,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      shippingAddress: shippingAddress,
    );
    return res.error;
  }

  /// Xác nhận thanh toán QR qua API (dùng cho nút Demo dự phòng).
  Future<String?> pay(int orderId, {String method = 'QR'}) async {
    final generation = _sessionGeneration;
    try {
      await _api.pay(orderId, method: method);
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      await load(status: _statusFilter);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Báo cáo sự cố khi đơn đã ở trạng thái DELIVERED.
  Future<({Order? order, String? error})> reportIssue(
    int orderId, {
    required String issueReportText,
  }) async {
    final generation = _sessionGeneration;
    try {
      final updated = await _api.reportIssue(
        orderId,
        issueReportText: issueReportText,
      );
      if (generation != _sessionGeneration) {
        return (order: null, error: 'Phiên đã kết thúc');
      }
      await load(status: _statusFilter);
      return (order: updated, error: null);
    } on ApiException catch (e) {
      return (order: null, error: e.message);
    }
  }

  Future<String?> cancel(int orderId) async {
    final generation = _sessionGeneration;
    try {
      await _api.cancel(orderId);
      if (generation != _sessionGeneration) return 'Phiên đã kết thúc';
      await load(status: _statusFilter);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<Order?> detail(int id) async {
    _detailError = null;
    try {
      return await _api.detail(id);
    } on ApiException catch (e) {
      if (!e.isNotFound) _detailError = e.message;
      return null;
    }
  }

  void reset() {
    _sessionGeneration++;
    _orders = [];
    _error = null;
    _detailError = null;
    _statusFilter = null;
    _isLoading = false;
    notifyListeners();
  }
}
