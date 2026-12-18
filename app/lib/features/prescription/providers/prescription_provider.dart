/// Quản lý luồng AI nhận diện đơn thuốc (mục 8, mục 12, mục 13).
///
/// Đây là module quan trọng nhất của app. Trạng thái được theo dõi chặt
/// để UI luôn phản ánh đúng trạng thái scan (mục 51).
library;


import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/api_services.dart';

enum ScanStage {
  /// Chưa bắt đầu.
  idle,

  /// Đang upload ảnh + chờ AI xử lý.
  uploading,

  /// Đã có kết quả, người dùng đang xem và chỉnh sửa.
  reviewing,

  /// AI không đọc được ảnh.
  failed,
}

class PrescriptionProvider extends ChangeNotifier {
  PrescriptionProvider({required ApiClient client})
    : _client = client,
      _api = PrescriptionApi(client);

  final ApiClient _client;
  final PrescriptionApi _api;

  ScanStage _stage = ScanStage.idle;
  Prescription? _prescription;
  Uint8List? _lastUploadedBytes;

  /// Người dùng đã chỉnh sửa trên màn hình xác nhận.
  /// Giữ riêng để không mất thay đổi khi reload từ server.
  final Map<int, PrescriptionItem> _edits = {};

  String? _error;
  bool _isConfirming = false;
  bool _isCreatingOrder = false;
  int _sessionGeneration = 0;

  ScanStage get stage => _stage;
  Prescription? get prescription => _prescription;
  Uint8List? get lastUploadedBytes => _lastUploadedBytes;
  String? get error => _error;
  bool get isBusy => _stage == ScanStage.uploading;
  bool get isConfirming => _isConfirming;
  bool get isCreatingOrder => _isCreatingOrder;

  /// Danh sách dòng đã áp dụng chỉnh sửa của người dùng.
  ///
  /// Trả về danh sách mới gộp từ dữ liệu server và các thay đổi cục bộ,
  /// để UI phản hồi tức thì mà không phải gọi mạng lại.
  List<PrescriptionItem> get reviewItems {
    final source = _prescription;
    if (source == null) return const [];

    return [for (final item in source.items) _edits[item.id] ?? item];
  }

  /// Tổng tiền tạm tính dựa trên các lựa chọn hiện tại của người dùng.
  double get estimatedTotal {
    var total = 0.0;
    for (final item in reviewItems) {
      if (!item.isMatched || item.exceedsStock) continue;
      total += item.lineTotal;
    }
    return total;
  }

  /// Số dòng dùng được để đưa vào đơn (đã chọn sản phẩm cụ thể).
  int get selectableCount => reviewItems
      .where(
        (item) =>
            item.isMatched && !item.exceedsStock && item.effectiveQuantity > 0,
      )
      .length;

  /// Số dòng đã có thuốc khớp trong kho (kể cả dòng lệch đơn vị chờ xác nhận).
  int get foundInStockCount =>
      reviewItems.where((item) => item.isFoundInStock).length;

  /// Có gì cần cảnh báo người dùng không (thiếu hàng, chưa chọn sản phẩm).
  bool get hasIssues => reviewItems.any(
    (item) => item.needsChoice || item.exceedsStock || !item.hasKnownQuantity,
  );

  /// Có thuốc đã đối chiếu nhưng không đủ điều kiện mua trực tuyến (Rx/chưa phân loại).
  bool get hasIneligibleMatchedItems => reviewItems.any(
    (item) => item.isMatched && !item.canPurchaseOnline,
  );

  /// Tất cả dòng đã chọn đều đủ điều kiện tạo đơn mua trực tuyến.
  bool get canCreateEligibleOrder =>
      selectableCount > 0 && !hasIneligibleMatchedItems;

  // -------------------------------------------------------------------------
  // Upload & scan
  // -------------------------------------------------------------------------

  /// Upload ảnh đơn thuốc và nhận kết quả từ AI.
  Future<bool> scanImage(Uint8List bytes, String filename) async {
    final generation = _sessionGeneration;
    _stage = ScanStage.uploading;
    _error = null;
    _lastUploadedBytes = bytes;
    _edits.clear();
    notifyListeners();

    try {
      final result = await _api.upload(bytes, filename);
      if (generation != _sessionGeneration) return false;

      if (result.isFailed || result.items.isEmpty) {
        _stage = ScanStage.failed;
        _prescription = result;
        _error =
            result.errorMessage ??
            'Không nhận diện được thuốc nào. Vui lòng thử chụp lại rõ hơn.';
        notifyListeners();
        return false;
      }

      _prescription = result;
      _stage = ScanStage.reviewing;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (generation != _sessionGeneration) return false;
      _stage = ScanStage.failed;
      _error = e.message;
      notifyListeners();
      return false;
    }
  }

  /// Mở lại một đơn thuốc đã có (từ lịch sử).
  Future<void> openExisting(int prescriptionId) async {
    final generation = _sessionGeneration;
    _stage = ScanStage.uploading;
    _error = null;
    _lastUploadedBytes = null;
    _edits.clear();
    notifyListeners();

    try {
      final result = await _api.detail(prescriptionId);
      if (generation != _sessionGeneration) return;
      _prescription = result;
      _stage = _prescription!.isFailed ? ScanStage.failed : ScanStage.reviewing;
      if (_prescription!.isFailed) {
        _error = _prescription!.errorMessage ?? 'Đơn thuốc này đã thất bại';
      }
    } on ApiException catch (e) {
      if (generation != _sessionGeneration) return;
      _stage = ScanStage.failed;
      _error = e.message;
    }

    notifyListeners();
  }

  void reset() {
    _sessionGeneration++;
    _stage = ScanStage.idle;
    _prescription = null;
    _lastUploadedBytes = null;
    _error = null;
    _edits.clear();
    _isConfirming = false;
    _isCreatingOrder = false;
    notifyListeners();
  }

  /// Header Bearer phục vụ hiển thị ảnh đơn thuốc gốc khi xem lại lịch sử.
  Future<Map<String, String>?> previewImageHeaders() async {
    try {
      final token = await _client.getAccessToken();
      if (token == null || token.isEmpty) return null;
      return {'Authorization': 'Bearer $token'};
    } catch (_) {
      return null;
    }
  }

  // -------------------------------------------------------------------------
  // Chỉnh sửa trên màn hình xác nhận (mục 12)
  // -------------------------------------------------------------------------

  /// Tăng/giảm số lượng của một dòng.
  void changeQuantity(int itemId, int newQuantity) {
    final current = reviewItems.firstWhere((item) => item.id == itemId);
    final clamped = newQuantity.clamp(1, 999);

    _edits[itemId] = current.copyWith(confirmedQuantity: clamped);
    notifyListeners();
  }

  /// Người dùng bỏ dòng thuốc này (không mua).
  void removeItem(int itemId) {
    final current = reviewItems.firstWhere((item) => item.id == itemId);
    _edits[itemId] = current.copyWith(clearMedicine: true, status: 'REJECTED');
    notifyListeners();
  }

  /// Người dùng chọn sản phẩm tương tự cho dòng chưa khớp được.
  void selectSuggestion(int itemId, MedicineSuggestion suggestion) {
    final current = reviewItems.firstWhere((item) => item.id == itemId);
    final convertedQuantity =
        suggestion.unitMismatch && suggestion.suggestedConvertedQuantity != null
            ? suggestion.suggestedConvertedQuantity!.clamp(1, 999)
            : (current.confirmedQuantity ?? current.detectedQuantity);
    final targetStock = suggestion.stock;
    final effectiveQty = convertedQuantity ?? current.detectedQuantity ?? 0;
    final conversionNotice = _buildConversionNotice(
      current,
      suggestion,
      convertedQuantity,
    );

    _edits[itemId] = PrescriptionItem(
      id: current.id,
      detectedName: current.detectedName,
      detectedQuantity: current.detectedQuantity,
      confirmedQuantity: convertedQuantity,
      status: 'PARTIAL_MATCH',
      medicineId: suggestion.medicineId,
      medicineName: suggestion.name,
      price: suggestion.price,
      stock: targetStock,
      unit: suggestion.unit ?? current.unit,
      matchScore: suggestion.matchScore,
      exceedsStock: effectiveQty > 0 && effectiveQty > targetStock,
      suggestions: current.suggestions,
      rawText: current.rawText,
      detectedStrength: current.detectedStrength,
      detectedUnit: current.detectedUnit,
      warnings: current.warnings,
      saleClassification: suggestion.saleClassification,
      onlineSaleAllowed: suggestion.onlineSaleAllowed,
      unitMismatch: suggestion.unitMismatch,
      unitWarning: suggestion.unitWarning,
      suggestionNotice: current.suggestionNotice,
      packagingSpec: suggestion.packagingSpec ?? current.packagingSpec,
      unitsPerPack: suggestion.unitsPerPack ?? current.unitsPerPack,
      blistersPerPack: suggestion.blistersPerPack ?? current.blistersPerPack,
      suggestedConvertedQuantity: suggestion.suggestedConvertedQuantity,
      conversionNotice: conversionNotice,
    );

    notifyListeners();
  }

  String? _buildConversionNotice(
    PrescriptionItem current,
    MedicineSuggestion suggestion,
    int? convertedQuantity,
  ) {
    if (!suggestion.unitMismatch || convertedQuantity == null) return null;
    final detectedQty = current.detectedQuantity;
    if (detectedQty == null || detectedQty <= 0) return null;

    final detectedUnit = (current.detectedUnit ?? '').trim();
    final targetUnit = (suggestion.unit ?? current.unit ?? 'Hộp').trim();
    final spec = (suggestion.packagingSpec ?? '').trim();
    final specPart = spec.isNotEmpty ? ' ($spec)' : '';
    final lowerUnit = detectedUnit.toLowerCase().trim();
    final isPill = lowerUnit == 'viên' ||
        lowerUnit == 'vien' ||
        lowerUnit == 'tab' ||
        lowerUnit == 'tablet' ||
        lowerUnit == 'cap' ||
        lowerUnit == 'capsule';
    final isSachet = lowerUnit == 'gói' ||
        lowerUnit == 'goi' ||
        lowerUnit == 'sachet';
    final isAmpoule = lowerUnit == 'ống' ||
        lowerUnit == 'ong' ||
        lowerUnit == 'amp' ||
        lowerUnit == 'ampoule';

    if ((isPill || isSachet || isAmpoule) &&
        (suggestion.unitsPerPack ?? 0) > 0) {
      final smallLabel = isSachet
          ? 'gói'
          : isAmpoule
              ? 'ống'
              : 'viên';
      return 'Đã quy đổi tự động: $detectedQty $detectedUnit ÷ '
          '${suggestion.unitsPerPack} $smallLabel/$targetUnit$specPart → '
          'Đề xuất $convertedQuantity $targetUnit';
    }
    if ((lowerUnit == 'vỉ' || lowerUnit == 'vi') &&
        (suggestion.blistersPerPack ?? 0) > 0) {
      return 'Đã quy đổi tự động: $detectedQty $detectedUnit ÷ '
          '${suggestion.blistersPerPack} vỉ/$targetUnit$specPart → '
          'Đề xuất $convertedQuantity $targetUnit';
    }
    return 'Đã quy đổi tự động: $detectedQty $detectedUnit$specPart → '
        'Đề xuất $convertedQuantity $targetUnit (vui lòng kiểm tra lại)';
  }

  // -------------------------------------------------------------------------
  // Xác nhận & tạo đơn (mục 48, mục 13)
  // -------------------------------------------------------------------------

  /// Gửi lựa chọn của người dùng lên backend để xác nhận.
  ///
  /// Bắt buộc có bước này dù match_score = 1.0 (mục 48): AI chỉ đọc đơn,
  /// người dùng mới là người quyết định.
  Future<bool> confirm() async {
    final generation = _sessionGeneration;
    final prescription = _prescription;
    if (prescription == null) return false;
    if (reviewItems.any(
      (item) =>
          !item.isRejected &&
          item.medicineId != null &&
          item.effectiveQuantity <= 0,
    )) {
      _error = 'Cần đối chiếu và nhập số lượng cấp cho từng thuốc';
      notifyListeners();
      return false;
    }

    _isConfirming = true;
    _error = null;
    notifyListeners();

    try {
      final payload = [
        for (final item in reviewItems)
          ConfirmItemPayload(
            itemId: item.id,
            medicineId: item.isRejected ? null : item.medicineId,
            quantity: item.isRejected ? 0 : item.effectiveQuantity,
          ),
      ];

      final result = await _api.confirm(
        prescriptionId: prescription.id,
        items: payload,
      );
      if (generation != _sessionGeneration) return false;
      _prescription = result;
      _edits.clear();
      _isConfirming = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (generation != _sessionGeneration) return false;
      _error = e.message;
      _isConfirming = false;
      notifyListeners();
      return false;
    }
  }

  /// Tạo draft order từ đơn thuốc đã xác nhận (mục 13).
  Future<Order?> createOrder({String? shippingAddress}) async {
    final generation = _sessionGeneration;
    final prescription = _prescription;
    if (prescription == null) return null;

    _isCreatingOrder = true;
    _error = null;
    notifyListeners();

    try {
      final order = await _api.createOrder(
        prescription.id,
        shippingAddress: shippingAddress,
      );
      if (generation != _sessionGeneration) return null;
      _isCreatingOrder = false;
      notifyListeners();
      return order;
    } on ApiException catch (e) {
      if (generation != _sessionGeneration) return null;
      _error = e.message;
      _isCreatingOrder = false;
      notifyListeners();
      return null;
    }
  }

  /// Tải danh sách đơn thuốc của người dùng.
  Future<List<Prescription>> listPrescriptions() async {
    return _api.list();
  }

  /// Nạp sẵn kết quả scan mà không gọi mạng — chỉ dùng cho unit test.
  @visibleForTesting
  void seedPrescriptionForTest(
    Prescription prescription, {
    Uint8List? previewBytes,
  }) {
    _prescription = prescription;
    _lastUploadedBytes = previewBytes;
    _stage = ScanStage.reviewing;
    _edits.clear();
    notifyListeners();
  }
}
