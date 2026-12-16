/// Danh sách đơn hàng của tôi (mục 6.6, mục 14).
///
/// Nhóm theo trạng thái để người dùng thấy ngay đơn nào cần hành động.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/order_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrderProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();

    const filters = <(String, String?)>[
      ('Tất cả', null),
      ('Nháp', Order.statusDraft),
      ('Chờ thanh toán', Order.statusPendingPayment),
      ('Chờ xác nhận', Order.statusPendingConfirmation),
      ('Chờ lấy hàng', Order.statusPreparing),
      ('Chờ giao hàng', Order.statusShipping),
      ('Đã giao', Order.statusDelivered),
      ('Đã hủy', Order.statusCancelled),
    ];
    return CustomerShell(
      activeTab: CustomerTab.orders,
      title: 'Đơn hàng',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentWidth),
          child: Padding(
            padding: AppTheme.pagePadding(context).copyWith(top: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đơn hàng của tôi',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                const Text('Theo dõi đơn nháp, thanh toán giả lập và lịch sử mua.',
                    style: TextStyle(color: AppTheme.textSecondary)),
                const SizedBox(height: 20),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in filters) ...[
                        ChoiceChip(
                          label: Text(filter.$1),
                          selected: provider.statusFilter == filter.$2,
                          onSelected: (_) => provider.load(status: filter.$2),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: provider.isLoading && provider.orders.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : provider.error != null
                          ? ErrorView(
                              message: provider.error!,
                              onRetry: () => provider.load(
                                  status: provider.statusFilter),
                            )
                          : provider.orders.isEmpty
                              ? const EmptyState(
                                  icon: Icons.receipt_long_outlined,
                                  title: 'Chưa có đơn hàng',
                                  message: 'Đơn hàng sẽ xuất hiện tại đây sau khi tạo.',
                                )
                              : RefreshIndicator(
                                  onRefresh: () => provider.load(
                                      status: provider.statusFilter),
                                  child: ListView.separated(
                                    itemCount: provider.orders.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (context, index) =>
                                        _OrderCard(order: provider.orders[index]),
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
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).pushNamed('/orders/${order.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Đơn ${order.orderNo}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (order.paymentMethod != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusPill),
                        ),
                        child: Text(
                          order.paymentMethod!.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    _statusBadge(order),
                  ],
                ),
              if (order.hasOpenIssue || order.hasResolvedIssue) ...[
                const SizedBox(height: 8),
                order.hasOpenIssue
                    ? StatusBadge.error('Đang khiếu nại (!)')
                    : StatusBadge.success('Đã xử lý sự cố'),
              ],
              const SizedBox(height: 10),

              // Nguồn đơn: AI hay giỏ hàng (mục 14).
              Row(
                children: [
                  Icon(
                    order.fromPrescription
                        ? Icons.auto_awesome_rounded
                        : Icons.shopping_bag_outlined,
                    size: 14,
                    color: order.fromPrescription
                        ? AppTheme.primary
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    order.source.isEmpty
                        ? (order.fromPrescription ? 'AI Prescription' : 'Giỏ hàng')
                        : order.source,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  Text(
                    ' • ${formatDateTime(order.createdAt)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),

              Row(
                children: [
                  Text(
                    '${order.items.length} sản phẩm',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatPrice(order.totalAmount),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ],
              ),

              if (order.canPay) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context)
                        .pushNamed('/orders/${order.id}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Thanh toán'),
                  ),
                ),
              ],
              if (order.isDraft) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pushNamed('/orders/${order.id}'),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Tiếp tục mua'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _statusBadge(Order order) => switch (order.status) {
        Order.statusPendingPayment => StatusBadge.pending('Chờ thanh toán'),
        Order.statusPendingConfirmation =>
          StatusBadge.pending('Chờ xác nhận'),
        Order.statusPreparing => StatusBadge.pending('Chờ lấy hàng'),
        Order.statusShipping => StatusBadge(
          label: 'Chờ giao hàng',
          color: AppTheme.primary,
          icon: Icons.local_shipping_outlined,
        ),
        Order.statusDelivered => StatusBadge.success('Đã giao'),
        Order.statusCancelled => StatusBadge.error('Đã huỷ'),
        Order.statusDraft => StatusBadge.neutral('Nháp'),
        _ => StatusBadge.neutral(order.statusLabel),
      };
}
