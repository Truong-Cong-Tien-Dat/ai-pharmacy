/// Chi tiết đơn hàng, chọn QR/COD, thanh toán, theo dõi 4 bước & báo cáo sự cố.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/order_provider.dart';
import '../widgets/payment_widgets.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.autoOpenQr = false,
  });

  final int orderId;
  final bool autoOpenQr;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  String? _error;
  bool _isLoading = true;
  bool _isPaying = false;
  bool _isReportingIssue = false;
  bool _openedInitialQr = false;
  String _selectedMethod = 'QR';
  String? _draftRecipientName;
  String? _draftRecipientPhone;
  String? _draftShippingAddress;

  AuthProvider? _maybeAuthProvider(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<AuthProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  RecipientData _effectiveRecipient(
    BuildContext context,
    Order order, {
    bool listen = false,
  }) {
    final user = _maybeAuthProvider(context, listen: listen)?.user;
    String? pick(String? primary, String? fallback) =>
        (primary != null && primary.trim().isNotEmpty)
            ? primary.trim()
            : ((fallback != null && fallback.trim().isNotEmpty)
                ? fallback.trim()
                : null);

    return RecipientData(
      name: pick(
        _draftRecipientName ?? order.recipientName ?? order.customerName,
        order.isDraft ? user?.fullName : null,
      ),
      phone: pick(
        _draftRecipientPhone ?? order.recipientPhone,
        order.isDraft ? user?.phone : null,
      ),
      address: pick(
        _draftShippingAddress ?? order.shippingAddress,
        order.isDraft ? user?.address : null,
      ),
    );
  }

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
      if (order != null) {
        _draftRecipientName = order.recipientName;
        _draftRecipientPhone = order.recipientPhone;
        _draftShippingAddress = order.shippingAddress;
      }
      final method = order?.paymentMethod?.toUpperCase();
      if (method == 'QR' || method == 'COD') {
        _selectedMethod = method!;
      }
    });

    if (widget.autoOpenQr &&
        !_openedInitialQr &&
        order != null &&
        order.canPay &&
        order.isQr &&
        order.qrPaymentUrl != null) {
      _openedInitialQr = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openQrDialog(order);
      });
    }
  }

  Future<void> _openQrDialog(Order order) async {
    final paid = await showQrPaymentDialog(context, order: order);
    if (!mounted) return;
    if (paid) {
      showSuccess(context, 'Thanh toán thành công');
      await context.read<OrderProvider>().load();
    }
    if (mounted) _load();
  }

  /// Xử lý nút thanh toán/đặt hàng theo phương thức đang chọn (`QR` hoặc `COD`).
  Future<void> _handlePaymentAction() async {
    final order = _order;
    if (order == null || _isPaying) return;

    // Nếu đơn đã là QR PENDING_PAYMENT có sẵn qrPaymentUrl và người dùng vẫn
    // chọn QR thì mở thẳng hộp thoại QR luôn.
    if (order.canPay &&
        _selectedMethod == 'QR' &&
        order.isQr &&
        (order.qrPaymentUrl?.isNotEmpty ?? false)) {
      await _openQrDialog(order);
      return;
    }

    final recipient = _effectiveRecipient(context, order);
    setState(() => _isPaying = true);
    final result = await context.read<OrderProvider>().checkoutDraftWithResult(
          order.id,
          paymentMethod: _selectedMethod,
          recipientName: recipient.name,
          recipientPhone: recipient.phone,
          shippingAddress: recipient.address,
        );
    if (!mounted) return;
    setState(() => _isPaying = false);

    if (result.error != null || result.order == null) {
      showError(context, result.error ?? 'Không cập nhật được thanh toán');
      return;
    }

    final updated = result.order!;
    setState(() {
      _order = updated;
      _draftRecipientName = updated.recipientName;
      _draftRecipientPhone = updated.recipientPhone;
      _draftShippingAddress = updated.shippingAddress;
    });

    if (_selectedMethod == 'COD') {
      showSuccess(context, 'Đặt hàng COD thành công — đơn đang chờ xác nhận');
      _load();
      return;
    }

    await _openQrDialog(updated);
  }

  Future<void> _cancel() async {
    final isCodPending = _order?.isCod == true && _order?.isPendingConfirmation == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Huỷ đơn hàng?'),
        content: Text(
          isCodPending
              ? 'Đơn COD này sẽ được huỷ và hoàn trả số lượng sản phẩm vào kho.'
              : 'Bạn có chắc muốn huỷ đơn này?',
        ),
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

  Future<void> _editDraftRecipient(Order order) async {
    final current = _effectiveRecipient(context, order);
    final updatedData = await showEditRecipientDialog(
      context,
      initialName: current.name,
      initialPhone: current.phone,
      initialAddress: current.address,
      onSave: (data) async {
        final res = await context.read<OrderProvider>().updateDraftRecipient(
              order.id,
              recipientName: data.name,
              recipientPhone: data.phone,
              shippingAddress: data.address,
            );
        if (res.error != null || res.order == null) {
          return res.error ?? 'Không cập nhật được thông tin nhận hàng';
        }
        if (mounted) {
          setState(() {
            _order = res.order;
            _draftRecipientName = res.order!.recipientName;
            _draftRecipientPhone = res.order!.recipientPhone;
            _draftShippingAddress = res.order!.shippingAddress;
          });
        }
        return null;
      },
    );
    if (updatedData != null && mounted) {
      showSuccess(context, 'Đã cập nhật thông tin nhận hàng cho đơn này');
    }
  }

  Future<void> _reportIssueDialog() async {
    final order = _order;
    if (order == null || _isReportingIssue) return;

    final submittedText = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportIssueDialog(),
    );

    if (submittedText == null || !mounted) return;

    setState(() => _isReportingIssue = true);
    final res = await context
        .read<OrderProvider>()
        .reportIssue(order.id, issueReportText: submittedText);
    if (!mounted) return;
    setState(() => _isReportingIssue = false);

    if (res.error != null) {
      showError(context, res.error!);
      return;
    }
    if (res.order != null) {
      setState(() => _order = res.order);
    }
    showSuccess(context, 'Đã gửi báo cáo sự cố. Admin sẽ kiểm tra và xử lý.');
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
    final showStepper = order.trackingStepIndex >= 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: AppTheme.pagePadding(context).copyWith(top: 28, bottom: 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Đơn hàng ${order.orderNo}',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                if (order.canReportIssue)
                  Tooltip(
                    message: 'Báo cáo chưa nhận được hàng / thất thoát',
                    child: OutlinedButton.icon(
                      onPressed: _isReportingIssue ? null : _reportIssueDialog,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.error,
                        side: const BorderSide(color: AppTheme.error),
                        shape: const StadiumBorder(),
                      ),
                      icon: Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppTheme.error,
                          shape: BoxShape.circle,
                        ),
                        child: const Text(
                          '!',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      label: const Text('Báo cáo sự cố'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            if (showStepper) ...[
              ShopeeOrderStepper(order: order),
              const SizedBox(height: 16),
            ],

            // --- Trạng thái ---
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.softCardDecoration(
                radius: AppTheme.radiusMd,
                borderColor: order.isCancelled
                    ? AppTheme.error.withValues(alpha: 0.32)
                    : order.canPay
                        ? AppTheme.warning.withValues(alpha: 0.35)
                        : order.isDelivered
                            ? AppTheme.success.withValues(alpha: 0.32)
                            : AppTheme.cardBorder,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: order.isCancelled
                          ? AppTheme.error.withValues(alpha: 0.12)
                          : order.canPay
                              ? AppTheme.warning.withValues(alpha: 0.12)
                              : order.isDelivered
                                  ? AppTheme.success.withValues(alpha: 0.12)
                                  : AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      order.isCancelled
                          ? Icons.cancel_outlined
                          : order.canPay
                              ? Icons.pending_actions_rounded
                              : Icons.check_circle,
                      color: order.isCancelled
                          ? AppTheme.error
                          : order.canPay
                              ? AppTheme.warning
                              : order.isDelivered
                                  ? AppTheme.success
                                  : AppTheme.primaryDark,
                    ),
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
                            color: order.isCancelled
                                ? AppTheme.error
                                : order.canPay
                                    ? AppTheme.warning
                                    : order.isDelivered
                                        ? AppTheme.success
                                        : AppTheme.primaryDark,
                          ),
                        ),
                        Text(
                          formatDateTime(order.createdAt),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (order.isDelivered && order.canReportIssue)
                    IconButton(
                      tooltip: 'Báo cáo chưa nhận được hàng / thất thoát',
                      onPressed: _isReportingIssue ? null : _reportIssueDialog,
                      icon: const CircleAvatar(
                        radius: 15,
                        backgroundColor: AppTheme.error,
                        child: Text(
                          '!',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // --- Trạng thái sự cố nếu có ---
            if (order.hasOpenIssue) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Đang chờ Admin kiểm tra sự cố',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.error,
                            ),
                          ),
                          if (order.issueReportText?.isNotEmpty == true) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Nội dung: ${order.issueReportText}',
                              style: const TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ],
                          if (order.issueReportedAt != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Gửi lúc: ${formatDateTime(order.issueReportedAt!)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (order.hasResolvedIssue) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.success.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: AppTheme.success,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Admin đã xử lý sự cố',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.success,
                            ),
                          ),
                          if (order.issueReportText?.isNotEmpty == true) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Phản ánh trước đó: ${order.issueReportText}',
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
                ),
              ),
            ],

            // --- Nguồn ---
            if (order.fromPrescription) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Đơn tạo từ đơn thuốc AI #${order.prescriptionId}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ],

            // --- Sản phẩm ---
            const SizedBox(height: 20),
            const Text(
              'SẢN PHẨM',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            if (order.items.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
                child: const Text(
                  'Không có thông tin sản phẩm',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
                decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
                child: Column(
                  children: order.items
                      .map((item) => OrderItemProductRow(
                            item: item,
                            bottomPadding: 14,
                          ))
                      .toList(),
                ),
              ),

            // --- Thông tin nhận hàng ---
            if (!order.isDraft) ...[
              const SizedBox(height: 20),
              Builder(
                builder: (context) {
                  final recipient =
                      _effectiveRecipient(context, order, listen: true);
                  return RecipientInfoCard(
                    recipientName: recipient.name,
                    recipientPhone: recipient.phone,
                    shippingAddress: recipient.address,
                  );
                },
              ),
            ],

            // --- Tổng tiền ---
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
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

            if (order.isDraft) ...[
              const SizedBox(height: 16),
              Builder(
                builder: (context) {
                  final recipient =
                      _effectiveRecipient(context, order, listen: true);
                  return RecipientInfoCard(
                    recipientName: recipient.name,
                    recipientPhone: recipient.phone,
                    shippingAddress: recipient.address,
                    onEdit: _isPaying ? null : () => _editDraftRecipient(order),
                  );
                },
              ),
            ],

            if (order.isDraft || order.canPay) ...[
              const SizedBox(height: 16),
              PaymentMethodSelector(
                selectedMethod: _selectedMethod,
                onChanged: (m) => setState(() => _selectedMethod = m),
              ),
            ],

            if (order.paymentMethodLabel != null ||
                order.paymentStatus != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (order.paymentMethodLabel != null)
                      Text(
                        'Hình thức: ${order.paymentMethodLabel}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (order.paymentStatus != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Trạng thái thanh toán: ${order.paymentStatusLabel}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                    if (order.transactionCode?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Mã giao dịch: ${order.transactionCode}',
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
          ],
        ),
      ),
    );
  }

  Widget? _buildActions(BuildContext context) {
    final order = _order!;
    final canCancel = order.canCancel;
    final showPayCta = order.isDraft || order.canPay;

    if (!showPayCta && !canCancel) return null;

    final primaryLabel = _selectedMethod == 'COD'
        ? 'Xác nhận đặt hàng COD'
        : 'Thanh toán bằng mã QR · ${formatPrice(order.totalAmount)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppTheme.border.withValues(alpha: 0.85)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.textPrimary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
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
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Huỷ đơn'),
                    ),
                  ),
                  if (showPayCta) const SizedBox(width: 12),
                ],
                if (showPayCta)
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isPaying ? null : _handlePaymentAction,
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      child: _isPaying
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(primaryLabel),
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

class _ReportIssueDialog extends StatefulWidget {
  const _ReportIssueDialog();

  @override
  State<_ReportIssueDialog> createState() => _ReportIssueDialogState();
}

class _ReportIssueDialogState extends State<_ReportIssueDialog> {
  final _controller = TextEditingController();
  String? _validationError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.length < 3) {
      setState(() => _validationError = 'Vui lòng nhập ít nhất 3 ký tự');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Row(
        children: [
          Icon(Icons.report_problem_rounded, color: AppTheme.error),
          SizedBox(width: 8),
          Expanded(child: Text('Báo cáo sự cố đơn hàng')),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vui lòng mô tả cụ thể tình trạng (ví dụ: chưa nhận được hàng, thiếu thuốc, hư hỏng bao bì...):',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLines: 4,
              autofocus: true,
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
              decoration: InputDecoration(
                hintText: 'Nhập nội dung phản ánh...',
                errorText: _validationError,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
          onPressed: _submit,
          child: const Text('Gửi báo cáo'),
        ),
      ],
    );
  }
}
