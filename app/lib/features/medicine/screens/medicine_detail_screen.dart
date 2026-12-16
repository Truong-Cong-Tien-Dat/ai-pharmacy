import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../auth/providers/auth_provider.dart';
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
    final isAuth = context.read<AuthProvider>().isAuthenticated;
    final item = await provider.detail(widget.medicineId);
    final eligibility = (item == null || !isAuth)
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
    final isAuth = context.read<AuthProvider>().isAuthenticated;
    if (!isAuth) {
      setState(() => _quantity = value);
      return;
    }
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

  Future<void> _add({bool goToCart = false}) async {
    final item = _medicine;
    if (item == null) return;
    if (!context.read<AuthProvider>().isAuthenticated) {
      showError(context, 'Vui lòng đăng nhập để mua sản phẩm');
      Navigator.pushNamed(context, '/login');
      return;
    }
    final error = await context.read<CartProvider>().addItem(
      item,
      quantity: _quantity,
    );
    if (!mounted) return;
    if (error == null) {
      if (goToCart) {
        Navigator.pushNamed(context, '/cart');
      } else {
        showSuccess(context, 'Đã thêm ${item.name} vào giỏ hàng');
      }
    } else {
      showError(context, error);
    }
  }

  bool _canPurchase(Medicine item) {
    final isAuthenticated = context.watch<AuthProvider>().isAuthenticated;
    final explicitlyBlocked = isAuthenticated &&
        _eligibility != null &&
        !_eligibility!.canPurchase;
    return item.canPurchaseOnline &&
        _quantity <= item.stock &&
        !_eligibilityLoading &&
        !explicitlyBlocked;
  }

  @override
  Widget build(BuildContext context) {
    final item = _medicine;
    return CustomerShell(
      activeTab: CustomerTab.catalog,
      title: 'Chi tiết sản phẩm',
      showBack: true,
      showBottomNav: false,
      bottomAction: (!_loading && item != null)
          ? _BottomPurchaseBar(
              totalPrice: item.price * _quantity,
              inStock: item.inStock,
              canAdd: _canPurchase(item),
              onAddToCart: () => _add(goToCart: false),
              onBuyNow: () => _add(goToCart: true),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : item == null
              ? ErrorView(
                  message: 'Không tải được thông tin sản phẩm.',
                  onRetry: () {
                    setState(() => _loading = true);
                    _load();
                  },
                )
              : LayoutBuilder(
                  builder: (context, viewport) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: viewport.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1180),
                              child: Padding(
                                padding: AppTheme.pagePadding(context).copyWith(
                                  top: 24,
                                  bottom: 36,
                                ),
                                child: LayoutBuilder(
                                  builder: (context, box) {
                                    final wide = box.maxWidth >= 840;
                                    if (wide) {
                                      return Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: _showcase(item),
                                          ),
                                          const SizedBox(width: 36),
                                          Expanded(
                                            flex: 6,
                                            child: _details(item),
                                          ),
                                        ],
                                      );
                                    }
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _showcase(item),
                                        const SizedBox(height: 22),
                                        _details(item),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                          const WebAppFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _showcase(Medicine item) {
    final otc = item.saleClassification == 'OTC';
    final rx = item.saleClassification == 'RX';
    final badgeText = otc ? 'OTC' : rx ? 'Rx' : 'Khác';

    return AspectRatio(
      aspectRatio: 1.18,
      child: Container(
        decoration: AppTheme.softCardDecoration(radius: 24),
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceTint,
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.all(16),
          child: Stack(
            children: [
              Center(
                child: item.imageUrl?.isNotEmpty == true
                    ? Image.network(
                        item.imageUrl!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const _Fallback(),
                      )
                    : const _Fallback(),
              ),
              Positioned(
                top: 0,
                left: 0,
                child: StatusBadge(
                  label: otc
                      ? '$badgeText · Không kê đơn'
                      : rx
                          ? '$badgeText · Thuốc kê đơn'
                          : 'Chưa phân loại',
                  color: otc ? AppTheme.primary : AppTheme.warning,
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: StatusBadge(
                  label: item.inStock ? 'Còn ${item.stock}' : 'Hết hàng',
                  color: item.inStock ? AppTheme.success : AppTheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _details(Medicine item) {
    final otc = item.saleClassification == 'OTC';
    final rx = item.saleClassification == 'RX';
    final classificationText = otc
        ? 'Thuốc không kê đơn'
        : rx
            ? 'Thuốc kê đơn'
            : 'Chưa xác định phân loại';
    final isAuthenticated = context.watch<AuthProvider>().isAuthenticated;
    final explicitlyBlocked = isAuthenticated &&
        _eligibility != null &&
        !_eligibility!.canPurchase;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          ),
          child: Text(
            item.categoryName ?? 'Sản phẩm dược phẩm',
            style: const TextStyle(
              color: AppTheme.primaryDark,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          item.displayName,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (item.brandName?.isNotEmpty == true) ...[
          const SizedBox(height: 6),
          Text(
            'Nhà sản xuất / Hãng: ${item.brandName}',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 20),

        // --- Giá bán + Bộ chọn số lượng dạng viên thuốc (- 1 +) ---
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatPrice(item.price),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                    Text(
                      'Đơn vị: ${item.unit}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.canPurchaseOnline)
                QuantityStepper(
                  quantity: _quantity,
                  max: item.stock,
                  onChanged: _setQuantity,
                ),
            ],
          ),
        ),

        if (!item.canPurchaseOnline) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(16),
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
            (!isAuthenticated ||
                item.purchaseLimitEnabled ||
                explicitlyBlocked)) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: !isAuthenticated
                ? const Text(
                    'Sẵn sàng đặt mua trực tuyến. Bấm Mua ngay hoặc Thêm vào giỏ (yêu cầu đăng nhập tài khoản).',
                    style: TextStyle(fontSize: 14, color: AppTheme.textBody),
                  )
                : _eligibilityLoading
                    ? const Text('Đang kiểm tra giới hạn mua...')
                    : _eligibility == null
                        ? const Text('Đang sẵn sàng thêm vào giỏ hàng.')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_eligibility!.purchaseLimitEnabled) ...[
                                Text(
                                  'Giới hạn: ${_eligibility!.maxQuantity} ${_eligibility!.unit} / ${_eligibility!.periodDays} ngày',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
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
                                Text(
                                  _eligibility!.message!,
                                  style: const TextStyle(color: AppTheme.error),
                                ),
                              ],
                              if (!_eligibility!.canPurchase &&
                                  _eligibility!.nextEligibleLocalAt !=
                                      null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Có thể mua lại từ: ${formatDateTime(_eligibility!.nextEligibleLocalAt)}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
          ),
        ],

        if (rx) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, '/prescription/scan'),
              style: TextButton.styleFrom(shape: const StadiumBorder()),
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Hoặc quét đơn thuốc in máy bằng AI'),
            ),
          ),
        ],

        const SizedBox(height: 22),
        Text(
          'Thông số dược phẩm',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
          child: Column(
            children: [
              if (item.genericName?.isNotEmpty == true)
                _InfoRow('Hoạt chất', item.genericName!),
              if (item.dosage?.isNotEmpty == true)
                _InfoRow('Hàm lượng', item.dosage!),
              if (item.dosageForm?.isNotEmpty == true)
                _InfoRow('Dạng bào chế', item.dosageForm!),
              _InfoRow('Đơn vị bán', item.unit),
              if (item.packagingSpec?.isNotEmpty == true)
                _InfoRow('Quy cách đóng gói', item.packagingSpec!),
              _InfoRow('Phân loại', classificationText),
            ],
          ),
        ),

        if (item.description?.isNotEmpty == true) ...[
          const SizedBox(height: 22),
          Text(
            'Hướng dẫn & Chi tiết',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _TabbedDescriptionCard(description: item.description!),
        ],
      ],
    );
  }
}

class _BottomPurchaseBar extends StatelessWidget {
  const _BottomPurchaseBar({
    required this.totalPrice,
    required this.inStock,
    required this.canAdd,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  final double totalPrice;
  final bool inStock;
  final bool canAdd;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          top: BorderSide(color: AppTheme.navBorder),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x122563EB),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 32,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Tổng tạm tính',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatPrice(totalPrice),
                        style: TextStyle(
                          fontSize: compact ? 16 : 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(width: compact ? 12 : 24),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: canAdd ? onAddToCart : null,
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              minimumSize: const Size(0, 48),
                              padding: EdgeInsets.symmetric(
                                horizontal: compact ? 10 : 18,
                              ),
                            ),
                            icon: const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 18,
                            ),
                            label: Text(
                              !inStock
                                  ? 'Hết hàng'
                                  : (compact ? 'Thêm giỏ' : 'Thêm vào giỏ'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: canAdd ? onBuyNow : null,
                            style: FilledButton.styleFrom(
                              shape: const StadiumBorder(),
                              minimumSize: const Size(0, 48),
                              padding: EdgeInsets.symmetric(
                                horizontal: compact ? 10 : 20,
                              ),
                            ),
                            icon: const Icon(Icons.flash_on_rounded, size: 18),
                            label: Text(
                              !inStock ? 'Hết hàng' : 'Mua ngay',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabbedDescriptionCard extends StatefulWidget {
  const _TabbedDescriptionCard({required this.description});

  final String description;

  @override
  State<_TabbedDescriptionCard> createState() => _TabbedDescriptionCardState();
}

class _TabbedDescriptionCardState extends State<_TabbedDescriptionCard> {
  late final List<(String title, String body)> _tabs;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabs = _parseTabs(widget.description);
  }

  List<(String, String)> _parseTabs(String raw) {
    final buckets = <String, List<String>>{};
    final lines = raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);

    String currentTab = 'Công dụng';
    for (final line in lines) {
      final colon = line.indexOf(':');
      if (colon > 0 && colon < 38) {
        final heading = line.substring(0, colon).trim();
        final rest = line.substring(colon + 1).trim();
        final normalized = _normalizeHeading(heading);
        currentTab = normalized;
        if (rest.isNotEmpty) {
          buckets.putIfAbsent(normalized, () => []).add(rest);
        }
      } else {
        buckets.putIfAbsent(currentTab, () => []).add(line);
      }
    }

    if (buckets.isEmpty) {
      return [('Công dụng', raw.trim())];
    }

    const order = ['Công dụng', 'Cách dùng', 'Lưu ý', 'Bảo quản'];
    final ordered = <(String, String)>[];
    for (final key in order) {
      final content = buckets.remove(key);
      if (content != null && content.isNotEmpty) {
        ordered.add((key, content.join('\n')));
      }
    }
    for (final entry in buckets.entries) {
      ordered.add((entry.key, entry.value.join('\n')));
    }
    return ordered;
  }

  String _normalizeHeading(String heading) {
    final lower = heading.toLowerCase();
    if (lower.contains('công dụng') || lower.contains('chỉ định')) {
      return 'Công dụng';
    }
    if (lower.contains('cách dùng') || lower.contains('liều')) {
      return 'Cách dùng';
    }
    if (lower.contains('lưu ý') ||
        lower.contains('chống chỉ định') ||
        lower.contains('cảnh báo')) {
      return 'Lưu ý';
    }
    if (lower.contains('bảo quản')) {
      return 'Bảo quản';
    }
    return heading;
  }

  @override
  Widget build(BuildContext context) {
    final current = _tabs[_selectedIndex.clamp(0, _tabs.length - 1)];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Material(
                  color: _selectedIndex == i
                      ? AppTheme.primary
                      : AppTheme.surfaceTint,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    onTap: () => setState(() => _selectedIndex = i),
                    customBorder: const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Text(
                        _tabs[i].$1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _selectedIndex == i
                              ? Colors.white
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Align(
              key: ValueKey(current.$1),
              alignment: Alignment.centerLeft,
              child: Text(
                current.$2,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.6,
                  color: AppTheme.textBody,
                ),
              ),
            ),
          ),
        ],
      ),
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
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
