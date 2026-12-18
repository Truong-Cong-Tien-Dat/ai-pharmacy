/// Chuyển đổi Row của MySQL -> model Dart.
library;

import 'enums.dart';

class Medicine {
  const Medicine({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.genericName,
    required this.brandName,
    required this.dosage,
    required this.unit,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.stock,
    required this.isActive,
    this.categoryName,
    this.saleClassification = 'UNKNOWN',
    this.dosageForm,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
    this.onlineSaleAllowed = false,
    this.purchaseLimitEnabled = false,
    this.maxPurchaseQuantity,
    this.purchaseLimitDays,
    this.restrictionReason,
  });

  factory Medicine.fromRow(Map<String, dynamic> row) {
    return Medicine(
      id: row['id'] as int,
      categoryId: row['category_id'] as int?,
      name: row['name'] as String,
      genericName: row['generic_name'] as String?,
      brandName: row['brand_name'] as String?,
      dosage: row['dosage'] as String?,
      unit: row['unit'] as String? ?? 'Hộp',
      description: row['description'] as String?,
      price: _toDouble(row['price']),
      imageUrl: row['image_url'] as String?,
      stock: (row['stock'] as int?) ?? 0,
      isActive: ((row['is_active'] as int?) ?? 1) == 1,
      categoryName: row['category_name'] as String?,
      saleClassification: row['sale_classification'] as String? ?? 'UNKNOWN',
      dosageForm: row['dosage_form'] as String?,
      packagingSpec: row['packaging_spec'] as String?,
      unitsPerPack: (row['units_per_pack'] as num?)?.toInt(),
      blistersPerPack: (row['blisters_per_pack'] as num?)?.toInt(),
      onlineSaleAllowed: (row['online_sale_allowed'] as num?)?.toInt() == 1,
      purchaseLimitEnabled:
          (row['purchase_limit_enabled'] as num?)?.toInt() == 1,
      maxPurchaseQuantity: (row['max_purchase_quantity'] as num?)?.toInt(),
      purchaseLimitDays: (row['purchase_limit_days'] as num?)?.toInt(),
      restrictionReason: row['restriction_reason'] as String?,
    );
  }

  final int id;
  final int? categoryId;
  final String name;
  final String? genericName;
  final String? brandName;
  final String? dosage;
  final String unit;
  final String? description;
  final double price;
  final String? imageUrl;
  final int stock;
  final bool isActive;
  final String? categoryName;
  final String saleClassification;
  final String? dosageForm;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;
  final bool onlineSaleAllowed;
  final bool purchaseLimitEnabled;
  final int? maxPurchaseQuantity;
  final int? purchaseLimitDays;
  final String? restrictionReason;

  Map<String, dynamic> toJson() => {
    'id': id,
    'category_id': categoryId,
    'category_name': categoryName,
    'name': name,
    'generic_name': genericName,
    'brand_name': brandName,
    'dosage': dosage,
    'unit': unit,
    'description': description,
    'price': price,
    'image_url': imageUrl,
    'stock': stock,
    'stock_quantity': stock,
    'in_stock': stock > 0,
    'is_active': isActive,
    'sale_classification': saleClassification,
    'prescription_type': saleClassification,
    'dosage_form': dosageForm,
    'packaging_spec': packagingSpec,
    'units_per_pack': unitsPerPack,
    'blisters_per_pack': blistersPerPack,
    'online_sale_allowed': onlineSaleAllowed,
    'purchase_limit_enabled': purchaseLimitEnabled,
    'max_purchase_quantity': maxPurchaseQuantity,
    'purchase_limit_days': purchaseLimitDays,
    'restriction_reason': restrictionReason,
  };
}

class MedicineCategory {
  const MedicineCategory({
    required this.id,
    required this.name,
    required this.description,
    this.medicineCount = 0,
  });

  factory MedicineCategory.fromRow(Map<String, dynamic> row) =>
      MedicineCategory(
        id: row['id'] as int,
        name: row['name'] as String,
        description: row['description'] as String?,
        medicineCount: (row['medicine_count'] as int?) ?? 0,
      );

  final int id;
  final String name;
  final String? description;
  final int medicineCount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'medicine_count': medicineCount,
  };
}

class CartItem {
  const CartItem({
    required this.id,
    required this.medicineId,
    required this.name,
    required this.imageUrl,
    required this.quantity,
    required this.price,
    required this.stock,
    required this.unit,
  });

  factory CartItem.fromRow(Map<String, dynamic> row) => CartItem(
    id: row['id'] as int,
    medicineId: row['medicine_id'] as int,
    name: row['name'] as String,
    imageUrl: row['image_url'] as String?,
    quantity: row['quantity'] as int,
    price: _toDouble(row['price']),
    stock: (row['stock'] as int?) ?? 0,
    unit: row['unit'] as String? ?? 'Hộp',
  );

  final int id;
  final int medicineId;
  final String name;
  final String? imageUrl;
  final int quantity;
  final double price;
  final int stock;
  final String unit;

  double get totalPrice => price * quantity;

  Map<String, dynamic> toJson() => {
    'id': id,
    'medicine_id': medicineId,
    'name': name,
    'image_url': imageUrl,
    'quantity': quantity,
    'price': price,
    'unit': unit,
    'stock': stock,
    'total_price': totalPrice,
    'exceeds_stock': quantity > stock,
  };
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.medicineId,
    required this.medicineName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.imageUrl,
  });

  factory OrderItem.fromRow(Map<String, dynamic> row) => OrderItem(
    id: row['id'] as int,
    medicineId: row['medicine_id'] as int?,
    medicineName: row['medicine_name'] as String,
    quantity: row['quantity'] as int,
    unitPrice: _toDouble(row['unit_price']),
    totalPrice: _toDouble(row['total_price']),
    imageUrl: row['image_url'] as String?,
  );

  final int id;
  final int? medicineId;
  final String medicineName;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final String? imageUrl;

  Map<String, dynamic> toJson() => {
    'id': id,
    'medicine_id': medicineId,
    'medicine_name': medicineName,
    'image_url': imageUrl,
    'quantity': quantity,
    'unit_price': unitPrice,
    'total_price': totalPrice,
  };
}

class Order {
  const Order({
    required this.id,
    required this.userId,
    required this.prescriptionId,
    required this.status,
    required this.totalAmount,
    this.recipientName,
    this.recipientPhone,
    required this.shippingAddress,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
    this.paymentStatus,
    this.paymentMethod,
    this.transactionCode,
    this.qrPaymentUrl,
    this.issueStatus = OrderIssueStatus.none,
    this.issueReportText,
    this.issueReportedAt,
    this.customerName,
  });

  factory Order.fromRow(
    Map<String, dynamic> row, {
    List<OrderItem> items = const [],
    String? qrPaymentUrl,
  }) {
    final rawPayment = row['payment_status'] as String?;
    return Order(
      id: row['id'] as int,
      userId: row['user_id'] as int,
      prescriptionId: row['prescription_id'] as int?,
      status: OrderStatus.fromValue(row['status'] as String?),
      totalAmount: _toDouble(row['total_amount']),
      recipientName: row['recipient_name'] as String?,
      recipientPhone: row['recipient_phone'] as String?,
      shippingAddress: row['shipping_address'] as String?,
      createdAt:
          (row['created_at'] as DateTime?)?.toIso8601String() ??
          row['created_at']?.toString() ??
          '',
      updatedAt:
          (row['updated_at'] as DateTime?)?.toIso8601String() ??
          row['updated_at']?.toString() ??
          '',
      items: items,
      paymentStatus: rawPayment == null
          ? null
          : PaymentStatus.values.firstWhere(
              (s) => s.value == rawPayment,
              orElse: () => PaymentStatus.pending,
            ),
      paymentMethod: row['payment_method'] as String?,
      transactionCode: row['transaction_code'] as String?,
      qrPaymentUrl: qrPaymentUrl,
      issueStatus: OrderIssueStatus.fromValue(row['issue_status'] as String?),
      issueReportText: row['issue_report_text'] as String?,
      issueReportedAt:
          (row['issue_reported_at'] as DateTime?)?.toIso8601String() ??
          row['issue_reported_at']?.toString(),
      customerName: row['full_name'] as String?,
    );
  }

  final int id;
  final int userId;
  final int? prescriptionId;
  final OrderStatus status;
  final double totalAmount;
  final String? recipientName;
  final String? recipientPhone;
  final String? shippingAddress;
  final String createdAt;
  final String updatedAt;
  final List<OrderItem> items;
  final PaymentStatus? paymentStatus;
  final String? paymentMethod;
  final String? transactionCode;
  final String? qrPaymentUrl;
  final OrderIssueStatus issueStatus;
  final String? issueReportText;
  final String? issueReportedAt;
  final String? customerName;

  String get orderNo => 'HD${id.toString().padLeft(6, '0')}';

  /// Đơn đến từ AI prescription hay từ giỏ hàng (mục 14).
  String get source => prescriptionId != null ? 'AI Prescription' : 'Cart';

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_no': orderNo,
    'user_id': userId,
    if (customerName != null) 'customer_name': customerName,
    'prescription_id': prescriptionId,
    'source': source,
    'status': status.value,
    'total_amount': totalAmount,
    'recipient_name': recipientName,
    'recipient_phone': recipientPhone,
    'shipping_address': shippingAddress,
    'payment_status': paymentStatus?.value,
    'payment_method': paymentMethod,
    'transaction_code': transactionCode,
    'qr_payment_url': qrPaymentUrl,
    'issue_status': issueStatus.value,
    'issue_report_text': issueReportText,
    'issue_reported_at': issueReportedAt,
    'items': items.map((e) => e.toJson()).toList(),
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}

class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.method,
    required this.amount,
    required this.status,
    required this.transactionCode,
    required this.createdAt,
  });

  factory Payment.fromRow(Map<String, dynamic> row) => Payment(
    id: row['id'] as int,
    orderId: row['order_id'] as int,
    method: row['method'] as String? ?? 'MOCK',
    amount: _toDouble(row['amount']),
    status: PaymentStatus.values.firstWhere(
      (s) => s.value == row['status'],
      orElse: () => PaymentStatus.pending,
    ),
    transactionCode: row['transaction_code'] as String?,
    createdAt: row['created_at']?.toString() ?? '',
  );

  final int id;
  final int orderId;
  final String method;
  final double amount;
  final PaymentStatus status;
  final String? transactionCode;
  final String createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_id': orderId,
    'method': method,
    'amount': amount,
    'status': status.value,
    'transaction_code': transactionCode,
    'created_at': createdAt,
  };
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.address,
    required this.role,
  });

  factory UserProfile.fromRow(Map<String, dynamic> row) => UserProfile(
    id: row['id'] as int,
    fullName: row['full_name'] as String,
    email: row['email'] as String,
    phone: row['phone'] as String?,
    address: row['address'] as String?,
    role: UserRole.fromValue(row['role_name'] as String? ?? 'USER'),
  );

  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final String? address;
  final UserRole role;

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'phone': phone,
    'address': address,
    'role': role.value,
  };
}

double _toDouble(Object? value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}
