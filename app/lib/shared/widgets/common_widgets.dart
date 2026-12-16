/// Shared UI widgets — Modern Soft Medical Blue design language.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../features/medicine/providers/medicine_provider.dart';
import '../models/models.dart';

/// Nền chuyển sắc Xanh Xám Lạnh - Xanh Ngọc có chiều sâu, dùng chung cho toàn bộ trang Khách hàng & Admin.
class MedicalPageBackground extends StatelessWidget {
  const MedicalPageBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppTheme.pageGradient,
          ),
        ),
        Positioned(
          top: -120,
          right: -90,
          child: IgnorePointer(
            child: Container(
              width: 440,
              height: 440,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF93C5FD).withValues(alpha: 0.34),
                    const Color(0xFF93C5FD).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -140,
          left: -100,
          child: IgnorePointer(
            child: Container(
              width: 460,
              height: 460,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF5EEAD4).withValues(alpha: 0.24),
                    const Color(0xFF5EEAD4).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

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
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.cardBorder),
                boxShadow: AppTheme.softShadow,
              ),
              child: Icon(icon, size: 38, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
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
                  height: 1.45,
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
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.cardBorder),
                boxShadow: AppTheme.softShadow,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 40,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textPrimary,
                height: 1.45,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 160,
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                  ),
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

/// Nhãn trạng thái bo tròn mềm mại (pill badge).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  factory StatusBadge.success(String label) => StatusBadge(
    label: label,
    color: AppTheme.success,
    icon: Icons.check_circle,
  );

  factory StatusBadge.pending(String label) =>
      StatusBadge(label: label, color: AppTheme.warning, icon: Icons.schedule);

  factory StatusBadge.error(String label) => StatusBadge(
    label: label,
    color: AppTheme.error,
    icon: Icons.error_outline,
  );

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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.22)),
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
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bộ chọn số lượng dạng viên thuốc `- 1 +` (nút `+` tô xanh dương nổi bật).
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
    final canDecrement = quantity > min;
    final canIncrement = quantity < max;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceTint,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CircleStepButton(
            icon: Icons.remove_rounded,
            enabled: canDecrement,
            filled: false,
            onTap: () => onChanged(quantity - 1),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 36),
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          _CircleStepButton(
            icon: Icons.add_rounded,
            enabled: canIncrement,
            filled: true,
            onTap: () => onChanged(quantity + 1),
          ),
        ],
      ),
    );
  }
}

class _CircleStepButton extends StatelessWidget {
  const _CircleStepButton({
    required this.icon,
    required this.onTap,
    required this.enabled,
    required this.filled,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final bgColor = filled
        ? (enabled ? AppTheme.primary : AppTheme.border)
        : AppTheme.surface;
    final fgColor = filled
        ? (enabled ? Colors.white : AppTheme.textSecondary)
        : (enabled ? AppTheme.textPrimary : AppTheme.textSecondary.withValues(alpha: 0.45));

    return Material(
      color: bgColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: enabled ? onTap : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(icon, size: 17, color: fgColor),
        ),
      ),
    );
  }
}

/// Thẻ thuốc ngang dùng trong danh sách gọn.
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
    return Container(
      decoration: AppTheme.softCardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MedicineAvatar(medicine: medicine),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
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
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            formatPrice(medicine.price),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '/${medicine.unit}',
                            style: const TextStyle(
                              fontSize: 13,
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
                  _AddButton(enabled: medicine.stock > 0, onTap: onAddToCart!),
                ],
              ],
            ),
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
  Widget build(BuildContext context) => MedicineThumbnail(
    imageUrl: medicine.imageUrl,
    size: 64,
    borderRadius: 14,
  );
}

/// Khung ảnh thuốc dùng chung (hỗ trợ cả URL tương đối, URL đầy đủ, memory preview và fallback).
class MedicineThumbnail extends StatelessWidget {
  const MedicineThumbnail({
    super.key,
    required this.imageUrl,
    this.memoryBytes,
    this.size = 56,
    this.borderRadius = 12,
    this.padding = 4,
    this.fit = BoxFit.contain,
  });

  final String? imageUrl;
  final Uint8List? memoryBytes;
  final double size;
  final double borderRadius;
  final double padding;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = AppConfig.resolveImageUrl(imageUrl);

    if (memoryBytes != null) {
      return _framed(Image.memory(memoryBytes!, fit: fit));
    }
    if (resolvedUrl != null && resolvedUrl.isNotEmpty) {
      return _framed(
        Image.network(
          resolvedUrl,
          fit: fit,
          errorBuilder: (_, __, ___) => _placeholder(),
        ),
      );
    }
    return _placeholder();
  }

  Widget _framed(Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(borderRadius),
    child: Container(
      width: size,
      height: size,
      color: AppTheme.surfaceTint,
      padding: EdgeInsets.all(padding),
      child: child,
    ),
  );

  Widget _placeholder() => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppTheme.primaryLight,
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    child: Icon(
      Icons.medication_rounded,
      color: AppTheme.primary,
      size: (size * 0.46).clamp(18.0, 48.0),
    ),
  );
}

/// Dòng hiển thị một sản phẩm trong đơn hàng (dùng chung cho Khách hàng và Admin).
class OrderItemProductRow extends StatelessWidget {
  const OrderItemProductRow({
    super.key,
    required this.item,
    this.bottomPadding = 12,
  });

  final OrderItem item;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          MedicineThumbnail(
            imageUrl: item.imageUrl,
            size: 48,
            borderRadius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.medicineName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.quantity} x ${formatPrice(item.unitPrice)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatPrice(item.totalPrice),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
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
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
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
    return Material(
      color: enabled ? AppTheme.primary : AppTheme.surfaceTint,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.add_shopping_cart_rounded,
            size: 18,
            color: enabled ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Thẻ sản phẩm 2 lớp Modern Soft Medical E-Commerce:
/// - Khung trên bo góc nền `#F1F5F9` chứa ảnh thuốc + badge `OTC`/`Rx` góc trên trái.
/// - Phần dưới hiển thị tên, đơn vị, giá tiền bên trái và nút giỏ hàng vuông bo góc màu xanh dương ở góc dưới phải.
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
    final isOtc = medicine.saleClassification == 'OTC';
    final isRx = medicine.saleClassification == 'RX';
    final badgeText = isOtc
        ? 'OTC'
        : isRx
            ? 'Rx'
            : 'Khác';
    final badgeBg = isOtc
        ? AppTheme.primaryLight
        : isRx
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFE2E8F0);
    final badgeFg = isOtc
        ? AppTheme.primaryDark
        : isRx
            ? const Color(0xFFB45309)
            : AppTheme.textSecondary;

    final canAdd = onAdd != null && medicine.inStock;

    return Container(
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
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
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusPill),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ),
                        if (!medicine.inStock)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.error.withValues(alpha: 0.12),
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusPill),
                              ),
                              child: const Text(
                                'Hết hàng',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.error,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                          height: 1.28,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${medicine.packagingSpec?.isNotEmpty == true ? medicine.packagingSpec! : medicine.unit}'
                        '${medicine.genericName?.isNotEmpty == true ? ' · ${medicine.genericName}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatPrice(medicine.price),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.primaryDark,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '/${medicine.unit}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Material(
                            color: canAdd
                                ? AppTheme.primary
                                : AppTheme.surfaceTint,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: canAdd ? onAdd : onTap,
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: Tooltip(
                                  message: canAdd
                                      ? 'Thêm vào giỏ'
                                      : 'Xem chi tiết sản phẩm',
                                  child: Icon(
                                    canAdd
                                        ? Icons.add_shopping_cart_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: 18,
                                    color: canAdd
                                        ? Colors.white
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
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

/// Static loading placeholders matching 2-layer rounded ProductTile.
class ProductSkeletonGrid extends StatelessWidget {
  const ProductSkeletonGrid({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = box.maxWidth >= 1000
          ? 4
          : box.maxWidth >= 650
              ? 3
              : box.maxWidth >= 340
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
          mainAxisExtent: count == 2 ? 290 : 316,
        ),
        itemBuilder: (_, __) => Container(
          decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                height: 14,
                width: 140,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 12,
                width: 90,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      );
    },
  );
}

/// Chân trang 4 cột chỉ hiển thị trên Flutter Web màn hình rộng (>= 900px).
class WebAppFooter extends StatelessWidget {
  const WebAppFooter({super.key, this.forceShowForTest = false});

  final bool forceShowForTest;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if ((!forceShowForTest && !kIsWeb) || width < 900) {
      return const SizedBox.shrink();
    }

    MedicineProvider? catalog;
    try {
      catalog = context.watch<MedicineProvider>();
    } catch (_) {
      catalog = null;
    }
    final categories = catalog?.categories ?? const <MedicineCategory>[];

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.navBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.primaryDark,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppTheme.contentWidth,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.document_scanner_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'AI Pharmacy — Hệ thống nhà thuốc trực tuyến tích hợp AI nhận diện đơn thuốc & kiểm soát an toàn dược phẩm',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/prescription/scan'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.primaryDark,
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                      label: const Text(
                        'Quét đơn thuốc ngay',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppTheme.contentWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 34,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppTheme.primary,
                                      AppTheme.secondary,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.medical_services_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Flexible(
                                child: Text(
                                  'Về AI Pharmacy',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Nền tảng tra cứu dược phẩm, quét đơn thuốc in máy bằng AI và quản lý đặt mua trực tuyến minh bạch quy cách đóng gói.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textSecondary,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Cam kết kiểm soát thuốc kê đơn (Rx), đối chiếu liều/đơn vị bán và áp dụng hạn mức mua theo chu kỳ an toàn dược phẩm.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textSecondary,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Danh mục thuốc',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (categories.isEmpty) ...[
                            _FooterLink(
                              label: 'Tất cả sản phẩm',
                              onTap: () => Navigator.of(
                                context,
                              ).pushNamed('/catalog'),
                            ),
                            _FooterLink(
                              label: 'Quét đơn thuốc AI',
                              onTap: () => Navigator.of(
                                context,
                              ).pushNamed('/prescription/scan'),
                            ),
                          ] else
                            for (final cat in categories.take(5))
                              _FooterLink(
                                label: cat.name,
                                onTap: () {
                                  catalog?.filterByCategory(cat.id);
                                  Navigator.of(context).pushNamed('/catalog');
                                },
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hỗ trợ khách hàng',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _FooterLink(
                            label: 'Hướng dẫn quét đơn AI',
                            onTap: () => Navigator.of(
                              context,
                            ).pushNamed('/prescription/scan'),
                          ),
                          _FooterLink(
                            label: 'Theo dõi đơn hàng 4 bước',
                            onTap: () =>
                                Navigator.of(context).pushNamed('/orders'),
                          ),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Chính sách khiếu nại sự cố (!)',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.support_agent_rounded,
                                size: 17,
                                color: AppTheme.primaryDark,
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Tổng đài hỗ trợ: 1800 6868',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Thanh toán & Nền tảng',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const [
                              _FooterPillBadge(
                                icon: Icons.qr_code_2_rounded,
                                label: 'VietQR / Chuyển khoản',
                              ),
                              _FooterPillBadge(
                                icon: Icons.payments_outlined,
                                label: 'COD Tiền mặt',
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.devices_rounded,
                                size: 17,
                                color: AppTheme.textSecondary,
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Hỗ trợ đa nền tảng: Web trình duyệt & Mobile (Android / iOS)',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: AppTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(top: BorderSide(color: AppTheme.navBorder)),
            ),
            child: const Center(
              child: Text(
                '© 2026 AI Pharmacy · Hệ thống nhà thuốc trực tuyến tích hợp AI nhận diện đơn thuốc',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppTheme.primaryDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterPillBadge extends StatelessWidget {
  const _FooterPillBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primaryDark),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
