/// Models phía app, ánh xạ từ JSON của Core Backend.
///
/// Mọi field có kiểm tra kiểu và giá trị mặc định hợp lý: dữ liệu từ mạng
/// không đáng tin hoàn toàn, thiếu field không được làm sập app.
library;

import '../../core/config/app_config.dart';

/// Chế độ demo: cho phép mua trực tuyến mọi thuốc còn hàng,
/// không cần chờ kiểm định phân loại hay phê duyệt trước.
bool _canPurchaseClassificationOnline(
  String saleClassification,
  bool onlineSaleAllowed,
  int stock,
) => stock > 0;

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.address,
    this.role = 'USER',
  });

  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final String? address;
  final String role;

  bool get isAdmin => role == 'ADMIN';
  bool get isPharmacist => role == 'PHARMACIST';

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: _asInt(json['id']),
    fullName: json['full_name']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    phone: json['phone']?.toString(),
    address: json['address']?.toString(),
    role: json['role']?.toString() ?? 'USER',
  );
}

class MedicineCategory {
  const MedicineCategory({
    required this.id,
    required this.name,
    this.description,
    this.medicineCount = 0,
  });

  final int id;
  final String name;
  final String? description;
  final int medicineCount;

  factory MedicineCategory.fromJson(Map<String, dynamic> json) =>
      MedicineCategory(
        id: _asInt(json['id']),
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString(),
        medicineCount: _asInt(json['medicine_count']),
      );
}

/// Buyer-specific preview; purchase endpoints always recheck this policy.
class PurchaseEligibility {
  const PurchaseEligibility({
    required this.canPurchase,
    required this.unit,
    required this.purchaseLimitEnabled,
    required this.alreadyPurchased,
    this.reasonCode,
    this.message,
    this.maxQuantity,
    this.periodDays,
    this.remainingQuantity,
    this.nextEligibleLocalAt,
  });

  final bool canPurchase;
  final String unit;
  final bool purchaseLimitEnabled;
  final int alreadyPurchased;
  final String? reasonCode;
  final String? message;
  final int? maxQuantity;
  final int? periodDays;
  final int? remainingQuantity;
  final String? nextEligibleLocalAt;

  factory PurchaseEligibility.fromJson(Map<String, dynamic> json) =>
      PurchaseEligibility(
        canPurchase: json['can_purchase'] == true,
        unit: json['unit']?.toString() ?? '',
        purchaseLimitEnabled: json['purchase_limit_enabled'] == true ||
            json['purchase_limit_enabled'] == 1,
        alreadyPurchased: _asInt(json['already_purchased']),
        reasonCode: json['reason_code']?.toString(),
        message: json['message']?.toString(),
        maxQuantity: json['max_quantity'] == null
            ? null
            : _asInt(json['max_quantity']),
        periodDays: json['period_days'] == null
            ? null
            : _asInt(json['period_days']),
        remainingQuantity: json['remaining_quantity'] == null
            ? null
            : _asInt(json['remaining_quantity']),
        nextEligibleLocalAt: json['next_eligible_local_at']?.toString(),
      );
}

class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.genericName,
    this.brandName,
    this.dosage,
    this.unit = 'Hộp',
    this.description,
    this.imageUrl,
    this.isActive = true,
    this.categoryId,
    this.categoryName,
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
    this.purchaseLimitEnabled = false,
    this.maxPurchaseQuantity,
    this.purchaseLimitDays,
    this.restrictionReason,
    this.dosageForm,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
  });

  final int id;
  final String name;
  final double price;
  final int stock;
  final String? genericName;
  final String? brandName;
  final String? dosage;
  final String unit;
  final String? description;
  final String? imageUrl;
  final bool isActive;
  final int? categoryId;
  final String? categoryName;
  final String saleClassification;
  final bool onlineSaleAllowed;
  final bool purchaseLimitEnabled;
  final int? maxPurchaseQuantity;
  final int? purchaseLimitDays;
  final String? restrictionReason;
  final String? dosageForm;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;

  /// Chỉ hiển thị lý do có thể đọc được; mã nội bộ vẫn ở dữ liệu API.
  String? get customerRestrictionReason {
    final value = restrictionReason?.trim();
    if (value == null || value.isEmpty ||
        RegExp(r'^[A-Z0-9_:-]+$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  bool get inStock => stock > 0;
  bool get canPurchaseOnline =>
      _canPurchaseClassificationOnline(saleClassification, onlineSaleAllowed, stock);

  /// Kho không đủ số lượng yêu cầu (mục 49).
  bool exceedsStock(int quantity) => quantity > stock;

  /// Tên hiển thị gọn: "Paracetamol Stella 500mg".
  String get displayName {
    if (dosage == null || dosage!.isEmpty) return name;
    return name.contains(dosage!) ? name : '$name $dosage';
  }

  factory Medicine.fromJson(Map<String, dynamic> json) => Medicine(
    id: _asInt(json['id'] ?? json['medicine_id']),
    name: (json['name'] ?? json['medicine_name'])?.toString() ?? '',
    price: _asDouble(json['price']),
    stock: _asInt(json['stock_quantity'] ?? json['stock'] ?? json['quantity']),
    genericName: json['generic_name']?.toString(),
    brandName: json['brand_name']?.toString(),
    dosage: json['dosage']?.toString(),
    unit: json['unit']?.toString() ?? 'Hộp',
    description: json['description']?.toString(),
    imageUrl: AppConfig.resolveImageUrl(json['image_url']?.toString()),
    isActive: json['is_active'] == null
        ? true
        : (json['is_active'] == true || json['is_active'] == 1),
    categoryId: json['category_id'] == null
        ? null
        : _asInt(json['category_id']),
    categoryName: json['category_name']?.toString(),
    saleClassification:
        (json['sale_classification'] ?? json['prescription_type'])
                ?.toString() ??
            'UNKNOWN',
    onlineSaleAllowed: json['online_sale_allowed'] == true ||
        json['online_sale_allowed'] == 1,
    purchaseLimitEnabled: json['purchase_limit_enabled'] == true ||
        json['purchase_limit_enabled'] == 1,
    maxPurchaseQuantity: json['max_purchase_quantity'] == null
        ? null
        : _asInt(json['max_purchase_quantity']),
    purchaseLimitDays: json['purchase_limit_days'] == null
        ? null
        : _asInt(json['purchase_limit_days']),
    restrictionReason: json['restriction_reason']?.toString(),
    dosageForm: json['dosage_form']?.toString(),
    packagingSpec: json['packaging_spec']?.toString(),
    unitsPerPack: json['units_per_pack'] == null
        ? null
        : _asInt(json['units_per_pack']),
    blistersPerPack: json['blisters_per_pack'] == null
        ? null
        : _asInt(json['blisters_per_pack']),
  );
}

class CartItem {
  const CartItem({
    required this.id,
    required this.medicineId,
    required this.name,
    required this.quantity,
    required this.price,
    required this.stock,
    this.unit = 'Hộp',
    this.imageUrl,
  });

  final int id;
  final int medicineId;
  final String name;
  final int quantity;
  final double price;
  final int stock;
  final String unit;
  final String? imageUrl;

  double get totalPrice => price * quantity;

  /// Số lượng trong giỏ vượt tồn kho — backend cũng sẽ chặn khi checkout.
  bool get exceedsStock => quantity > stock;

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    id: _asInt(json['id']),
    medicineId: _asInt(json['medicine_id']),
    name: json['name']?.toString() ?? '',
    quantity: _asInt(json['quantity'], fallback: 1),
    price: _asDouble(json['price']),
    stock: _asInt(json['stock']),
    unit: json['unit']?.toString() ?? 'Hộp',
    imageUrl: AppConfig.resolveImageUrl(json['image_url']?.toString()),
  );
}

class Cart {
  const Cart({this.items = const [], this.totalItems = 0, this.totalPrice = 0});

  final List<CartItem> items;
  final int totalItems;
  final double totalPrice;

  bool get isEmpty => items.isEmpty;

  /// Có sản phẩm nào vượt tồn kho không -> cảnh báo trước khi checkout.
  bool get hasStockIssue => items.any((item) => item.exceedsStock);

  factory Cart.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return Cart(
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(CartItem.fromJson)
                .toList()
          : const [],
      totalItems: _asInt(json['total_items']),
      totalPrice: _asDouble(json['total_price']),
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.medicineName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.medicineId,
    this.imageUrl,
  });

  final int id;
  final String medicineName;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final int? medicineId;
  final String? imageUrl;

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    id: _asInt(json['id']),
    medicineName: json['medicine_name']?.toString() ?? '',
    quantity: _asInt(json['quantity'], fallback: 1),
    unitPrice: _asDouble(json['unit_price']),
    totalPrice: _asDouble(json['total_price']),
    medicineId: json['medicine_id'] == null
        ? null
        : _asInt(json['medicine_id']),
    imageUrl: AppConfig.resolveImageUrl(
      (json['image_url'] ?? json['medicine_image_url'])?.toString(),
    ),
  );
}

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.totalAmount,
    required this.createdAt,
    this.orderNo = '',
    this.source = '',
    this.recipientName,
    this.recipientPhone,
    this.shippingAddress,
    this.prescriptionId,
    this.paymentStatus,
    this.paymentMethod,
    this.transactionCode,
    this.qrPaymentUrl,
    this.issueStatus = issueNone,
    this.issueReportText,
    this.issueReportedAt,
    this.customerName,
    this.items = const [],
  });

  final int id;
  final String orderNo;
  final String status;
  final double totalAmount;
  final String createdAt;
  final String source;
  final String? recipientName;
  final String? recipientPhone;
  final String? shippingAddress;
  final int? prescriptionId;
  final String? paymentStatus;
  final String? paymentMethod;
  final String? transactionCode;
  final String? qrPaymentUrl;
  final String issueStatus;
  final String? issueReportText;
  final String? issueReportedAt;
  final String? customerName;
  final List<OrderItem> items;

  static const String statusDraft = 'DRAFT';
  static const String statusPendingPayment = 'PENDING_PAYMENT';
  static const String statusPendingConfirmation = 'PENDING_CONFIRMATION';
  static const String statusPreparing = 'PREPARING';
  static const String statusShipping = 'SHIPPING';
  static const String statusDelivered = 'DELIVERED';
  static const String statusCancelled = 'CANCELLED';

  static const String issueNone = 'NONE';
  static const String issueOpen = 'OPEN';
  static const String issueResolved = 'RESOLVED';

  static String normalizeStatus(String? raw) => switch (raw) {
    'PAID' => statusPendingConfirmation,
    'PROCESSING' => statusPreparing,
    'COMPLETED' => statusDelivered,
    null => statusDraft,
    _ => raw,
  };

  bool get isDraft => status == statusDraft;
  bool get isPendingPayment => status == statusPendingPayment;
  bool get isPendingConfirmation => status == statusPendingConfirmation;
  bool get isPreparing => status == statusPreparing;
  bool get isShipping => status == statusShipping;
  bool get isDelivered => status == statusDelivered;
  bool get isCancelled => status == statusCancelled;

  bool get isCod => paymentMethod?.toUpperCase() == 'COD';
  bool get isQr => paymentMethod?.toUpperCase() == 'QR';

  /// Có thể thanh toán được không (chỉ áp dụng khi đơn đang chờ thanh toán).
  bool get canPay => status == statusPendingPayment;

  /// Cho phép huỷ khi là đơn nháp, chờ thanh toán, hoặc đơn COD chưa xác nhận.
  bool get canCancel =>
      isDraft || isPendingPayment || (isPendingConfirmation && isCod);

  bool get hasOpenIssue => issueStatus == issueOpen;
  bool get hasResolvedIssue => issueStatus == issueResolved;
  bool get canReportIssue => isDelivered && issueStatus == issueNone;

  /// Vị trí trong thanh tiến trình 4 bước kiểu Shopee (-1 nếu chưa vào luồng xử lý).
  int get trackingStepIndex => switch (status) {
    statusPendingConfirmation => 0,
    statusPreparing => 1,
    statusShipping => 2,
    statusDelivered => 3,
    _ => -1,
  };

  /// Đơn đến từ AI prescription hay từ giỏ hàng.
  bool get fromPrescription => prescriptionId != null;

  String get statusLabel => switch (status) {
    statusDraft => 'Nháp',
    statusPendingPayment => 'Chờ thanh toán',
    statusPendingConfirmation => 'Chờ xác nhận',
    statusPreparing => 'Chờ lấy hàng',
    statusShipping => 'Chờ giao hàng',
    statusDelivered => 'Đã giao',
    statusCancelled => 'Đã huỷ',
    _ => status,
  };

  String? get paymentStatusLabel => switch (paymentStatus) {
    'SUCCESS' => 'Thành công',
    'PENDING' => 'Chờ thanh toán',
    'FAILED' => 'Thất bại',
    null => null,
    _ => 'Không xác định',
  };

  String? get paymentMethodLabel => switch (paymentMethod?.toUpperCase()) {
    'QR' => 'Thanh toán qua mã QR',
    'COD' => 'Thanh toán khi nhận hàng (COD)',
    'MOCK' => 'Thanh toán giả lập',
    null => null,
    _ => paymentMethod,
  };

  factory Order.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return Order(
      id: _asInt(json['id']),
      orderNo: json['order_no']?.toString() ?? '',
      status: normalizeStatus(json['status']?.toString()),
      totalAmount: _asDouble(json['total_amount']),
      createdAt: json['created_at']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      recipientName: json['recipient_name']?.toString(),
      recipientPhone: json['recipient_phone']?.toString(),
      shippingAddress: json['shipping_address']?.toString(),
      prescriptionId: json['prescription_id'] == null
          ? null
          : _asInt(json['prescription_id']),
      paymentStatus: json['payment_status']?.toString(),
      paymentMethod: json['payment_method']?.toString(),
      transactionCode: json['transaction_code']?.toString(),
      qrPaymentUrl: json['qr_payment_url']?.toString(),
      issueStatus: json['issue_status']?.toString() ?? issueNone,
      issueReportText: json['issue_report_text']?.toString(),
      issueReportedAt: json['issue_reported_at']?.toString(),
      customerName: json['customer_name']?.toString(),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(OrderItem.fromJson)
                .toList()
          : const [],
    );
  }
}

/// Sản phẩm AI gợi ý khi dòng thuốc không khớp chính xác (mục 12).
class MedicineSuggestion {
  const MedicineSuggestion({
    required this.medicineId,
    required this.name,
    required this.price,
    required this.stock,
    this.matchScore = 0,
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
    this.genericName,
    this.dosage,
    this.unit,
    this.matchType,
    this.matchLabel,
    this.matchedIngredientsCount,
    this.totalIngredientsCount,
    this.unitMismatch = false,
    this.unitWarning,
    this.safetyNotice,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
    this.suggestedConvertedQuantity,
  });

  final int medicineId;
  final String name;
  final double price;
  final int stock;
  final double matchScore;
  final String saleClassification;
  final bool onlineSaleAllowed;
  final String? genericName;
  final String? dosage;
  final String? unit;
  final String? matchType;
  final String? matchLabel;
  final int? matchedIngredientsCount;
  final int? totalIngredientsCount;
  final bool unitMismatch;
  final String? unitWarning;
  final String? safetyNotice;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;
  final int? suggestedConvertedQuantity;

  bool get isSameIngredient => matchType == 'SAME_INGREDIENT';
  bool get isPartialIngredient => matchType == 'PARTIAL_INGREDIENT';
  bool get isIngredientMatch => isSameIngredient || isPartialIngredient;

  bool get canPurchaseOnline =>
      _canPurchaseClassificationOnline(saleClassification, onlineSaleAllowed, stock);

  factory MedicineSuggestion.fromJson(Map<String, dynamic> json) =>
      MedicineSuggestion(
        medicineId: _asInt(json['medicine_id']),
        name: json['name']?.toString() ?? '',
        price: _asDouble(json['price']),
        stock: _asInt(json['stock']),
        matchScore: _asDouble(json['match_score']),
        saleClassification:
            json['sale_classification']?.toString() ?? 'UNKNOWN',
        onlineSaleAllowed: json['online_sale_allowed'] == true ||
            json['online_sale_allowed'] == 1,
        genericName: json['generic_name']?.toString(),
        dosage: json['dosage']?.toString(),
        unit: json['unit']?.toString(),
        matchType: json['match_type']?.toString(),
        matchLabel: json['match_label']?.toString(),
        matchedIngredientsCount: json['matched_ingredients_count'] == null
            ? null
            : _asInt(json['matched_ingredients_count']),
        totalIngredientsCount: json['total_ingredients_count'] == null
            ? null
            : _asInt(json['total_ingredients_count']),
        unitMismatch:
            json['unit_mismatch'] == true || json['unit_mismatch'] == 1,
        unitWarning: json['unit_warning']?.toString(),
        safetyNotice: json['safety_notice']?.toString(),
        packagingSpec: json['packaging_spec']?.toString(),
        unitsPerPack: json['units_per_pack'] == null
            ? null
            : _asInt(json['units_per_pack']),
        blistersPerPack: json['blisters_per_pack'] == null
            ? null
            : _asInt(json['blisters_per_pack']),
        suggestedConvertedQuantity: json['suggested_converted_quantity'] == null
            ? null
            : _asInt(json['suggested_converted_quantity']),
      );
}

/// Một dòng trong kết quả quét đơn thuốc (mục 12, mục 22).
class PrescriptionItem {
  const PrescriptionItem({
    required this.id,
    required this.detectedName,
    required this.detectedQuantity,
    this.confirmedQuantity,
    this.status = 'NOT_FOUND',
    this.medicineId,
    this.medicineName,
    this.price,
    this.stock,
    this.unit,
    this.imageUrl,
    this.matchScore,
    this.exceedsStock = false,
    this.suggestions = const [],
    this.rawText,
    this.detectedStrength,
    this.detectedUnit,
    this.warnings = const [],
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
    this.unitMismatch = false,
    this.unitWarning,
    this.suggestionNotice,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
    this.suggestedConvertedQuantity,
    this.conversionNotice,
  });

  final int id;

  /// Tên AI đọc được từ đơn.
  final String detectedName;
  final int? detectedQuantity;

  /// Số lượng sau khi người dùng chỉnh.
  final int? confirmedQuantity;

  /// MATCHED | PARTIAL_MATCH | NOT_FOUND | CONFIRMED | REJECTED
  final String status;

  final int? medicineId;
  final String? medicineName;
  final double? price;
  final int? stock;
  final String? unit;
  final String? imageUrl;
  final double? matchScore;

  /// Kho không đủ số lượng yêu cầu (mục 49).
  final bool exceedsStock;

  final List<MedicineSuggestion> suggestions;
  final String? rawText;
  final String? detectedStrength;
  final String? detectedUnit;
  final List<String> warnings;
  final String saleClassification;
  final bool onlineSaleAllowed;
  final bool unitMismatch;
  final String? unitWarning;
  final String? suggestionNotice;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;
  final int? suggestedConvertedQuantity;
  final String? conversionNotice;

  bool get hasIngredientSuggestions =>
      suggestions.any((s) => s.isIngredientMatch);

  bool get canPurchaseOnline => _canPurchaseClassificationOnline(
    saleClassification,
    onlineSaleAllowed,
    stock ?? 0,
  );

  /// Đã khớp được thuốc trong kho hay chưa.
  bool get isMatched =>
      medicineId != null &&
      (status == 'MATCHED' ||
          status == 'PARTIAL_MATCH' ||
          status == 'CONFIRMED');

  /// Thuốc khớp trực tiếp sản phẩm trong kho (không phải chỉ cùng hoạt chất),
  /// đang chờ người dùng chạm xác nhận quy đổi đơn vị.
  bool get hasDirectCatalogMatch =>
      !isMatched &&
      !isRejected &&
      status == 'PARTIAL_MATCH' &&
      suggestions.any((s) => !s.isIngredientMatch);

  /// Có sẵn sản phẩm khớp trong kho (đã chọn sẵn hoặc chờ xác nhận quy đổi).
  bool get isFoundInStock =>
      !isRejected &&
      ((isMatched && !exceedsStock) ||
          (status == 'PARTIAL_MATCH' &&
              suggestions.any((s) => !s.isIngredientMatch && s.stock > 0)));

  /// Người dùng đã bỏ dòng này.
  bool get isRejected => status == 'REJECTED';

  /// Dòng cần người dùng chọn sản phẩm thay thế.
  bool get needsChoice => !isMatched && !isRejected;

  bool get hasKnownQuantity =>
      confirmedQuantity != null || detectedQuantity != null;

  int get effectiveQuantity => confirmedQuantity ?? detectedQuantity ?? 0;

  double get lineTotal => (price ?? 0) * effectiveQuantity;

  PrescriptionItem copyWith({
    int? confirmedQuantity,
    int? medicineId,
    bool clearMedicine = false,
    String? status,
    double? price,
    int? stock,
    String? unit,
    String? saleClassification,
    bool? onlineSaleAllowed,
    bool? unitMismatch,
    String? unitWarning,
    String? suggestionNotice,
    String? packagingSpec,
    int? unitsPerPack,
    int? blistersPerPack,
    int? suggestedConvertedQuantity,
    String? conversionNotice,
  }) => PrescriptionItem(
    id: id,
    detectedName: detectedName,
    detectedQuantity: detectedQuantity,
    confirmedQuantity: confirmedQuantity ?? this.confirmedQuantity,
    status: status ?? this.status,
    medicineId: clearMedicine ? null : (medicineId ?? this.medicineId),
    medicineName: clearMedicine ? null : medicineName,
    price: price ?? this.price,
    stock: stock ?? this.stock,
    unit: unit ?? this.unit,
    imageUrl: imageUrl,
    matchScore: matchScore,
    exceedsStock: exceedsStock,
    suggestions: suggestions,
    rawText: rawText,
    detectedStrength: detectedStrength,
    detectedUnit: detectedUnit,
    warnings: warnings,
    saleClassification: clearMedicine
        ? 'UNKNOWN'
        : (saleClassification ?? this.saleClassification),
    onlineSaleAllowed: clearMedicine
        ? false
        : (onlineSaleAllowed ?? this.onlineSaleAllowed),
    unitMismatch: clearMedicine ? false : (unitMismatch ?? this.unitMismatch),
    unitWarning: clearMedicine ? null : (unitWarning ?? this.unitWarning),
    suggestionNotice: suggestionNotice ?? this.suggestionNotice,
    packagingSpec: clearMedicine ? null : (packagingSpec ?? this.packagingSpec),
    unitsPerPack: clearMedicine ? null : (unitsPerPack ?? this.unitsPerPack),
    blistersPerPack:
        clearMedicine ? null : (blistersPerPack ?? this.blistersPerPack),
    suggestedConvertedQuantity: clearMedicine
        ? null
        : (suggestedConvertedQuantity ?? this.suggestedConvertedQuantity),
    conversionNotice:
        clearMedicine ? null : (conversionNotice ?? this.conversionNotice),
  );

  factory PrescriptionItem.fromJson(Map<String, dynamic> json) {
    final rawSuggestions = json['suggestions'];
    return PrescriptionItem(
      id: _asInt(json['id']),
      detectedName: json['detected_name']?.toString() ?? '',
      detectedQuantity: json['detected_quantity'] == null
          ? null
          : _asInt(json['detected_quantity']),
      confirmedQuantity: json['confirmed_quantity'] == null
          ? null
          : _asInt(json['confirmed_quantity']),
      status: json['status']?.toString() ?? 'NOT_FOUND',
      medicineId: json['medicine_id'] == null
          ? null
          : _asInt(json['medicine_id']),
      medicineName: json['medicine_name']?.toString(),
      price: json['price'] == null ? null : _asDouble(json['price']),
      stock: json['stock'] == null ? null : _asInt(json['stock']),
      unit: json['unit']?.toString(),
      imageUrl: AppConfig.resolveImageUrl(json['image_url']?.toString()),
      matchScore: json['match_score'] == null
          ? null
          : _asDouble(json['match_score']),
      exceedsStock: json['exceeds_stock'] == true,
      suggestions: rawSuggestions is List
          ? rawSuggestions
                .whereType<Map<String, dynamic>>()
                .map(MedicineSuggestion.fromJson)
                .toList()
          : const [],
      rawText: json['raw_text']?.toString(),
      detectedStrength: json['detected_strength']?.toString(),
      detectedUnit: json['detected_unit']?.toString(),
      warnings: json['warnings'] is List
          ? List<String>.from(json['warnings'] as List)
          : const [],
      saleClassification:
          json['sale_classification']?.toString() ?? 'UNKNOWN',
      onlineSaleAllowed: json['online_sale_allowed'] == true ||
          json['online_sale_allowed'] == 1,
      unitMismatch:
          json['unit_mismatch'] == true || json['unit_mismatch'] == 1,
      unitWarning: json['unit_warning']?.toString(),
      suggestionNotice: json['suggestion_notice']?.toString(),
      packagingSpec: json['packaging_spec']?.toString(),
      unitsPerPack: json['units_per_pack'] == null
          ? null
          : _asInt(json['units_per_pack']),
      blistersPerPack: json['blisters_per_pack'] == null
          ? null
          : _asInt(json['blisters_per_pack']),
      suggestedConvertedQuantity: json['suggested_converted_quantity'] == null
          ? null
          : _asInt(json['suggested_converted_quantity']),
    );
  }
}

/// Kết quả quét một đơn thuốc (mục 21, mục 13).
class Prescription {
  const Prescription({
    required this.id,
    required this.status,
    required this.estimatedTotal,
    this.prescriptionNo = '',
    this.imageUrl,
    this.errorMessage,
    this.createdAt = '',
    this.matchedCount = 0,
    this.inStockCount = 0,
    this.availableCount = 0,
    this.items = const [],
    this.reviewStatus = 'PENDING_REVIEW',
    this.contentVersion = 1,
  });

  final int id;
  final String prescriptionNo;

  /// UPLOADED | PROCESSING | PROCESSED | CONFIRMED | FAILED
  final String status;

  final double estimatedTotal;
  final String? imageUrl;
  final String? errorMessage;
  final String createdAt;

  /// Số dòng khớp được và còn hàng.
  final int matchedCount;

  /// Số dòng đã tìm thấy trong kho (kể cả dòng lệch đơn vị chờ xác nhận quy đổi).
  final int inStockCount;

  /// Tổng số dòng người dùng chưa bỏ.
  final int availableCount;

  int get displayInStockCount => items.isNotEmpty
      ? items.where((item) => item.isFoundInStock).length
      : (inStockCount > 0 ? inStockCount : matchedCount);

  final List<PrescriptionItem> items;
  final String reviewStatus;
  final int contentVersion;

  bool get isProcessing => status == 'PROCESSING';
  bool get isProcessed => status == 'PROCESSED';
  bool get isConfirmed => status == 'CONFIRMED';
  bool get isFailed => status == 'FAILED';

  /// Đơn chỉ khớp được một phần -> cần người dùng xử lý phần còn lại (mục 12).
  bool get hasUnmatchedItems =>
      items.any((item) => item.needsChoice || item.exceedsStock);

  /// Có dòng nào dùng được để tạo đơn không.
  bool get canCreateOrder =>
      items.any((item) => item.isMatched && !item.exceedsStock);

  /// Có gì cần báo cho người dùng biết trước khi xác nhận.
  bool get hasWarnings => items.any(
    (item) =>
        item.exceedsStock ||
        (item.matchScore != null && item.matchScore! < 0.9 && item.isMatched),
  );

  String get statusLabel => switch (status) {
    'UPLOADED' => 'Đã tải lên',
    'PROCESSING' => 'Đang xử lý',
    'PROCESSED' => 'Đã nhận diện',
    'CONFIRMED' => 'Đã xác nhận',
    'FAILED' => 'Thất bại',
    _ => status,
  };

  factory Prescription.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return Prescription(
      id: _asInt(json['id'] ?? json['prescription_id']),
      prescriptionNo: json['prescription_no']?.toString() ?? '',
      status: json['status']?.toString() ?? 'UPLOADED',
      estimatedTotal: _asDouble(json['estimated_total']),
      imageUrl: AppConfig.resolveImageUrl(json['image_url']?.toString()),
      errorMessage: json['error_message']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
      matchedCount: _asInt(json['matched_count']),
      inStockCount: _asInt(json['in_stock_count']),
      availableCount: _asInt(json['available_count']),
      reviewStatus: json['review_status']?.toString() ?? 'PENDING_REVIEW',
      contentVersion: _asInt(json['content_version'], fallback: 1),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(PrescriptionItem.fromJson)
                .toList()
          : const [],
    );
  }
}

// ---------------------------------------------------------------------------
// Helper chuyển kiểu an toàn
// ---------------------------------------------------------------------------

int _asInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double _asDouble(Object? value, {double fallback = 0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}
