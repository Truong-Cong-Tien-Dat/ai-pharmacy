/// Widget dùng chung cho toàn app.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';

/// Hiển thị khi không có dữ liệu.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppTheme.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Hiển thị lỗi kèm nút thử lại.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textPrimary,
                height: 1.4,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 160,
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Thử lại'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nhãn trạng thái, dùng thống nhất cho đơn hàng & đơn thuốc.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  /// Trạng thái thành công (đã thanh toán, đã xác nhận).
  factory StatusBadge.success(String label) => StatusBadge(
    label: label,
    color: AppTheme.success,
    icon: Icons.check_circle,
  );

  /// Trạng thái đang chờ (chờ thanh toán, đang xử lý).
  factory StatusBadge.pending(String label) =>
      StatusBadge(label: label, color: AppTheme.warning, icon: Icons.schedule);

  /// Trạng thái lỗi (thất bại, đã huỷ).
  factory StatusBadge.error(String label) => StatusBadge(
    label: label,
    color: AppTheme.error,
    icon: Icons.error_outline,
  );

  /// Trạng thái trung tính (nháp, đã nhận diện).
  factory StatusBadge.neutral(String label) => StatusBadge(
    label: label,
    color: AppTheme.textSecondary,
    icon: Icons.info_outline,
  );

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ô nhập số lượng với nút tăng/giảm (mục 12).
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperButton(
            icon: Icons.remove,
            enabled: quantity > min,
            onTap: () => onChanged(quantity - 1),
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          _StepperButton(
            icon: Icons.add,
            enabled: quantity < max,
            onTap: () => onChanged(quantity + 1),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
    required this.enabled,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppTheme.primary : AppTheme.border,
        ),
      ),
    );
  }
}

/// Thẻ thuốc dùng trong danh sách.
class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    this.onTap,
    this.onAddToCart,
    this.showAddButton = true,
  });

  final Medicine medicine;
  final VoidCallback? onTap;
  final VoidCallback? onAddToCart;
  final bool showAddButton;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MedicineAvatar(medicine: medicine),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (medicine.genericName != null)
                      Text(
                        medicine.genericName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          formatPrice(medicine.price),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '/${medicine.unit}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _StockLabel(stock: medicine.stock),
                  ],
                ),
              ),
              if (showAddButton && onAddToCart != null) ...[
                const SizedBox(width: 8),
                _AddButton(enabled: (medicine.stock) > 0, onTap: onAddToCart!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MedicineAvatar extends StatelessWidget {
  const _MedicineAvatar({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) {
    final imageUrl = medicine.imageUrl;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: AppTheme.primaryLight,
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Icon(
      Icons.medication_rounded,
      color: AppTheme.primary,
      size: 26,
    ),
  );
}

class _StockLabel extends StatelessWidget {
  const _StockLabel({required this.stock});

  final int stock;

  @override
  Widget build(BuildContext context) {
    final (color, text) = stock > 0
        ? (AppTheme.success, 'Còn hàng ($stock)')
        : (AppTheme.error, 'Hết hàng');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap, required this.enabled});

  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: enabled ? AppTheme.primary : AppTheme.surface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.add_shopping_cart,
          size: 18,
          color: enabled ? Colors.white : AppTheme.textSecondary,
        ),
      ),
    );
  }
}

/// Phase 3 catalog tile. The status is supplied by the API, never inferred.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.medicine,
    required this.onTap,
    this.onAdd,
  });
  final Medicine medicine;
  final VoidCallback onTap;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final status = switch (medicine.saleClassification) {
      'OTC' => 'Không kê đơn',
      'RX' => 'Kê đơn · Không bán trực tuyến',
      _ => 'Chưa phân loại',
    };
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  child: Container(
                    width: double.infinity,
                    color: AppTheme.background,
                    child: medicine.imageUrl?.isNotEmpty == true
                        ? Image.network(
                            medicine.imageUrl!,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const _ProductFallback(),
                          )
                        : const _ProductFallback(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                status,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: medicine.saleClassification == 'OTC'
                      ? AppTheme.primary
                      : AppTheme.warning,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                medicine.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                medicine.genericName ?? medicine.brandName ?? medicine.unit,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 9),
              if (!medicine.canPurchaseOnline)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    !medicine.inStock
                        ? 'Hết hàng'
                        : medicine.saleClassification == 'RX'
                            ? 'Không thể thanh toán trực tuyến'
                            : 'Chưa đủ điều kiện mua trực tuyến',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatPrice(medicine.price),
                      style: const TextStyle(
                        color: AppTheme.primaryDark,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: onAdd == null
                        ? 'Xem điều kiện mua'
                        : 'Thêm vào giỏ',
                    onPressed: onAdd ?? onTap,
                    icon: Icon(
                      onAdd == null
                          ? Icons.arrow_forward
                          : Icons.add_shopping_cart,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductFallback extends StatelessWidget {
  const _ProductFallback();
  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(Icons.medication_outlined, size: 48, color: AppTheme.primary),
  );
}

/// Static loading placeholders; no fake catalog content is shown.
class ProductSkeletonGrid extends StatelessWidget {
  const ProductSkeletonGrid({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = box.maxWidth >= 1000
          ? 4
          : box.maxWidth >= 650
          ? 3
          : box.maxWidth >= 420
          ? 2
          : 1;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count * 2,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: count,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 292,
        ),
        itemBuilder: (_, __) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(height: 16, width: 150, color: AppTheme.background),
                const SizedBox(height: 8),
                Container(height: 14, width: 90, color: AppTheme.background),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      );
    },
  );
}
