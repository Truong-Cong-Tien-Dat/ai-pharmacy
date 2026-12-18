/// Màn hình xác nhận kết quả AI (mục 12).
///
/// Nguyên tắc bắt buộc (mục 12, 48, 63):
///   - AI KHÔNG tự tạo đơn. Người dùng phải xem, chỉnh sửa, chọn sản phẩm
///     và bấm xác nhận trước khi đơn hàng được tạo.
///   - Với mỗi dòng, người dùng có thể đổi số lượng, bỏ thuốc, hoặc chọn
///     sản phẩm tương tự khi AI không khớp chính xác.
library;

import 'dart:typed_data';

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
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final imageHeadersFuture = provider.lastUploadedBytes == null &&
            prescription.imageUrl?.isNotEmpty == true
        ? provider.previewImageHeaders()
        : null;

    Widget buildReviewColumnChildren({required EdgeInsets padding}) => ListView(
          padding: padding,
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
              matchedCount: provider.foundInStockCount,
              totalCount: items.where((i) => !i.isRejected).length,
              estimatedTotal: provider.estimatedTotal,
            ),
            if (!isWide) ...[
              const SizedBox(height: 14),
              _OriginalPrescriptionCard(
                imageBytes: provider.lastUploadedBytes,
                imageUrl: prescription.imageUrl,
                headersFuture: imageHeadersFuture,
                collapsible: true,
              ),
            ],
            if (provider.hasIneligibleMatchedItems) ...[
              const SizedBox(height: 12),
              const _V5EligibilityNotice(),
            ],
            if (provider.hasIssues) ...[
              const SizedBox(height: 12),
              const _IssueNotice(),
            ],
            const SizedBox(height: 18),
            const Text(
              'KIỂM TRA TỪNG THUỐC',
              style: TextStyle(
                fontSize: 13.5,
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
        );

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
                  constraints: const BoxConstraints(
                    maxWidth: AppTheme.contentWidth,
                  ),
                  child: isWide
                      ? Padding(
                          padding: AppTheme.pagePadding(context)
                              .copyWith(top: 20, bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 38,
                                child: SingleChildScrollView(
                                  child: _OriginalPrescriptionCard(
                                    imageBytes: provider.lastUploadedBytes,
                                    imageUrl: prescription.imageUrl,
                                    headersFuture: imageHeadersFuture,
                                    collapsible: false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 62,
                                child: buildReviewColumnChildren(
                                  padding: const EdgeInsets.only(bottom: 12),
                                ),
                              ),
                            ],
                          ),
                        )
                      : buildReviewColumnChildren(
                          padding: AppTheme.pagePadding(context)
                              .copyWith(top: 18, bottom: 12),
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

class _OriginalPrescriptionCard extends StatefulWidget {
  const _OriginalPrescriptionCard({
    this.imageBytes,
    this.imageUrl,
    this.headersFuture,
    required this.collapsible,
  });

  final Uint8List? imageBytes;
  final String? imageUrl;
  final Future<Map<String, String>?>? headersFuture;
  final bool collapsible;

  @override
  State<_OriginalPrescriptionCard> createState() =>
      _OriginalPrescriptionCardState();
}

class _OriginalPrescriptionCardState extends State<_OriginalPrescriptionCard> {
  bool _expanded = true;

  bool get _hasImage =>
      widget.imageBytes != null ||
      (widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty);

  void _openFullscreen() {
    if (!_hasImage) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 760),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.description_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ảnh đơn thuốc gốc',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Cuộn hoặc kéo để phóng to và đối chiếu từng dòng thuốc',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFF334155)),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _PrescriptionSourceImage(
                        imageBytes: widget.imageBytes,
                        imageUrl: widget.imageUrl,
                        headersFuture: widget.headersFuture,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  size: 19,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Ảnh đơn thuốc gốc',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              if (_hasImage)
                TextButton.icon(
                  onPressed: _openFullscreen,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryDark,
                    backgroundColor: AppTheme.primaryLight,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.zoom_in_rounded, size: 17),
                  label: const Text(
                    'Phóng to',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              if (widget.collapsible) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: _expanded ? 'Thu gọn' : 'Mở rộng',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          if (!widget.collapsible || _expanded) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _hasImage ? _openFullscreen : null,
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  minHeight: _hasImage ? 180 : 120,
                  maxHeight: widget.collapsible ? 240 : 480,
                ),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: _hasImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _PrescriptionSourceImage(
                          imageBytes: widget.imageBytes,
                          imageUrl: widget.imageUrl,
                          headersFuture: widget.headersFuture,
                        ),
                      )
                    : const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.image_not_supported_outlined,
                              size: 30,
                              color: AppTheme.textSecondary,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Chưa có ảnh đơn thuốc gốc',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            if (_hasImage) ...[
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(
                    Icons.touch_app_outlined,
                    size: 15,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Nhấn vào ảnh để phóng to và đối chiếu với danh sách thuốc.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _PrescriptionSourceImage extends StatelessWidget {
  const _PrescriptionSourceImage({
    this.imageBytes,
    this.imageUrl,
    this.headersFuture,
  });

  final Uint8List? imageBytes;
  final String? imageUrl;
  final Future<Map<String, String>?>? headersFuture;

  @override
  Widget build(BuildContext context) {
    if (imageBytes != null) {
      return Image.memory(
        imageBytes!,
        fit: BoxFit.contain,
      );
    }
    final url = imageUrl;
    if (url == null || url.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<Map<String, String>?>(
      future: headersFuture,
      builder: (context, snapshot) {
        if (headersFuture != null &&
            snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          );
        }
        return Image.network(
          url,
          headers: snapshot.data,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Không tải được ảnh đơn thuốc gốc',
                style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
              ),
            ),
          ),
        );
      },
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        boxShadow: AppTheme.primaryGlow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'AI đã tìm thấy',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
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
                onDark: true,
              ),
              const SizedBox(width: 28),
              _Stat(
                label: 'Tạm tính',
                value: formatPrice(estimatedTotal),
                onDark: true,
              ),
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
    this.onDark = false,
  });

  final String label;
  final String value;
  final bool highlight;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: onDark
                ? Colors.white.withValues(alpha: 0.85)
                : AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: onDark
                ? (highlight ? const Color(0xFFFEF08A) : Colors.white)
                : (highlight ? AppTheme.warning : AppTheme.primaryDark),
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
              style: TextStyle(fontSize: 13.5, height: 1.48, color: AppTheme.textBody),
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

    final unitConfirmCount = provider.reviewItems
        .where((item) => item.needsChoice && item.hasDirectCatalogMatch)
        .length;
    final ingredientSuggestionCount = provider.reviewItems
        .where(
          (item) =>
              item.needsChoice &&
              !item.hasDirectCatalogMatch &&
              item.suggestions.isNotEmpty,
        )
        .length;
    final notFoundCount = provider.reviewItems
        .where((item) => item.needsChoice && item.suggestions.isEmpty)
        .length;
    final stockIssues = provider.reviewItems
        .where((item) => item.exceedsStock)
        .length;
    final missingQty = provider.reviewItems
        .where((item) => !item.isRejected && !item.hasKnownQuantity)
        .length;

    final messages = <String>[
      if (unitConfirmCount > 0)
        '$unitConfirmCount thuốc đã có trong kho nhưng lệch đơn vị - chọn sản phẩm bên dưới để xác nhận quy đổi',
      if (ingredientSuggestionCount > 0)
        '$ingredientSuggestionCount thuốc có gợi ý cùng hoạt chất - kiểm tra và chọn sản phẩm phù hợp',
      if (notFoundCount > 0)
        '$notFoundCount thuốc chưa tìm thấy trong kho - chọn sản phẩm khác hoặc bỏ qua',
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
      decoration: AppTheme.softCardDecoration(
        radius: AppTheme.radiusMd,
        borderColor: item.needsChoice ? AppTheme.warning : AppTheme.cardBorder,
        borderWidth: item.needsChoice ? 1.5 : 1.0,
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
                        fontSize: 13.5,
                        color: AppTheme.textSecondary,
                        height: 1.45,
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
                style: const TextStyle(fontSize: 13.5, color: AppTheme.warning, height: 1.45),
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
                              ? 'Rx · Thuốc kê đơn'
                              : 'Rx · Tạm hết hàng')
                          : item.saleClassification == 'OTC'
                              ? (item.canPurchaseOnline
                                  ? 'OTC · Đủ điều kiện bán trực tuyến'
                                  : 'OTC · Tạm hết hàng')
                              : (item.canPurchaseOnline
                                  ? 'Đủ điều kiện bán trực tuyến'
                                  : 'Tạm hết hàng'),
                      color: item.canPurchaseOnline
                          ? AppTheme.primary
                          : AppTheme.warning,
                    ),
                  ),
                ],
                if (item.isMatched &&
                    (item.unitMismatch ||
                        (item.unitWarning?.isNotEmpty ?? false))) ...[
                  _UnitMismatchBanner(
                    warning: item.unitWarning ??
                        'Lệch đơn vị: Đơn kê theo ${item.detectedUnit ?? '?'}, '
                            'nhà thuốc bán theo ${item.unit ?? '?'} — vui lòng kiểm tra lại số lượng',
                  ),
                  const SizedBox(height: 10),
                ],
                if (item.isMatched &&
                    (item.conversionNotice?.isNotEmpty ?? false)) ...[
                  _ConversionNoticeBanner(message: item.conversionNotice!),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    const Text(
                      'Số lượng:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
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
                  Text(
                    item.hasIngredientSuggestions
                        ? 'Gợi ý theo thành phần hoạt chất:'
                        : item.unitMismatch
                            ? 'Xác nhận sản phẩm & quy đổi đơn vị:'
                            : 'Chọn sản phẩm phù hợp:',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: item.hasIngredientSuggestions
                          ? AppTheme.primaryDark
                          : AppTheme.warning,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SuggestionList(
                    suggestions: item.suggestions,
                    detectedUnit: item.detectedUnit,
                    suggestionNotice: item.suggestionNotice,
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
    final (badge, color) = item.hasDirectCatalogMatch
        ? ('Xác nhận đơn vị', AppTheme.warning)
        : item.needsChoice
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
                if (item.hasDirectCatalogMatch) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Khớp kho: ${item.suggestions.first.name}'
                    ' · ${formatMatchScore(item.suggestions.first.matchScore)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ] else if (item.medicineName != null &&
                    item.medicineName != item.detectedName) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Điểm đối chiếu ${formatMatchScore(item.matchScore)}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 12.5,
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

class _ConversionNoticeBanner extends StatelessWidget {
  const _ConversionNoticeBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.calculate_outlined,
              size: 16,
              color: AppTheme.primaryDark,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryDark,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitMismatchBanner extends StatelessWidget {
  const _UnitMismatchBanner({required this.warning});

  final String warning;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.swap_horiz_rounded,
              size: 16,
              color: AppTheme.warning,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              warning,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.warning,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionList extends StatelessWidget {
  const _SuggestionList({
    required this.suggestions,
    required this.onSelect,
    this.detectedUnit,
    this.suggestionNotice,
  });

  final List<MedicineSuggestion> suggestions;
  final ValueChanged<MedicineSuggestion> onSelect;
  final String? detectedUnit;
  final String? suggestionNotice;

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) {
      return const Text(
        'Không tìm thấy sản phẩm tương tự trong kho',
        style: TextStyle(fontSize: 13.5, color: AppTheme.textSecondary),
      );
    }

    final notice = suggestionNotice ??
        suggestions
            .map((s) => s.safetyNotice)
            .where((n) => n != null && n.isNotEmpty)
            .cast<String?>()
            .firstWhere((_) => true, orElse: () => null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notice != null && notice.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppTheme.primaryDark,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    notice,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textBody,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        for (final suggestion in suggestions.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => onSelect(suggestion),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: suggestion.unitMismatch
                        ? AppTheme.warning.withValues(alpha: 0.45)
                        : AppTheme.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.add_circle_outline_rounded,
                            size: 19,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                suggestion.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              if (suggestion.genericName != null &&
                                  suggestion.genericName!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Hoạt chất: ${suggestion.genericName}'
                                  '${suggestion.dosage != null && suggestion.dosage!.isNotEmpty ? ' • ${suggestion.dosage}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                              if (suggestion.packagingSpec != null &&
                                  suggestion.packagingSpec!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Quy cách: ${suggestion.packagingSpec}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textBody,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 3),
                              Text(
                                '${formatPrice(suggestion.price)}'
                                '${suggestion.unit != null && suggestion.unit!.isNotEmpty ? '/${suggestion.unit}' : ''}'
                                ' • còn ${suggestion.stock} • '
                                '${suggestion.saleClassification == 'RX' ? (suggestion.canPurchaseOnline ? 'Rx mở bán trực tuyến' : 'Rx không bán trực tuyến') : suggestion.canPurchaseOnline ? 'OTC bán trực tuyến' : 'Chưa bán trực tuyến'}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!suggestion.isIngredientMatch &&
                                suggestion.matchScore > 0)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  'Đối chiếu ${formatMatchScore(suggestion.matchScore)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusPill),
                              ),
                              child: const Text(
                                'Chọn',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (suggestion.matchLabel != null &&
                        suggestion.matchLabel!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: suggestion.isSameIngredient
                              ? const Color(0xFFCCFBF1)
                              : AppTheme.primaryLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusPill),
                          border: Border.all(
                            color: suggestion.isSameIngredient
                                ? const Color(0xFF99F6E4)
                                : const Color(0xFFBFDBFE),
                          ),
                        ),
                        child: Text(
                          suggestion.matchLabel!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: suggestion.isSameIngredient
                                ? const Color(0xFF0F766E)
                                : AppTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                    if (suggestion.unitMismatch) ...[
                      const SizedBox(height: 8),
                      _UnitMismatchBanner(
                        warning: suggestion.unitWarning ??
                            'Lệch đơn vị: Đơn kê theo ${detectedUnit ?? '?'}, '
                                'nhà thuốc bán theo ${suggestion.unit ?? '?'} — vui lòng kiểm tra lại số lượng',
                      ),
                    ],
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
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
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
