/// Màn hình xác nhận kết quả AI (mục 12).
///
/// Nguyên tắc bắt buộc (mục 12, 48, 63):
///   - AI KHÔNG tự tạo đơn. Người dùng phải xem, chỉnh sửa, chọn sản phẩm
///     và bấm xác nhận trước khi đơn hàng được tạo.
///   - Với mỗi dòng, người dùng có thể đổi số lượng, bỏ thuốc, hoặc chọn
///     sản phẩm tương tự khi AI không khớp chính xác.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../cart/providers/cart_provider.dart';
import '../../order/providers/order_provider.dart';
import '../providers/prescription_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PrescriptionProvider>();
    final prescription = provider.prescription;

    if (prescription == null) {
      return const CustomerShell(
        activeTab: CustomerTab.scan,
        title: 'Kết quả đơn thuốc',
        showBack: true,
        showBottomNav: false,
        body: EmptyState(
          icon: Icons.receipt_long_rounded,
          title: 'Chưa có kết quả',
          message: 'Hãy tải ảnh đơn thuốc trước.',
        ),
      );
    }

    final items = provider.reviewItems;
    final alreadyConfirmed = prescription.isConfirmed;

    return CustomerShell(
      activeTab: CustomerTab.scan,
      title: 'Kết quả đơn thuốc',
      showBack: true,
      showBottomNav: false,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: ListView(
                    padding: AppTheme.pagePadding(context)
                        .copyWith(top: 20, bottom: 12),
                    children: [
                      Center(
                        child: StatusBadge.neutral(
                          prescription.prescriptionNo.isEmpty
                              ? 'Đơn #${prescription.id}'
                              : '${prescription.prescriptionNo} · ${prescription.statusLabel}',
                        ),
                      ),
                      const SizedBox(height: 18),
                      _SummaryHeader(
                        prescriptionNo: prescription.prescriptionNo,
                        matchedCount: provider.selectableCount,
                        totalCount: items.where((i) => !i.isRejected).length,
                        estimatedTotal: provider.estimatedTotal,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Điểm đối chiếu hỗ trợ tìm sản phẩm trong danh mục; không phải độ chính xác OCR hay xác nhận tương đương điều trị. Kiểm tra từng dòng với ảnh đơn gốc.',
                        style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                            height: 1.45),
                      ),

                      if (provider.hasIneligibleMatchedItems) ...[
                        const SizedBox(height: 12),
                        const _V5EligibilityNotice(),
                      ],

                      if (provider.hasIssues) ...[
                        const SizedBox(height: 12),
                        const _IssueNotice(),
                      ],

                      const SizedBox(height: 16),
                      const Text(
                        'KIỂM TRA TỪNG THUỐC',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 10),

                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _PrescriptionItemCard(
                            item: item,
                            readOnly: alreadyConfirmed,
                          ),
                        ),

                      const SizedBox(height: 8),
                      const _PrivacyNote(),
                    ],
                  ),
                ),
              ),
            ),

            _BottomActionBar(
              estimatedTotal: provider.estimatedTotal,
              isBusy: provider.isConfirming || provider.isCreatingOrder,
              canConfirm: provider.selectableCount > 0,
              alreadyConfirmed: alreadyConfirmed,
              canCreateOrder: provider.canCreateEligibleOrder,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({
    required this.prescriptionNo,
    required this.matchedCount,
    required this.totalCount,
    required this.estimatedTotal,
  });

  final String prescriptionNo;
  final int matchedCount;
  final int totalCount;
  final double estimatedTotal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: AppTheme.primaryDark,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'AI đã tìm thấy',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(
                label: 'Trong kho',
                value: '$matchedCount/$totalCount',
                highlight: matchedCount < totalCount,
              ),
              const SizedBox(width: 24),
              _Stat(label: 'Tạm tính', value: formatPrice(estimatedTotal)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: highlight ? AppTheme.warning : AppTheme.primaryDark,
          ),
        ),
      ],
    );
  }
}

class _V5EligibilityNotice extends StatelessWidget {
  const _V5EligibilityNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.policy_outlined, size: 18, color: AppTheme.primaryDark),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Đơn có thuốc kê đơn (Rx) hoặc sản phẩm chưa được phép bán trực tuyến. '
              'Bạn vẫn có thể lưu kết quả đối chiếu, hoặc bỏ chọn các dòng đó để tạo đơn cho thuốc không kê đơn đủ điều kiện.',
              style: TextStyle(fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _IssueNotice extends StatelessWidget {
  const _IssueNotice();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PrescriptionProvider>();

    final missingChoices = provider.reviewItems
        .where((item) => item.needsChoice)
        .length;
    final stockIssues = provider.reviewItems
        .where((item) => item.exceedsStock)
        .length;
    final missingQty = provider.reviewItems
        .where((item) => !item.isRejected && !item.hasKnownQuantity)
        .length;

    final messages = <String>[
      if (missingChoices > 0)
        '$missingChoices thuốc chưa tìm thấy - chọn sản phẩm tương tự hoặc bỏ qua',
      if (missingQty > 0)
        '$missingQty thuốc chưa rõ số lượng - vui lòng nhập số lượng',
      if (stockIssues > 0)
        '$stockIssues thuốc không đủ tồn kho - giảm số lượng hoặc bỏ qua',
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: AppTheme.warning,
              ),
              const SizedBox(width: 8),
              const Text(
                'Cần bạn kiểm tra',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...messages.map(
            (message) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '  •  $message',
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ một dòng thuốc — trái tim màn hình xác nhận.
class _PrescriptionItemCard extends StatelessWidget {
  const _PrescriptionItemCard({required this.item, this.readOnly = false});

  final PrescriptionItem item;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<PrescriptionProvider>();

    if (item.isRejected) {
      return _RejectedCard(name: item.detectedName);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.needsChoice ? AppTheme.warning : AppTheme.border,
          width: item.needsChoice ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ItemHeader(item: item),
          const Divider(height: 1),

          // --- Phần AI đọc được ---
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  size: 15,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        height: 1.4,
                      ),
                      children: [
                        const TextSpan(text: 'AI nhận diện: '),
                        TextSpan(
                          text: item.detectedName,
                          style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (item.rawText != null || item.warnings.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Text(
                [
                  if (item.rawText != null) 'Văn bản gốc: ${item.rawText}',
                  if (item.detectedStrength != null)
                    'Hàm lượng: ${item.detectedStrength}',
                  if (item.detectedUnit != null)
                    'Đơn vị đọc được: ${item.detectedUnit}',
                  ...item.warnings.map((warning) => 'Cần kiểm tra: $warning'),
                ].join('\n'),
                style: const TextStyle(fontSize: 12, color: AppTheme.warning),
              ),
            ),

          // --- Phần người dùng chỉnh ---
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.isMatched) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: StatusBadge(
                      label: item.saleClassification == 'RX'
                          ? (item.canPurchaseOnline
                              ? 'Rx · Mở bán trực tuyến (Demo)'
                              : 'Rx · Tạm hết hàng')
                          : item.saleClassification == 'OTC'
                              ? (item.canPurchaseOnline
                                  ? 'OTC · Đủ điều kiện bán trực tuyến'
                                  : 'OTC · Tạm hết hàng')
                              : (item.canPurchaseOnline
                                  ? 'Mở bán trực tuyến (Demo)'
                                  : 'Tạm hết hàng'),
                      color: item.canPurchaseOnline
                          ? AppTheme.primary
                          : AppTheme.warning,
                    ),
                  ),
                ],
                Row(
                  children: [
                    const Text(
                      'Số lượng:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    if (readOnly)
                      Text(
                        item.effectiveQuantity > 0
                            ? '${item.effectiveQuantity}'
                            : 'Chưa xác định',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (item.hasKnownQuantity)
                      QuantityStepper(
                        quantity: item.effectiveQuantity,
                        onChanged: (value) =>
                            provider.changeQuantity(item.id, value),
                      )
                    else
                      _UnknownQuantityField(
                        initialValue: item.confirmedQuantity,
                        onValidQuantity: (value) =>
                            provider.changeQuantity(item.id, value),
                      ),
                  ],
                ),

                if (item.exceedsStock) ...[
                  const SizedBox(height: 10),
                  _StockWarning(
                    requested: item.effectiveQuantity,
                    available: item.stock ?? 0,
                    onReduce: readOnly
                        ? null
                        : () => provider.changeQuantity(
                            item.id, item.stock ?? 1),
                  ),
                ],

                if (item.needsChoice && !readOnly) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Chọn sản phẩm tương tự:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warning,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SuggestionList(
                    suggestions: item.suggestions,
                    onSelect: (suggestion) =>
                        provider.selectSuggestion(item.id, suggestion),
                  ),
                ],

                if (item.isMatched) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.sell_outlined,
                        size: 15,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${formatPrice(item.price ?? 0)}/${item.unit ?? 'hộp'}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatPrice(item.lineTotal),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ],

                if (!readOnly) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => provider.removeItem(item.id),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Không mua thuốc này'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.error,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemHeader extends StatelessWidget {
  const _ItemHeader({required this.item});

  final PrescriptionItem item;

  @override
  Widget build(BuildContext context) {
    final (badge, color) = item.needsChoice
        ? ('Cần chọn', AppTheme.warning)
        : item.exceedsStock
        ? ('Thiếu hàng', AppTheme.error)
        : (item.matchScore != null && item.matchScore! >= 0.9
              ? ('Đối chiếu cao', AppTheme.success)
              : ('Cần đối chiếu', AppTheme.info));

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            item.needsChoice ? Icons.help_outline : Icons.check_circle_outline,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.medicineName ?? item.detectedName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (item.medicineName != null &&
                    item.medicineName != item.detectedName) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Điểm đối chiếu ${formatMatchScore(item.matchScore)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnknownQuantityField extends StatefulWidget {
  const _UnknownQuantityField({
    required this.initialValue,
    required this.onValidQuantity,
  });

  final int? initialValue;
  final ValueChanged<int> onValidQuantity;

  @override
  State<_UnknownQuantityField> createState() => _UnknownQuantityFieldState();
}

class _UnknownQuantityFieldState extends State<_UnknownQuantityField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialValue != null && widget.initialValue! > 0
          ? '${widget.initialValue}'
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          hintText: 'Chưa xác định',
          labelText: 'Nhập SL',
        ),
        onChanged: (value) {
          final quantity = int.tryParse(value.trim());
          if (quantity != null && quantity > 0) {
            widget.onValidQuantity(quantity);
          }
        },
      ),
    );
  }
}

class _StockWarning extends StatelessWidget {
  const _StockWarning({
    required this.requested,
    required this.available,
    required this.onReduce,
  });

  final int requested;
  final int available;
  final VoidCallback? onReduce;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 15,
                color: AppTheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  available > 0
                      ? 'Yêu cầu $requested, kho chỉ còn $available'
                      : 'Thuốc này đã hết hàng',
                  style: const TextStyle(fontSize: 12, color: AppTheme.error),
                ),
              ),
            ],
          ),
          if (available > 0 && onReduce != null)
            TextButton(
              onPressed: onReduce,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Giảm còn $available',
                style: TextStyle(fontSize: 12, color: AppTheme.primary),
              ),
            ),
        ],
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({required this.suggestions, required this.onSelect});

  final List<MedicineSuggestion> suggestions;
  final ValueChanged<MedicineSuggestion> onSelect;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) {
      return const Text(
        'Không tìm thấy sản phẩm tương tự trong kho',
        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
      );
    }

    return Column(
      children: [
        for (final suggestion in suggestions.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () => onSelect(suggestion),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_circle_outline,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            suggestion.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${formatPrice(suggestion.price)} • còn ${suggestion.stock} • '
                            '${suggestion.saleClassification == 'RX' ? (suggestion.canPurchaseOnline ? 'Rx mở bán trực tuyến' : 'Rx không bán trực tuyến') : suggestion.canPurchaseOnline ? 'OTC bán trực tuyến' : 'Chưa bán trực tuyến'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Đối chiếu ${formatMatchScore(suggestion.matchScore)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RejectedCard extends StatelessWidget {
  const _RejectedCard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.block, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ),
          const Text(
            'Đã bỏ',
            style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: 15,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'AI chỉ đọc nội dung đơn thuốc. Bạn là người quyết định '
              'sản phẩm nào được mua.',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thanh hành động dưới: Xác nhận -> tạo đơn nháp -> Mua ngay hoặc Lưu.
class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.estimatedTotal,
    required this.isBusy,
    required this.canConfirm,
    required this.alreadyConfirmed,
    required this.canCreateOrder,
  });

  final double estimatedTotal;
  final bool isBusy;
  final bool canConfirm;
  final bool alreadyConfirmed;
  final bool canCreateOrder;

  @override
  Widget build(BuildContext context) {
    final enabled = alreadyConfirmed
        ? canCreateOrder && !isBusy
        : canConfirm && !isBusy;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Tổng tạm tính',
                      style:
                          TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                    ),
                    Text(
                      formatPrice(estimatedTotal),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: enabled ? () => _confirm(context) : null,
                    icon: isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 20),
                    label: Text(
                      alreadyConfirmed
                          ? (canCreateOrder
                              ? 'Tạo đơn nháp'
                              : 'Đã xác nhận đối chiếu')
                          : 'Xác nhận',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final prescriptionProvider = context.read<PrescriptionProvider>();
    if (!alreadyConfirmed) {
      final ok = await prescriptionProvider.confirm();
      if (!context.mounted) return;
      if (!ok) {
        showError(context, prescriptionProvider.error ?? 'Xác nhận thất bại');
        return;
      }
    }

    if (prescriptionProvider.hasIneligibleMatchedItems) {
      await showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Đã xác nhận kết quả đối chiếu',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Đơn có thuốc kê đơn (Rx) hoặc sản phẩm chưa đủ điều kiện bán trực tuyến nên không thể tạo đơn thanh toán trực tuyến.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).pushNamed('/prescriptions');
                  },
                  child: const Text('Xem lịch sử đơn thuốc'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }

    // Đã xác nhận -> hỏi người dùng mua ngay hay lưu lại (mục 13).
    final choice = await showModalBottomSheet<_NextAction>(
      context: context,
      builder: (sheetContext) => const _DraftOrderSheet(),
    );

    if (!context.mounted || choice == null) return;

    final orderProvider = context.read<OrderProvider>();
    final order = await prescriptionProvider.createOrder();

    if (!context.mounted) return;

    if (order == null) {
      showError(
        context,
        prescriptionProvider.error ?? 'Không tạo được đơn hàng',
      );
      return;
    }

    switch (choice) {
      case _NextAction.buyNow:
        // Draft -> chờ thanh toán (mục 55).
        final error = await orderProvider.checkoutDraft(order.id);
        if (!context.mounted) return;
        if (error != null) {
          showError(context, error);
          return;
        }
        await orderProvider.load();
        if (!context.mounted) return;
        Navigator.of(context).pushNamed('/orders/${order.id}');
        break;

      case _NextAction.save:
        // Giữ đơn nháp trong "Đơn của tôi" (mục 56).
        await orderProvider.load();
        if (!context.mounted) return;
        context.read<CartProvider>().load();
        Navigator.of(context).pushNamedAndRemoveUntil('/orders', (r) => false);
        showSuccess(context, 'Đã lưu đơn hàng vào danh sách của bạn');
        break;
    }
  }
}

enum _NextAction { buyNow, save }

class _DraftOrderSheet extends StatelessWidget {
  const _DraftOrderSheet();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PrescriptionProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Đơn hàng đã sẵn sàng',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${provider.selectableCount} sản phẩm • '
              '${formatPrice(provider.estimatedTotal)}',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(_NextAction.buyNow),
              icon: const Icon(Icons.flash_on_rounded, size: 20),
              label: const Text('Mua ngay'),
            ),
            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(_NextAction.save),
              icon: const Icon(Icons.save_outlined, size: 20),
              label: const Text('Lưu vào đơn hàng của tôi'),
            ),
            const SizedBox(height: 8),

            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Để sau'),
            ),
          ],
        ),
      ),
    );
  }
}
