import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../cart/providers/cart_provider.dart';
import '../providers/medicine_provider.dart';

class MedicineDetailScreen extends StatefulWidget {
  const MedicineDetailScreen({super.key, required this.medicineId});
  final int medicineId;
  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  Medicine? _medicine;
  PurchaseEligibility? _eligibility;
  bool _eligibilityLoading = false;
  bool _loading = true;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<MedicineProvider>();
    final item = await provider.detail(
      widget.medicineId,
    );
    final eligibility = item == null
        ? null
        : await provider.eligibility(item.id, quantity: _quantity);
    if (!mounted) return;
    setState(() {
      _medicine = item;
      _eligibility = eligibility;
      _loading = false;
    });
  }

  Future<void> _setQuantity(int value) async {
    setState(() {
      _quantity = value;
      _eligibility = null;
      _eligibilityLoading = true;
    });
    final eligibility = await context
        .read<MedicineProvider>()
        .eligibility(widget.medicineId, quantity: value);
    if (!mounted || value != _quantity) return;
    setState(() {
      _eligibility = eligibility;
      _eligibilityLoading = false;
    });
  }

  Future<void> _add() async {
    final item = _medicine;
    if (item == null) return;
    final error = await context.read<CartProvider>().addItem(
      item,
      quantity: _quantity,
    );
    if (!mounted) return;
    if (error == null) {
      showSuccess(context, 'Đã thêm ${item.name} vào giỏ');
    } else {
      showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomerShell(
      activeTab: CustomerTab.catalog,
      title: 'Chi tiết sản phẩm',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _medicine == null
          ? ErrorView(
              message: 'Không tải được thông tin sản phẩm.',
              onRetry: () {
                setState(() => _loading = true);
                _load();
              },
            )
          : SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Padding(
                    padding: AppTheme.pagePadding(context)
                        .copyWith(top: 32, bottom: 48),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final wide = box.maxWidth >= 720;
                        return wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _image(_medicine!)),
                                  const SizedBox(width: 36),
                                  Expanded(child: _details(_medicine!)),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _image(_medicine!),
                                  const SizedBox(height: 24),
                                  _details(_medicine!),
                                ],
                              );
                      },
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _image(Medicine item) => AspectRatio(
    aspectRatio: 1.25,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      child: Container(
        color: AppTheme.surface,
        child: item.imageUrl?.isNotEmpty == true
            ? Image.network(
                item.imageUrl!,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const _Fallback(),
              )
            : const _Fallback(),
      ),
    ),
  );

  Widget _details(Medicine item) {
    final otc = item.saleClassification == 'OTC';
    final rx = item.saleClassification == 'RX';
    final classificationText = otc
        ? 'Thuốc không kê đơn'
        : rx
        ? 'Thuốc kê đơn'
        : 'Chưa xác định phân loại';
    final canAdd = item.canPurchaseOnline &&
        _quantity <= item.stock &&
        !_eligibilityLoading &&
        _eligibility?.canPurchase == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.categoryName ?? 'Sản phẩm',
          style: const TextStyle(
            color: AppTheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          item.displayName,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (item.brandName?.isNotEmpty == true) ...[
          const SizedBox(height: 7),
          Text(
            'Hãng: ${item.brandName}',
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          formatPrice(item.price),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppTheme.primaryDark,
          ),
        ),
        Text(
          'Giá cho mỗi ${item.unit}',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusBadge(
              label: classificationText,
              color: otc ? AppTheme.primary : AppTheme.warning,
            ),
            StatusBadge(
              label: item.inStock ? 'Còn hàng: ${item.stock}' : 'Hết hàng',
              color: item.inStock ? AppTheme.success : AppTheme.error,
            ),
          ],
        ),
        if (!item.canPurchaseOnline) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Text(
              rx
                  ? 'Thuốc kê đơn không được thanh toán trực tuyến. Quét đơn in máy chỉ hỗ trợ nhận diện và đối chiếu thông tin.'
                  : !otc
                      ? 'Sản phẩm chưa được phân loại, hiện không thể đặt mua trực tuyến.'
                      : item.customerRestrictionReason ??
                          'Sản phẩm chưa đủ điều kiện bán trực tuyến.',
              style: const TextStyle(height: 1.5),
            ),
          ),
        ],
        if (item.canPurchaseOnline &&
            (item.purchaseLimitEnabled ||
                (!_eligibilityLoading &&
                    (_eligibility == null || !_eligibility!.canPurchase)))) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: _eligibilityLoading
                ? const Text('Đang kiểm tra giới hạn mua...')
                : _eligibility == null
                    ? Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Chưa kiểm tra được điều kiện mua. Vui lòng thử lại.',
                            ),
                          ),
                          TextButton(
                            onPressed: () => _setQuantity(_quantity),
                            child: const Text('Kiểm tra lại'),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_eligibility!.purchaseLimitEnabled) ...[
                            Text(
                              'Giới hạn: ${_eligibility!.maxQuantity} ${_eligibility!.unit} / ${_eligibility!.periodDays} ngày',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Đã mua: ${_eligibility!.alreadyPurchased} · Còn có thể mua: ${_eligibility!.remainingQuantity} ${_eligibility!.unit}',
                            ),
                          ],
                          if (!_eligibility!.canPurchase &&
                              _eligibility!.message != null) ...[
                            if (_eligibility!.purchaseLimitEnabled)
                              const SizedBox(height: 6),
                            Text(_eligibility!.message!,
                                style: const TextStyle(color: AppTheme.error)),
                          ],
                          if (!_eligibility!.canPurchase &&
                              _eligibility!.nextEligibleLocalAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Có thể mua lại từ: ${formatDateTime(_eligibility!.nextEligibleLocalAt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
          ),
        ],
        const SizedBox(height: 24),
        if (item.canPurchaseOnline)
          Row(
            children: [
              const Text(
                'Số lượng',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 16),
              QuantityStepper(
                quantity: _quantity,
                max: item.stock,
                onChanged: _setQuantity,
              ),
            ],
          ),
        if (item.canPurchaseOnline) const SizedBox(height: 16),
        if (otc)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canAdd ? _add : null,
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(!item.inStock
                  ? 'Tạm hết hàng'
                  : item.onlineSaleAllowed
                      ? 'Thêm vào giỏ'
                      : 'Không bán trực tuyến'),
            ),
          ),
        if (rx)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, '/prescription/scan'),
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Quét đơn thuốc in máy'),
            ),
          ),
        const SizedBox(height: 32),
        Text(
          'Thông tin sản phẩm',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (item.genericName?.isNotEmpty == true)
                  _InfoRow('Hoạt chất', item.genericName!),
                if (item.dosage?.isNotEmpty == true)
                  _InfoRow('Hàm lượng', item.dosage!),
                if (item.dosageForm?.isNotEmpty == true)
                  _InfoRow('Dạng bào chế', item.dosageForm!),
                _InfoRow('Đơn vị bán', item.unit),
                _InfoRow('Phân loại', classificationText),
              ],
            ),
          ),
        ),
        if (item.description?.isNotEmpty == true) ...[
          const SizedBox(height: 24),
          Text('Mô tả', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(item.description!, style: const TextStyle(height: 1.5)),
        ],
      ],
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback();
  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(Icons.medication_outlined, size: 88, color: AppTheme.primary),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
