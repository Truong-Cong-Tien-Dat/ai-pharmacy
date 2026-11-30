/// Hàm tiện ích dùng chung: định dạng tiền tệ, ngày tháng, thông báo.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final NumberFormat _vndFormat = NumberFormat('#,###', 'vi_VN');

/// Định dạng tiền tệ kiểu Việt Nam: 40000 -> "40.000đ".
///
/// Giá trị lưu trong DB là số nguyng đồng, không có phần thập phân,
/// nên không dùng NumberFormat.decimalPattern.
String formatPrice(double value) => '${_vndFormat.format(value.round())}đ';

/// Định dạng số có dấu phân cách nghìn.
String formatNumber(num value) => _vndFormat.format(value);

/// Định dạng ngày giờ từ chuỗi ISO của backend.
String formatDateTime(String? isoString) {
  if (isoString == null || isoString.isEmpty) return '';

  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) return isoString;

  // Numeric-only pattern is locale-independent; an explicit vi_VN locale
  // requires async date-symbol initialization and crashes Web on first render.
  return DateFormat('dd/MM/yyyy HH:mm').format(parsed.toLocal());
}

/// Định dạng ngày.
String formatDate(String? isoString) {
  if (isoString == null || isoString.isEmpty) return '';

  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) return isoString;

  return DateFormat('dd/MM/yyyy').format(parsed.toLocal());
}

/// Định dạng điểm khớp thành phần trăm: 0.9432 -> "94%".
String formatMatchScore(double? score) {
  if (score == null) return '';
  return '${(score * 100).round()}%';
}

/// Màu theo trạng thái tồn kho (mục 49).
Color stockColor(int stock, int requested) {
  if (stock <= 0) return const Color(0xFFDC2626);
  if (requested > stock) return const Color(0xFFD97706);
  return const Color(0xFF16A34A);
}

/// Hiển thị snackbar thông báo thành công.
void showSuccess(BuildContext context, String message) => _show(
      context,
      message,
      backgroundColor: const Color(0xFF16A34A),
      icon: Icons.check_circle_outline,
    );

/// Hiển thị snackbar lỗi.
void showError(BuildContext context, String message) => _show(
      context,
      message,
      backgroundColor: const Color(0xFFDC2626),
      icon: Icons.error_outline,
    );

/// Hiển thị snackbar cảnh báo.
void showWarning(BuildContext context, String message) => _show(
      context,
      message,
      backgroundColor: const Color(0xFFD97706),
      icon: Icons.warning_amber_outlined,
    );

void _show(
  BuildContext context,
  String message, {
  required Color backgroundColor,
  required IconData icon,
}) {
  if (!context.mounted) return;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 4),
      ),
    );
}
