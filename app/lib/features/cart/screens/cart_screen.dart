/// Màn hình giỏ hàng (mục 6.5).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/providers/auth_provider.dart';
import '../../order/providers/order_provider.dart';
import '../../order/widgets/payment_widgets.dart';
import '../providers/cart_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../medicine/providers/medicine_provider.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final Map<String, bool?> _eligibilityByItem = {};
  String _paymentMethod = 'QR';
  bool _isSubmitting = false;
  bool _recipientEdited = false;
  String? _customRecipientName;
  String? _customRecipientPhone;
  String? _customShippingAddress;

  AuthProvider? _maybeAuthProvider(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<AuthProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  RecipientData _currentRecipient(BuildContext context, {bool listen = true}) {
    final user = _maybeAuthProvider(context, listen: listen)?.user;
    if (_recipientEdited) {
      return RecipientData(
        name: _customRecipientName,
        phone: _customRecipientPhone,
        address: _customShippingAddress,
      );
    }
    return RecipientData(
      name: user?.fullName,
      phone: user?.phone,
      address: user?.address,
    );
  }

  Future<void> _editRecipient(BuildContext context) async {
    final current = _currentRecipient(context, listen: false);
    final updated = await showEditRecipientDialog(
      context,
      initialName: current.name,
      initialPhone: current.phone,
      initialAddress: current.address,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _recipientEdited = true;
      _customRecipientName = updated.name;
      _customRecipientPhone = updated.phone;
      _customShippingAddress = updated.address;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CartProvider>().load();
    });
  }

  Future<void> _checkout(BuildContext context) async {
    if (_isSubmitting) return;
    final cartProvider = context.read<CartProvider>();
    final orderProvider = context.read<OrderProvider>();

    if (cartProvider.cart.hasStockIssue) {
      showError(context, 'Số lượng vượt tồn kho. Vui lòng kiểm tra lại giỏ hàng.');
      return;
    }

    final recipient = _currentRecipient(context, listen: false);
    setState(() => _isSubmitting = true);
    final order = await orderProvider.checkout(
      recipientName: recipient.name,
      recipientPhone: recipient.phone,
      shippingAddress: recipient.address,
      paymentMethod: _paymentMethod,
    );
    if (!context.mounted) return;
    setState(() => _isSubmitting = false);

    if (order == null) {
      showError(
        context,
        orderProvider.error ?? 'Không tạo được đơn hàng',
      );
      return;
    }

    cartProvider.clearAfterCheckout();

    if (!context.mounted) return;
    await Navigator.of(context).pushNamed(
      '/orders/${order.id}',
      arguments: {
        'autoOpenQr': _paymentMethod == 'QR' && order.canPay,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CartProvider>();
    final cart = provider.cart;
    final canCheckout = !cart.hasStockIssue &&
        !cart.items.any((item) =>
            _eligibilityByItem['${item.id}:${item.quantity}'] == false);

    return CustomerShell(
      activeTab: CustomerTab.catalog,
      title: 'Giỏ hàng',
      showBack: true,
      showBottomNav: false,
      body: provider.isLoading && cart.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : provider.error != null && cart.isEmpty
              ? ErrorView(
                  message: provider.error!,
                  onRetry: provider.load,
                )
          : cart.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Giỏ hàng đang trống',
                  message: 'Chọn sản phẩm đủ điều kiện mua trong danh mục.',
                  action: OutlinedButton(
                    onPressed: () => Navigator.pushNamed(context, '/catalog'),
                    child: const Text('Khám phá sản phẩm'),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final desktop = constraints.maxWidth >= 900;
                    final recipient = _currentRecipient(context);
                    final summary = _CartSummaryBar(
                      desktop: desktop,
                      totalItems: cart.totalItems,
                      totalPrice: cart.totalPrice,
                      paymentMethod: _paymentMethod,
                      isSubmitting: _isSubmitting,
                      recipientName: recipient.name,
                      recipientPhone: recipient.phone,
                      shippingAddress: recipient.address,
                      onEditRecipient: () => _editRecipient(context),
                      onPaymentMethodChanged: (m) =>
                          setState(() => _paymentMethod = m),
                      onCheckout: !canCheckout
                          ? null
                          : () => _checkout(context),
                    );
                    final list = ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: cart.items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = cart.items[index];
                        return _CartItemTile(
                            key: ValueKey(item.id),
                            item: item,
                            onEligibility: (allowed) {
                              if (!mounted) return;
                              setState(() => _eligibilityByItem[
                                  '${item.id}:${item.quantity}'] = allowed);
                            },
                          );
                      },
                    );
                    return Center(
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(maxWidth: AppTheme.contentWidth),
                        child: Padding(
                          padding: AppTheme.pagePadding(context)
                              .copyWith(top: 28, bottom: desktop ? 40 : 0),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text('Giỏ hàng của bạn',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium),
                                  ),
                                  TextButton(
                                    onPressed: () => _confirmClear(context),
                                    child: const Text('Xóa tất cả'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${cart.totalItems} sản phẩm · Điều kiện mua được kiểm tra lại khi tạo đơn và thanh toán',
                                  style: const TextStyle(
                                      color: AppTheme.textSecondary),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Expanded(
                                child: desktop
                                    ? Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(child: list),
                                          const SizedBox(width: 24),
                                          SizedBox(width: 360, child: summary),
                                        ],
                                      )
                                    : list,
                              ),
                              if (!desktop) summary,
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá giỏ hàng?'),
        content: const Text('Tất cả sản phẩm trong giỏ sẽ bị xoá.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final error = await context.read<CartProvider>().clear();
    if (!context.mounted) return;
    if (error != null) showError(context, error);
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({super.key, required this.item, required this.onEligibility});

  final CartItem item;
  final ValueChanged<bool?> onEligibility;

  Future<void> _update(BuildContext context, int quantity) async {
    final error = await context
        .read<CartProvider>()
        .updateQuantity(itemId: item.id, quantity: quantity);

    if (!context.mounted) return;
    if (error != null) showError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: item.imageUrl?.isNotEmpty == true
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(item.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.medication_rounded,
                                  color: AppTheme.primary)),
                        )
                      : const Icon(
                          Icons.medication_rounded,
                          color: AppTheme.primary,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatPrice(item.price)}/${item.unit}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Xoá',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    final error = await context
                        .read<CartProvider>()
                        .removeItem(item.id);
                    if (context.mounted && error != null) {
                      showError(context, error);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                QuantityStepper(
                  quantity: item.quantity,
                  onChanged: (value) => _update(context, value),
                ),
                const Spacer(),
                Text(
                  formatPrice(item.totalPrice),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryDark,
                  ),
                ),
              ],
            ),
            if (item.exceedsStock) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 14, color: AppTheme.error),
                  const SizedBox(width: 6),
                  Text(
                    'Kho chỉ còn ${item.stock}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.error),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            _CartEligibilityNotice(
              key: ValueKey('${item.id}:${item.quantity}'),
              medicineId: item.medicineId,
              quantity: item.quantity,
              onChecked: onEligibility,
            ),
          ],
        ),
      ),
    );
  }
}

class _CartEligibilityNotice extends StatefulWidget {
  const _CartEligibilityNotice({
    super.key,
    required this.medicineId,
    required this.quantity,
    required this.onChecked,
  });
  final int medicineId;
  final int quantity;
  final ValueChanged<bool?> onChecked;

  @override
  State<_CartEligibilityNotice> createState() => _CartEligibilityNoticeState();
}

class _CartEligibilityNoticeState extends State<_CartEligibilityNotice> {
  PurchaseEligibility? _eligibility;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant _CartEligibilityNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.medicineId != widget.medicineId ||
        oldWidget.quantity != widget.quantity) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final id = widget.medicineId;
    final quantity = widget.quantity;
    setState(() {
      _loading = true;
      _eligibility = null;
    });
    final result = await context
        .read<MedicineProvider>()
        .eligibility(id, quantity: quantity);
    if (!mounted || id != widget.medicineId || quantity != widget.quantity) {
      return;
    }
    setState(() {
      _eligibility = result;
      _loading = false;
    });
    widget.onChecked(result?.canPurchase);
  }

  @override
  Widget build(BuildContext context) {
    final eligibility = _eligibility;
    if (_loading) {
      return const Text('Đang kiểm tra điều kiện mua...',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary));
    }
    if (eligibility == null) {
      return const Text('Chưa kiểm tra được điều kiện mua. Backend sẽ kiểm tra lại.',
          style: TextStyle(fontSize: 12, color: AppTheme.warning));
    }
    if (!eligibility.canPurchase) {
      return Text(eligibility.message ?? 'Không đủ điều kiện mua trực tuyến',
          style: const TextStyle(fontSize: 12, color: AppTheme.error));
    }
    if (eligibility.purchaseLimitEnabled) {
      return Text(
        'Giới hạn ${eligibility.maxQuantity} ${eligibility.unit} / ${eligibility.periodDays} ngày · Còn ${eligibility.remainingQuantity} ${eligibility.unit}',
        style: const TextStyle(fontSize: 12, color: AppTheme.primaryDark),
      );
    }
    return const Text('Đủ điều kiện mua ở thời điểm kiểm tra',
        style: TextStyle(fontSize: 12, color: AppTheme.success));
  }
}

class _CartSummaryBar extends StatelessWidget {
  const _CartSummaryBar({
    required this.desktop,
    required this.totalItems,
    required this.totalPrice,
    required this.paymentMethod,
    required this.isSubmitting,
    required this.onPaymentMethodChanged,
    required this.onCheckout,
    this.recipientName,
    this.recipientPhone,
    this.shippingAddress,
    this.onEditRecipient,
  });

  final bool desktop;
  final int totalItems;
  final double totalPrice;
  final String paymentMethod;
  final bool isSubmitting;
  final String? recipientName;
  final String? recipientPhone;
  final String? shippingAddress;
  final VoidCallback? onEditRecipient;
  final ValueChanged<String> onPaymentMethodChanged;
  final VoidCallback? onCheckout;

  @override
  Widget build(BuildContext context) {
    final ctaLabel = paymentMethod == 'COD'
        ? 'Đặt hàng COD'
        : 'Đặt hàng & Tạo mã QR';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: desktop
            ? Border.all(color: AppTheme.border)
            : const Border(top: BorderSide(color: AppTheme.border)),
        borderRadius: desktop ? BorderRadius.circular(14) : null,
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: desktop ? double.infinity : 380,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RecipientInfoCard(
                  recipientName: recipientName,
                  recipientPhone: recipientPhone,
                  shippingAddress: shippingAddress,
                  onEdit: onEditRecipient,
                  compact: !desktop,
                ),
                const SizedBox(height: 12),
                PaymentMethodSelector(
                  selectedMethod: paymentMethod,
                  onChanged: onPaymentMethodChanged,
                  compact: !desktop,
                ),
                const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tổng cộng ($totalItems sản phẩm)',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatPrice(totalPrice),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: isSubmitting ? null : onCheckout,
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          paymentMethod == 'COD'
                              ? Icons.local_shipping_outlined
                              : Icons.qr_code_2_rounded,
                          size: 20,
                        ),
                  label: Text(ctaLabel),
                ),
              ),
              if (onCheckout == null) ...[
                const SizedBox(height: 8),
                const Text(
                  'Kiểm tra tồn kho và điều kiện mua của từng sản phẩm trước khi tạo đơn.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }
}
