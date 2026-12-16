/// Shared widgets for QR/COD payment selection, QR polling modal, and 4-step Shopee order tracking.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../providers/order_provider.dart';

/// Bộ chọn phương thức thanh toán rõ ràng: QR vs COD.
class PaymentMethodSelector extends StatelessWidget {
  const PaymentMethodSelector({
    super.key,
    required this.selectedMethod,
    required this.onChanged,
    this.compact = false,
  });

  final String selectedMethod;
  final ValueChanged<String> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Phương thức thanh toán',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _PaymentOptionTile(
          title: 'Thanh toán qua mã QR',
          subtitle: compact
              ? 'Quét QR bằng điện thoại'
              : 'Quét mã QR bằng camera điện thoại hoặc xác nhận nhanh',
          icon: Icons.qr_code_2_rounded,
          selected: selectedMethod == 'QR',
          compact: compact,
          onTap: () => onChanged('QR'),
        ),
        const SizedBox(height: 8),
        _PaymentOptionTile(
          title: 'Thanh toán khi nhận hàng (COD)',
          subtitle: compact
              ? 'Trừ kho giữ hàng · trả tiền mặt khi nhận'
              : 'Giữ hàng ngay và thanh toán tiền mặt khi giao hàng',
          icon: Icons.local_shipping_outlined,
          selected: selectedMethod == 'COD',
          compact: compact,
          onTap: () => onChanged('COD'),
        ),
      ],
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 8 : 11,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 18,
              color: selected ? AppTheme.primary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 10),
            Icon(
              icon,
              size: 20,
              color: selected ? AppTheme.primaryDark : AppTheme.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppTheme.primaryDark
                          : AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mở hộp thoại mã QR thanh toán và tự động polling mỗi 2 giây.
///
/// Trả về `true` nếu thanh toán thành công (qua điện thoại hoặc nút Demo).
Future<bool> showQrPaymentDialog(
  BuildContext context, {
  required Order order,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _QrPaymentDialog(order: order),
  );
  return result == true;
}

class _QrPaymentDialog extends StatefulWidget {
  const _QrPaymentDialog({required this.order});

  final Order order;

  @override
  State<_QrPaymentDialog> createState() => _QrPaymentDialogState();
}

class _QrPaymentDialogState extends State<_QrPaymentDialog> {
  Timer? _timer;
  bool _inFlight = false;
  bool _submittingFallback = false;
  bool _closed = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _pollOrder());
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _pollOrder() async {
    if (_closed || _inFlight || _submittingFallback || !mounted) return;
    _inFlight = true;
    try {
      final fresh = await context.read<OrderProvider>().detail(widget.order.id);
      if (_closed || !mounted || fresh == null) return;
      if (fresh.trackingStepIndex >= 0 ||
          fresh.status == Order.statusPendingConfirmation) {
        _closed = true;
        _timer?.cancel();
        Navigator.of(context).pop(true);
      } else if (fresh.isCancelled) {
        _closed = true;
        _timer?.cancel();
        Navigator.of(context).pop(false);
      }
    } finally {
      _inFlight = false;
    }
  }

  Future<void> _confirmDemoFallback() async {
    if (_submittingFallback || _closed) return;
    setState(() {
      _submittingFallback = true;
      _inlineError = null;
    });
    final error = await context
        .read<OrderProvider>()
        .pay(widget.order.id, method: 'QR');
    if (_closed || !mounted) return;
    if (error == null) {
      _closed = true;
      _timer?.cancel();
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submittingFallback = false;
      _inlineError = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final qrUrl = widget.order.qrPaymentUrl?.trim();
    final txCode = widget.order.transactionCode ?? '';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Quét mã QR thanh toán',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Đơn ${widget.order.orderNo}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Số tiền cần thanh toán',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPrice(widget.order.totalAmount),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: qrUrl != null && qrUrl.isNotEmpty
                    ? QrImageView(
                        data: qrUrl,
                        size: 168,
                        backgroundColor: Colors.white,
                      )
                    : const SizedBox(
                        width: 168,
                        height: 168,
                        child: Center(
                          child: Text(
                            'Chưa tạo được URL QR',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
              ),
              if (txCode.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Mã giao dịch: $txCode',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
              if (qrUrl != null && qrUrl.isNotEmpty) ...[
                const SizedBox(height: 4),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: qrUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã sao chép đường dẫn thanh toán QR'),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      qrUrl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Mở camera điện thoại quét QR để xác nhận (tự cập nhật mỗi 2s)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (_inlineError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _inlineError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppTheme.error),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _submittingFallback ? null : _confirmDemoFallback,
                  icon: _submittingFallback
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Xác nhận đã chuyển khoản (Demo)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thanh tiến trình 4 bước kiểu Shopee:
/// Chờ xác nhận -> Chờ lấy hàng -> Chờ giao hàng -> Đã giao.
class ShopeeOrderStepper extends StatelessWidget {
  const ShopeeOrderStepper({super.key, required this.order});

  final Order order;

  static const _steps = <(String, IconData)>[
    ('Chờ xác nhận', Icons.fact_check_outlined),
    ('Chờ lấy hàng', Icons.inventory_2_outlined),
    ('Chờ giao hàng', Icons.local_shipping_outlined),
    ('Đã giao', Icons.check_circle_outline),
  ];

  @override
  Widget build(BuildContext context) {
    final activeStep = order.trackingStepIndex;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 3,
                          color: i == 0
                              ? Colors.transparent
                              : (activeStep >= i
                                  ? AppTheme.primary
                                  : AppTheme.border),
                        ),
                      ),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: activeStep >= i
                              ? (activeStep == 3 && i == 3
                                  ? AppTheme.success
                                  : AppTheme.primary)
                              : AppTheme.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: activeStep >= i
                                ? (activeStep == 3 && i == 3
                                    ? AppTheme.success
                                    : AppTheme.primary)
                                : AppTheme.border,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          _steps[i].$2,
                          size: 17,
                          color: activeStep >= i
                              ? Colors.white
                              : AppTheme.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 3,
                          color: i == _steps.length - 1
                              ? Colors.transparent
                              : (activeStep > i
                                  ? AppTheme.primary
                                  : AppTheme.border),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _steps[i].$1,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: activeStep == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: activeStep >= i
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dữ liệu người nhận cho một đơn hàng cụ thể.
class RecipientData {
  const RecipientData({
    this.name,
    this.phone,
    this.address,
  });

  final String? name;
  final String? phone;
  final String? address;
}

/// Khối hiển thị Thông tin nhận hàng dùng chung ở Giỏ hàng & Chi tiết đơn hàng.
class RecipientInfoCard extends StatelessWidget {
  const RecipientInfoCard({
    super.key,
    this.recipientName,
    this.recipientPhone,
    this.shippingAddress,
    this.onEdit,
    this.compact = false,
  });

  final String? recipientName;
  final String? recipientPhone;
  final String? shippingAddress;
  final VoidCallback? onEdit;
  final bool compact;

  String _display(String? raw) =>
      (raw == null || raw.trim().isEmpty) ? 'Chưa cập nhật' : raw.trim();

  @override
  Widget build(BuildContext context) {
    final p = compact ? 10.0 : 14.0;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(p),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                size: 16,
                color: AppTheme.primaryDark,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Thông tin nhận hàng',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              if (onEdit != null)
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Thay đổi'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 4 : 8),
          _RecipientDetailRow(
            label: 'Người nhận',
            value: _display(recipientName),
          ),
          const SizedBox(height: 4),
          _RecipientDetailRow(
            label: 'SĐT nhận hàng',
            value: _display(recipientPhone),
          ),
          const SizedBox(height: 4),
          _RecipientDetailRow(
            label: 'Địa chỉ giao hàng',
            value: _display(shippingAddress),
          ),
          if (onEdit != null) ...[
            SizedBox(height: compact ? 4 : 6),
            const Text(
              'Chỉ áp dụng cho đơn hàng này, không thay đổi địa chỉ mặc định của tài khoản.',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecipientDetailRow extends StatelessWidget {
  const _RecipientDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Hộp thoại chỉnh sửa thông tin nhận hàng riêng cho một đơn hàng.
Future<RecipientData?> showEditRecipientDialog(
  BuildContext context, {
  String? initialName,
  String? initialPhone,
  String? initialAddress,
  Future<String?> Function(RecipientData data)? onSave,
}) {
  return showDialog<RecipientData>(
    context: context,
    builder: (_) => _EditRecipientDialog(
      initialName: initialName,
      initialPhone: initialPhone,
      initialAddress: initialAddress,
      onSave: onSave,
    ),
  );
}

class _EditRecipientDialog extends StatefulWidget {
  const _EditRecipientDialog({
    this.initialName,
    this.initialPhone,
    this.initialAddress,
    this.onSave,
  });

  final String? initialName;
  final String? initialPhone;
  final String? initialAddress;
  final Future<String?> Function(RecipientData data)? onSave;

  @override
  State<_EditRecipientDialog> createState() => _EditRecipientDialogState();
}

class _EditRecipientDialogState extends State<_EditRecipientDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _phoneController = TextEditingController(text: widget.initialPhone ?? '');
    _addressController = TextEditingController(
      text: widget.initialAddress ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final data = RecipientData(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
    );

    if (widget.onSave == null) {
      Navigator.of(context).pop(data);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await widget.onSave!(data);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).pop(data);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Thay đổi thông tin nhận hàng'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppTheme.primaryDark,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chỉ áp dụng cho đơn hàng này, không thay đổi địa chỉ mặc định của tài khoản',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Tên người nhận *',
                    hintText: 'Nhập tên người nhận hàng',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.length < 2) {
                      return 'Vui lòng nhập tên người nhận';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại',
                    hintText: 'Ví dụ: 0901234567',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return null;
                    if (!RegExp(r'^[0-9+\-\s()]{8,20}$').hasMatch(v)) {
                      return 'Số điện thoại không hợp lệ (8-20 chữ số)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Địa chỉ giao hàng *',
                    hintText: 'Số nhà, đường, phường/xã, quận/huyện, tỉnh/thành',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) {
                      return 'Vui lòng nhập địa chỉ giao hàng';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          icon: _saving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check, size: 16),
          label: const Text('Áp dụng'),
        ),
      ],
    );
  }
}
