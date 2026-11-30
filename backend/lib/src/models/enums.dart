/// Enum trạng thái nghiệp vụ, dùng chung giữa model và DB.
library;

enum UserRole {
  user('USER'),
  admin('ADMIN'),
  pharmacist('PHARMACIST');

  const UserRole(this.value);
  final String value;

  static UserRole fromValue(String? value) {
    return UserRole.values.firstWhere(
      (r) => r.value == value,
      orElse: () => UserRole.user,
    );
  }

  /// Có được phép truy cập khu vực admin không (mục 52).
  bool get canManage => this == UserRole.admin;
}

enum SaleClassification { unknown, otc, rx }

enum ReviewStatus {
  notRequired('NOT_REQUIRED'),
  pending('PENDING_REVIEW'),
  approved('APPROVED'),
  rejected('REJECTED'),
  needsClarification('NEEDS_CLARIFICATION');

  const ReviewStatus(this.value);
  final String value;
}

enum PrescriptionStatus {
  uploaded('UPLOADED'),
  processing('PROCESSING'),
  processed('PROCESSED'),
  confirmed('CONFIRMED'),
  failed('FAILED');

  const PrescriptionStatus(this.value);
  final String value;

  static PrescriptionStatus fromValue(String? value) {
    return PrescriptionStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => PrescriptionStatus.uploaded,
    );
  }
}

enum PrescriptionItemStatus {
  matched('MATCHED'),
  partialMatch('PARTIAL_MATCH'),
  notFound('NOT_FOUND'),
  confirmed('CONFIRMED'),
  rejected('REJECTED');

  const PrescriptionItemStatus(this.value);
  final String value;

  static PrescriptionItemStatus fromValue(String? value) {
    return PrescriptionItemStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => PrescriptionItemStatus.notFound,
    );
  }

  static PrescriptionItemStatus fromMatchValue(String value) {
    return PrescriptionItemStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => PrescriptionItemStatus.notFound,
    );
  }
}

enum OrderStatus {
  draft('DRAFT'),
  pendingPayment('PENDING_PAYMENT'),
  paid('PAID'),
  processing('PROCESSING'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const OrderStatus(this.value);
  final String value;

  static OrderStatus fromValue(String? value) {
    return OrderStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => OrderStatus.draft,
    );
  }
}

enum PaymentStatus {
  pending('PENDING'),
  success('SUCCESS'),
  failed('FAILED');

  const PaymentStatus(this.value);
  final String value;
}
