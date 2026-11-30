/// Chi tiết đơn hàng & thanh toán (mục 6.6, mục 38).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/order_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  String? _error;
  bool _isLoading = true;
  bool _isPaying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final provider = context.read<OrderProvider>();
    final order = await provider.detail(widget.orderId);
    if (!mounted) return;
    setState(() {
      _order = order;
      _error = order == null ? provider.detailError : null;
      _isLoading = false;
    });
  }

  /// Thanh toán giả lập (mục 38): gọi API rồi làm mới chi tiết.
  Future<void> _pay() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận thanh toán'),
        content: Text(
          'Thanh toán ${formatPrice(_order?.totalAmount ?? 0)} cho đơn '
          '${_order?.orderNo ?? ''}?\n\n'
          'Đây là giao dịch giả lập trong phiên bản MVP, không trừ tiền thật.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Thanh toán'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isPaying = true);

    final error = await context.read<OrderProvider>().pay(widget.orderId);

    if (!mounted) return;
    setState(() => _isPaying = false);

    if (error != null) {
      showError(context, error);
      return;
    }

    showSuccess(context, 'Thanh toán thành công');
    _load();
  }

  Future<void> _checkoutDraft() async {
    if (_isPaying) return;
    setState(() => _isPaying = true);
    final error = await context.read<OrderProvider>().checkoutDraft(widget.orderId);
    if (!mounted) return;
    setState(() => _isPaying = false);
    if (error != null) {
      showError(context, error);
      return;
    }
    showSuccess(context, 'Đơn đã sẵn sàng để thanh toán giả lập');
    _load();
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Huỷ đơn hàng?'),
        content: const Text('Bạn có chắc muốn huỷ đơn này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Giữ đơn'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Huỷ đơn'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await context.read<OrderProvider>().cancel(widget.orderId);
    if (!mounted) return;

    if (error != null) {
      showError(context, error);
      return;
    }
    showSuccess(context, 'Đã huỷ đơn hàng');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return CustomerShell(
      activeTab: CustomerTab.orders,
      title: 'Chi tiết đơn hàng',
      showBack: true,
      showBottomNav: false,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _order == null
                  ? const EmptyState(
                      icon: Icons.error_outline,
                      title: 'Không tìm thấy đơn hàng',
                    )
                  : _buildContent(context),
      bottomAction: _order == null ? null : _buildActions(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final order = _order!;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
      padding: AppTheme.pagePadding(context).copyWith(top: 28, bottom: 40),
      children: [
        Text('Đơn hàng ${order.orderNo}',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 20),
        // --- Trạng thái ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: order.canPay
                ? AppTheme.warning.withValues(alpha: 0.08)
                : AppTheme.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                order.canPay ? Icons.pending_actions_rounded : Icons.check_circle,
                color: order.canPay ? AppTheme.warning : AppTheme.primaryDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.statusLabel,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color:
                            order.canPay ? AppTheme.warning : AppTheme.primaryDark,
                      ),
                    ),
                    Text(
                      formatDateTime(order.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // --- Nguồn ---
        if (order.fromPrescription) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  size: 16, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(
                'Đơn tạo từ đơn thuốc AI #${order.prescriptionId}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ],

        // --- Sản phẩm ---
        const SizedBox(height: 20),
        const Text(
          'SẢN PHẨM',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),

        if (order.items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Không có thông tin sản phẩm',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ...order.items.map((item) => _OrderItemRow(item: item)),

        // --- Địa chỉ ---
        if (order.shippingAddress != null) ...[
          const SizedBox(height: 20),
          const Text(
            'ĐỊA CHỈ NHẬN',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 16, color: AppTheme.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  order.shippingAddress!,
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ],

        // --- Tổng tiền ---
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Text(
                'Tổng cộng',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                formatPrice(order.totalAmount),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryDark,
                ),
              ),
            ],
          ),
        ),

        if (order.isDraft || order.canPay) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: AppTheme.primaryDark),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Thanh toán giả lập (MOCK) — Không thu tiền thật.\n'
                    'Hệ thống kiểm tra lại phân loại thuốc, giới hạn mua, giá và tồn kho khi xác nhận thanh toán.',
                    style: TextStyle(fontSize: 12, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (order.paymentStatus != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.receipt_outlined,
                  size: 16, color: AppTheme.textSecondary),
              const SizedBox(width: 8),
              Text(
                'Thanh toán: ${order.paymentStatusLabel}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ],
        ),
      ),
    );
  }

  Widget? _buildActions(BuildContext context) {
    final order = _order!;
    final canCancel = order.isDraft || order.canPay;

    if (!order.canPay && !canCancel) return null;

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
                if (canCancel) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.error,
                        side: const BorderSide(color: AppTheme.error),
                      ),
                      child: const Text('Huỷ đơn'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                if (order.isDraft || order.canPay)
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isPaying
                          ? null
                          : order.isDraft
                              ? _checkoutDraft
                              : _pay,
                      child: _isPaying
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(order.isDraft
                              ? 'Tiếp tục mua'
                              : 'Thanh toán ${formatPrice(order.totalAmount)}'),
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

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.medication_rounded,
              size: 20,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.medicineName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.quantity} x ${formatPrice(item.unitPrice)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatPrice(item.totalPrice),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
