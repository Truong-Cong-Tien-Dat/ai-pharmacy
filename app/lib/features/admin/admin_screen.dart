/// Màn hình quản trị (mục 6.8, mục 57).
///
/// MVP tập trung hai nhóm việc có giá trị cao nhất:
/// - Cập nhật trạng thái đơn hàng (đơn đã thanh toán cần chuyển sang xử lý).
/// - Xem kết quả & lỗi quét đơn thuốc để biết AI cần cải thiện ở đâu.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/services/api_services.dart';
import '../../shared/widgets/common_widgets.dart';
import '../auth/providers/auth_provider.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    @visibleForTesting this.pickMedicineImageForTest,
  });

  final Future<({Uint8List bytes, String name})?> Function()?
  pickMedicineImageForTest;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminApi _api = AdminApi(context.read<ApiClient>());
  final _medicineSearch = TextEditingController();
  final _imagePicker = ImagePicker();

  List<Order> _orders = [];
  List<Prescription> _prescriptions = [];
  List<Medicine> _medicines = [];
  List<Medicine> _inventory = [];
  List<MedicineCategory> _categories = [];
  int _medicineTotal = 0;
  int _medicinePage = 1;
  int _inventoryTotal = 0;
  int _inventoryPage = 1;
  int _section = 0;
  String? _orderFilter;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _medicineSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _api.listOrders(),
        _api.listPrescriptions(),
        _api.listMedicines(search: _medicineSearch.text.trim()),
        _api.listCategories(),
        _api.listInventory(search: _medicineSearch.text.trim()),
      ]);

      if (!mounted) return;
      setState(() {
        _orders = results[0] as List<Order>;
        _prescriptions = results[1] as List<Prescription>;
        final medicines = results[2]
            as ({List<Medicine> items, int total});
        _medicines = medicines.items;
        _medicineTotal = medicines.total;
        _medicinePage = 1;
        _categories = results[3] as List<MedicineCategory>;
        final inventory = results[4]
            as ({List<Medicine> items, int total});
        _inventory = inventory.items;
        _inventoryTotal = inventory.total;
        _inventoryPage = 1;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMoreMedicines() async {
    if (_medicines.length >= _medicineTotal) return;
    try {
      final next = _medicinePage + 1;
      final result = await _api.listMedicines(
          search: _medicineSearch.text.trim(), page: next);
      if (!mounted) return;
      setState(() {
        _medicines = [..._medicines, ...result.items];
        _medicineTotal = result.total;
        _medicinePage = next;
      });
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    }
  }

  Future<void> _loadMoreInventory() async {
    if (_inventory.length >= _inventoryTotal) return;
    try {
      final next = _inventoryPage + 1;
      final result = await _api.listInventory(
          search: _medicineSearch.text.trim(), page: next);
      if (!mounted) return;
      setState(() {
        _inventory = [..._inventory, ...result.items];
        _inventoryTotal = result.total;
        _inventoryPage = next;
      });
    } on ApiException catch (e) {
      if (mounted) showError(context, e.message);
    }
  }

  Future<({Uint8List bytes, String name})?> _pickMedicineImage() async {
    final override = widget.pickMedicineImageForTest;
    if (override != null) {
      return override();
    }
    final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      if (mounted) showError(context, 'Ảnh đã chọn không có dữ liệu.');
      return null;
    }
    return (bytes: bytes, name: picked.name);
  }

  Future<void> _updateStatus(Order order, String status) async {
    try {
      await _api.updateOrderStatus(orderId: order.id, status: status);
      if (!mounted) return;
      showSuccess(context, 'Đã cập nhật đơn ${order.orderNo}');
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      showError(context, e.message);
    }
  }

  Future<void> _resolveIssue(Order order) async {
    try {
      await _api.resolveOrderIssue(order.id);
      if (!mounted) return;
      showSuccess(context, 'Đã xác nhận xử lý sự cố cho đơn ${order.orderNo}');
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthProvider>().user?.isAdmin != true) {
      return const Scaffold(
        body: MedicalPageBackground(
          child: EmptyState(
            icon: Icons.lock_outline,
            title: 'Không có quyền quản trị',
          ),
        ),
      );
    }
    const labels = [
      'Tổng quan', 'Quản lý thuốc', 'Danh mục',
      'Tồn kho', 'Đơn hàng', 'Giám sát AI',
    ];
    const icons = [
      Icons.dashboard_outlined, Icons.medication_outlined,
      Icons.category_outlined, Icons.inventory_2_outlined,
      Icons.receipt_long_outlined, Icons.document_scanner_outlined,
    ];
    final desktop = MediaQuery.sizeOf(context).width >= 1000;
    final content = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? ErrorView(message: _error!, onRetry: _load)
            : switch (_section) {
                0 => _buildDashboard(),
                1 => _buildMedicinesTab(),
                2 => _buildCategoriesTab(),
                3 => _buildInventoryTab(),
                4 => _buildOrdersTab(),
                _ => _buildPrescriptionsTab(),
              };
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: Text(desktop ? 'AI Pharmacy · Quản trị' : labels[_section]),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppTheme.navBorder,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới dữ liệu',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      drawer: desktop
          ? null
          : Drawer(
              backgroundColor: AppTheme.surface,
              child: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
                            child: Text(
                              'KHÔNG GIAN QUẢN TRỊ',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          for (var i = 0; i < labels.length; i++)
                            _SidebarItem(
                              icon: icons[i],
                              label: labels[i],
                              selected: i == _section,
                              onTap: () {
                                Navigator.pop(context);
                                setState(() => _section = i);
                              },
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        color: AppTheme.error,
                      ),
                      title: const Text(
                        'Đăng xuất',
                        style: TextStyle(
                          color: AppTheme.error,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        _logout(context);
                      },
                    ),
                  ],
                ),
              ),
            ),
      body: desktop
          ? Row(children: [
              Material(
                color: AppTheme.surface,
                child: Container(
                  width: 248,
                  decoration: const BoxDecoration(
                    border: Border(
                      right: BorderSide(color: AppTheme.navBorder),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          children: [
                            const Padding(
                              padding: EdgeInsets.fromLTRB(20, 8, 20, 14),
                              child: Text(
                                'ĐIỀU HƯỚNG',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            for (var i = 0; i < labels.length; i++)
                              _SidebarItem(
                                icon: icons[i],
                                label: labels[i],
                                selected: i == _section,
                                onTap: () => setState(() => _section = i),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: ListTile(
                          shape: const StadiumBorder(),
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: AppTheme.error,
                          ),
                          title: const Text(
                            'Đăng xuất',
                            style: TextStyle(
                              color: AppTheme.error,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _logout(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(child: MedicalPageBackground(child: content)),
            ])
          : MedicalPageBackground(child: content),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text('Bạn sẽ thoát khỏi không gian quản trị.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<AuthProvider>().logout();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Widget _adminList(List<Widget> children) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(
            padding: const EdgeInsets.all(28),
            children: children,
          ),
        ),
      );

  Widget _buildDashboard() => _adminList([
        Text('Tổng quan quản trị',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text(
          'Số liệu từ API; đơn hàng và lượt quét tính theo danh sách đã tải.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900 ? 4 : 2;
          final width = (constraints.maxWidth - (columns - 1) * 16) / columns;
          return Wrap(spacing: 16, runSpacing: 16, children: [
            _MetricCard(
              'Sản phẩm',
              '$_medicineTotal',
              Icons.medication_rounded,
              width: width,
              iconColor: AppTheme.primary,
              iconBg: const Color(0xFFEFF6FF),
            ),
            _MetricCard(
              'Danh mục',
              '${_categories.length}',
              Icons.category_rounded,
              width: width,
              iconColor: const Color(0xFF0891B2),
              iconBg: const Color(0xFFECFEFF),
            ),
            _MetricCard(
              'Đơn hàng',
              '${_orders.length}',
              Icons.receipt_long_rounded,
              width: width,
              iconColor: AppTheme.success,
              iconBg: const Color(0xFFE4F6F4),
            ),
            _MetricCard(
              'Lượt quét',
              '${_prescriptions.length}',
              Icons.document_scanner_rounded,
              width: width,
              iconColor: AppTheme.primaryDark,
              iconBg: const Color(0xFFEFF6FF),
            ),
          ]);
        }),
        const SizedBox(height: 30),
        Text('Truy cập nhanh', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final (index, label, icon) in [
            (1, 'Quản lý thuốc', Icons.medication_outlined),
            (2, 'Danh mục', Icons.category_outlined),
            (3, 'Tồn kho', Icons.inventory_2_outlined),
            (4, 'Đơn hàng', Icons.receipt_long_outlined),
            (5, 'Giám sát AI', Icons.document_scanner_outlined),
          ])
            _QuickAccessChip(
              icon: icon,
              label: label,
              onTap: () => setState(() => _section = index),
            ),
        ]),
        const SizedBox(height: 30),
        Text('Hoạt động gần đây',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          final orders = _orders
              .where((order) => order.status == Order.statusPendingConfirmation)
              .take(3)
              .toList();
          final scans = _prescriptions.take(3).toList();
          final orderPanel = _dashboardPanel(
            title: 'Đơn chờ xác nhận',
            icon: Icons.receipt_long_rounded,
            empty: 'Chưa có đơn chờ xác nhận cần xử lý.',
            onOpen: () => setState(() => _section = 4),
            rows: [
              for (final order in orders)
                _dashboardRow(
                  order.orderNo.isEmpty ? 'Đơn #${order.id}' : order.orderNo,
                  '${formatPrice(order.totalAmount)} · ${formatDateTime(order.createdAt)}',
                  badge: StatusBadge.pending(order.statusLabel),
                ),
            ],
          );
          final scanPanel = _dashboardPanel(
            title: 'Lượt quét gần đây',
            icon: Icons.document_scanner_rounded,
            empty: 'Chưa có lượt quét nào.',
            onOpen: () => setState(() => _section = 5),
            rows: [
              for (final scan in scans)
                _dashboardRow(
                  scan.prescriptionNo.isEmpty
                      ? 'Đơn quét #${scan.id}'
                      : scan.prescriptionNo,
                  '${scan.items.length} thuốc · ${formatDateTime(scan.createdAt)}',
                  badge: scan.isFailed
                      ? StatusBadge.error(scan.statusLabel)
                      : StatusBadge.success(scan.statusLabel),
                ),
            ],
          );
          if (constraints.maxWidth < 760) {
            return Column(
                children: [orderPanel, const SizedBox(height: 16), scanPanel]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: orderPanel),
            const SizedBox(width: 16),
            Expanded(child: scanPanel),
          ]);
        }),
      ]);

  Widget _dashboardPanel({
    required String title,
    required IconData icon,
    required String empty,
    required VoidCallback onOpen,
    required List<Widget> rows,
  }) =>
      Container(
        decoration: AppTheme.softCardDecoration(radius: 20),
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppTheme.primary, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            TextButton(onPressed: onOpen, child: const Text('Xem tất cả')),
          ]),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                empty,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
            )
          else
            ...rows,
        ]),
      );

  Widget _dashboardRow(String title, String subtitle, {Widget? badge}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          const CircleAvatar(
            radius: 18,
            backgroundColor: AppTheme.primaryLight,
            child: Icon(Icons.arrow_outward_rounded,
                color: AppTheme.primary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 8),
            badge,
          ],
        ]),
      );

  Widget _buildMedicinesTab() => _adminList([
        Row(children: [
          Expanded(
            child: Text('Quản lý thuốc',
                style: MediaQuery.sizeOf(context).width < 600
                    ? Theme.of(context).textTheme.titleLarge
                    : Theme.of(context).textTheme.headlineMedium),
          ),
          FilledButton.icon(
            onPressed: () => _editMedicine(),
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
            icon: const Icon(Icons.add),
            label: const Text('Thêm thuốc'),
          ),
        ]),
        const SizedBox(height: 8),
        const Text(
          'Phân loại Rx/OTC và chính sách bán trực tuyến theo từng đơn vị bán.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        Container(
          decoration: AppTheme.softCardDecoration(radius: 16),
          child: TextField(
            controller: _medicineSearch,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Tìm tên thuốc, hoạt chất hoặc nhà sản xuất...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
              suffixIcon: IconButton(
                tooltip: 'Tìm kiếm',
                onPressed: _load,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_medicines.isEmpty)
          const EmptyState(icon: Icons.medication_outlined,
              title: 'Chưa có sản phẩm')
        else
          for (final medicine in _medicines)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
              padding: const EdgeInsets.all(18),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 310,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        MedicineThumbnail(
                          imageUrl: medicine.imageUrl,
                          size: 56,
                          borderRadius: 12,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                medicine.displayName,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                medicine.genericName ??
                                    medicine.categoryName ??
                                    '',
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: switch (medicine.saleClassification) {
                      'OTC' => 'OTC · Không kê đơn',
                      'RX' => 'Rx · Kê đơn',
                      _ => 'Chưa phân loại',
                    },
                    color: medicine.saleClassification == 'OTC'
                        ? AppTheme.primary
                        : AppTheme.warning,
                  ),
                  Text(
                    '${formatPrice(medicine.price)} / ${medicine.unit}',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  Text(
                    'Tồn: ${medicine.stock}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textBody,
                    ),
                  ),
                  StatusBadge(
                    label: medicine.canPurchaseOnline
                        ? 'Bán trực tuyến'
                        : 'Không bán trực tuyến',
                    color: medicine.canPurchaseOnline
                        ? AppTheme.success
                        : AppTheme.textSecondary,
                  ),
                  OutlinedButton(
                    onPressed: () => _editMedicine(medicine),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 42),
                    ),
                    child: const Text('Chỉnh sửa'),
                  ),
                ],
              ),
            ),
        if (_medicines.isNotEmpty && _medicines.length < _medicineTotal)
          Center(
            child: OutlinedButton(
              onPressed: _loadMoreMedicines,
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              child: Text('Xem thêm (${_medicines.length}/$_medicineTotal)'),
            ),
          ),
      ]);

  Widget _buildCategoriesTab() => _adminList([
        Row(children: [
          Expanded(
            child: Text('Danh mục thuốc',
                style: MediaQuery.sizeOf(context).width < 600
                    ? Theme.of(context).textTheme.titleLarge
                    : Theme.of(context).textTheme.headlineMedium),
          ),
          FilledButton.icon(
            onPressed: () => _editCategory(),
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
            icon: const Icon(Icons.add),
            label: const Text('Thêm danh mục'),
          ),
        ]),
        const SizedBox(height: 22),
        if (_categories.isEmpty)
          const EmptyState(icon: Icons.category_outlined,
              title: 'Chưa có danh mục')
        else
          for (final category in _categories)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFEFF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.category_rounded,
                      color: Color(0xFF0891B2),
                      size: 20,
                    ),
                  ),
                  title: Text(
                    category.name,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: category.description == null
                      ? null
                      : Text(
                          category.description!,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                  trailing: OutlinedButton(
                    onPressed: () => _editCategory(category),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text('Chỉnh sửa'),
                  ),
                ),
              ),
            ),
      ]);

  Widget _buildInventoryTab() => _adminList([
        Text('Tồn kho',
            style: MediaQuery.sizeOf(context).width < 600
                ? Theme.of(context).textTheme.titleLarge
                : Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text(
          'Số lượng được tính theo đơn vị bán của từng sản phẩm.',
          style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        Container(
          decoration: AppTheme.softCardDecoration(radius: 16),
          child: TextField(
            controller: _medicineSearch,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Tìm tên thuốc, hoạt chất hoặc nhà sản xuất...',
              prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
              suffixIcon: IconButton(
                tooltip: 'Tìm kiếm',
                onPressed: _load,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_inventory.isEmpty)
          const EmptyState(icon: Icons.inventory_2_outlined,
              title: 'Chưa có sản phẩm')
        else
          for (final medicine in _inventory)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  leading: MedicineThumbnail(
                    imageUrl: medicine.imageUrl,
                    size: 48,
                    borderRadius: 12,
                  ),
                  title: Text(
                    medicine.displayName,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Còn ${medicine.stock} ${medicine.unit}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: medicine.stock > 0
                          ? AppTheme.success
                          : AppTheme.error,
                    ),
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => _editStock(medicine),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 40),
                    ),
                    child: const Text('Cập nhật'),
                  ),
                ),
              ),
            ),
        if (_inventory.isNotEmpty && _inventory.length < _inventoryTotal)
          Center(
            child: OutlinedButton(
              onPressed: _loadMoreInventory,
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              child: Text('Xem thêm (${_inventory.length}/$_inventoryTotal)'),
            ),
          ),
      ]);

  Future<void> _editCategory([MedicineCategory? category]) async {
    final name = TextEditingController(text: category?.name ?? '');
    final description = TextEditingController(text: category?.description ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(category == null ? 'Thêm danh mục' : 'Chỉnh sửa danh mục'),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name,
                decoration: const InputDecoration(labelText: 'Tên danh mục')),
            const SizedBox(height: 12),
            TextField(controller: description, maxLines: 3,
                decoration: const InputDecoration(labelText: 'Mô tả')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy')),
          FilledButton(onPressed: () async {
            if (name.text.trim().length < 2) {
              showError(dialogContext, 'Tên danh mục cần ít nhất 2 ký tự');
              return;
            }
            try {
              await _api.saveCategory(
                id: category?.id,
                name: name.text.trim(),
                description: description.text.trim(),
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on ApiException catch (e) {
              if (dialogContext.mounted) showError(dialogContext, e.message);
            }
          }, child: const Text('Lưu')),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    if (saved == true && mounted) _load();
  }

  Future<void> _editStock(Medicine medicine) async {
    final quantity = TextEditingController(text: '${medicine.stock}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Tồn kho · ${medicine.name}'),
        content: SizedBox(width: 400, child: TextField(
          controller: quantity,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: 'Số lượng (${medicine.unit})'),
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy')),
          FilledButton(onPressed: () async {
            final value = int.tryParse(quantity.text.trim());
            if (value == null || value < 0) {
              showError(dialogContext, 'Số lượng phải là số nguyên không âm');
              return;
            }
            try {
              await _api.updateStock(medicineId: medicine.id, quantity: value);
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            } on ApiException catch (e) {
              if (dialogContext.mounted) showError(dialogContext, e.message);
            }
          }, child: const Text('Lưu tồn kho')),
        ],
      ),
    );
    quantity.dispose();
    if (saved == true && mounted) _load();
  }

  Future<void> _editMedicine([Medicine? medicine]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MedicineFormDialog(
        api: _api,
        categories: _categories,
        onPickImage: _pickMedicineImage,
        medicine: medicine,
      ),
    );
    if (saved == true && mounted) _load();
  }

  (String, String)? _nextOrderTransition(Order order) => switch (order.status) {
        Order.statusPendingConfirmation => (
          'Xác nhận đơn',
          Order.statusPreparing,
        ),
        Order.statusPreparing => (
          'Giao cho vận chuyển',
          Order.statusShipping,
        ),
        Order.statusShipping => (
          'Xác nhận đã giao',
          Order.statusDelivered,
        ),
        _ => null,
      };

  Widget _buildOrdersTab() {
    final pendingConfirm = _orders
        .where((o) => o.status == Order.statusPendingConfirmation)
        .toList();
    final inTransit = _orders
        .where((o) =>
            o.status == Order.statusPreparing ||
            o.status == Order.statusShipping)
        .toList();
    final openIssues = _orders.where((o) => o.hasOpenIssue).toList();

    final filters = <(String, String?)>[
      ('Tất cả (${_orders.length})', null),
      ('Sự cố mở (${openIssues.length})', 'ISSUES_OPEN'),
      ('Chờ xác nhận', Order.statusPendingConfirmation),
      ('Chờ lấy hàng', Order.statusPreparing),
      ('Chờ giao hàng', Order.statusShipping),
      ('Đã giao', Order.statusDelivered),
      ('Chờ thanh toán', Order.statusPendingPayment),
      ('Đã hủy', Order.statusCancelled),
    ];

    final filtered = switch (_orderFilter) {
      null => _orders,
      'ISSUES_OPEN' => openIssues,
      final status => _orders.where((o) => o.status == status).toList(),
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(
            padding: const EdgeInsets.all(28),
            children: [
              _StatRow(
                stats: [
                  _StatData(
                    'Chờ xác nhận',
                    '${pendingConfirm.length}',
                    AppTheme.warning,
                  ),
                  _StatData(
                    'Đang chuẩn bị / giao',
                    '${inTransit.length}',
                    AppTheme.primary,
                  ),
                  _StatData(
                    'Sự cố mở (!)',
                    '${openIssues.length}',
                    openIssues.isEmpty ? AppTheme.success : AppTheme.error,
                  ),
                  _StatData('Tổng đơn', '${_orders.length}', AppTheme.primaryDark),
                ],
              ),
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in filters) ...[
                      ChoiceChip(
                        label: Text(filter.$1),
                        selected: _orderFilter == filter.$2,
                        selectedColor: filter.$2 == 'ISSUES_OPEN'
                            ? AppTheme.error.withValues(alpha: 0.16)
                            : null,
                        onSelected: (_) =>
                            setState(() => _orderFilter = filter.$2),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Không có đơn hàng phù hợp bộ lọc',
                  ),
                )
              else
                ...filtered.map((order) {
                  final next = _nextOrderTransition(order);
                  return _OrderRow(
                    order: order,
                    actionLabel: next?.$1,
                    onAction: next == null
                        ? null
                        : () => _updateStatus(order, next.$2),
                    onResolveIssue: order.hasOpenIssue
                        ? () => _resolveIssue(order)
                        : null,
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrescriptionsTab() {
    final failed = _prescriptions.where((p) => p.isFailed).toList();
    final ok = _prescriptions.where((p) => !p.isFailed).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(
            padding: const EdgeInsets.all(28),
            children: [
          // Thống kê giúp biết AI cần cải thiện mảng nào (mục 50).
          _StatRow(
            stats: [
              _StatData('Tổng lượt quét', '${_prescriptions.length}', AppTheme.primary),
              _StatData('Thất bại', '${failed.length}',
                  failed.isEmpty ? AppTheme.success : AppTheme.error),
            ],
          ),
          const SizedBox(height: 20),

          if (failed.isNotEmpty) ...[
            const _SectionTitle('Lượt quét thất bại'),
            ...failed.map(
              (prescription) => _PrescriptionRow(prescription: prescription),
            ),
            const SizedBox(height: 16),
          ],

          if (ok.isNotEmpty) ...[
            const _SectionTitle('Lượt quét thành công'),
            ...ok.map(
              (prescription) => _PrescriptionRow(prescription: prescription),
            ),
          ],

          if (_prescriptions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: EmptyState(
                icon: Icons.document_scanner_outlined,
                title: 'Chưa có lượt quét nào',
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stats});

  final List<_StatData> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final stat in stats) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.softCardDecoration(
                radius: AppTheme.radiusMd,
                color: AppTheme.surface,
              ),
              child: Column(
                children: [
                  Text(
                    stat.value,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: stat.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stat.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (stat != stats.last) const SizedBox(width: 12),
        ],
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? AppTheme.primaryLight : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          shape: const StadiumBorder(),
          dense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          leading: Icon(
            icon,
            size: 21,
            color: selected ? AppTheme.primary : AppTheme.textSecondary,
          ),
          title: Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: selected ? AppTheme.primary : AppTheme.textBody,
            ),
          ),
          selected: selected,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _QuickAccessChip extends StatelessWidget {
  const _QuickAccessChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.softCardDecoration(radius: 14),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          hoverColor: AppTheme.primaryLight,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceTint,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 17, color: AppTheme.primary),
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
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

class _MetricCard extends StatelessWidget {
  const _MetricCard(
    this.label,
    this.value,
    this.icon, {
    required this.width,
    required this.iconColor,
    required this.iconBg,
  });

  final String label;
  final String value;
  final IconData icon;
  final double width;
  final Color iconColor;
  final Color iconBg;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Container(
          decoration: AppTheme.softCardDecoration(radius: 20),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(height: 16),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
}

class _StatData {
  const _StatData(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppTheme.textSecondary,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    this.actionLabel,
    this.onAction,
    this.onResolveIssue,
  });

  final Order order;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onResolveIssue;

  @override
  Widget build(BuildContext context) {
    final hasOpenIssue = order.hasOpenIssue;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppTheme.softCardDecoration(
        radius: AppTheme.radiusMd,
        borderColor: hasOpenIssue ? AppTheme.error : AppTheme.cardBorder,
        borderWidth: hasOpenIssue ? 1.5 : 1.0,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  order.orderNo,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (order.paymentMethod != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      '${order.paymentMethod!.toUpperCase()}'
                      '${order.paymentStatusLabel != null ? ' · ${order.paymentStatusLabel}' : ''}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryDark,
                      ),
                    ),
                  ),
                ],
                if (hasOpenIssue) ...[
                  const SizedBox(width: 8),
                  StatusBadge.error('SỰ CỐ MỞ (!)'),
                ] else if (order.hasResolvedIssue) ...[
                  const SizedBox(width: 8),
                  StatusBadge.success('Đã xử lý sự cố'),
                ],
                const Spacer(),
                switch (order.status) {
                  Order.statusDelivered =>
                    StatusBadge.success(order.statusLabel),
                  Order.statusCancelled =>
                    StatusBadge.error(order.statusLabel),
                  Order.statusPendingPayment ||
                  Order.statusPendingConfirmation ||
                  Order.statusPreparing =>
                    StatusBadge.pending(order.statusLabel),
                  Order.statusShipping => StatusBadge(
                    label: order.statusLabel,
                    color: AppTheme.primary,
                    icon: Icons.local_shipping_outlined,
                  ),
                  _ => StatusBadge.neutral(order.statusLabel),
                },
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${order.customerName?.isNotEmpty == true ? '${order.customerName} • ' : ''}'
              '${order.items.length} sản phẩm • '
              '${formatPrice(order.totalAmount)} • '
              '${formatDateTime(order.createdAt)}',
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Người nhận: ${order.recipientName?.isNotEmpty == true ? order.recipientName! : (order.customerName ?? 'Chưa cập nhật')}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'SĐT nhận hàng: ${order.recipientPhone?.isNotEmpty == true ? order.recipientPhone! : 'Chưa cập nhật'}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textBody,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Địa chỉ giao hàng: ${order.shippingAddress?.isNotEmpty == true ? order.shippingAddress! : 'Chưa cập nhật'}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textBody,
                    ),
                  ),
                ],
              ),
            ),
            if (order.items.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SẢN PHẨM (${order.items.length})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final item in order.items)
                      OrderItemProductRow(item: item, bottomPadding: 10),
                  ],
                ),
              ),
            ],
            if (hasOpenIssue) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.report_problem_rounded,
                          size: 16,
                          color: AppTheme.error,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Phản ánh sự cố từ khách hàng',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.issueReportText ?? '(Không có nội dung)',
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                    if (order.issueReportedAt != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Thời gian báo: ${formatDateTime(order.issueReportedAt!)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                    if (onResolveIssue != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: onResolveIssue,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.error,
                            minimumSize: const Size.fromHeight(38),
                          ),
                          icon: const Icon(Icons.task_alt_rounded, size: 18),
                          label: const Text('Xác nhận đã xử lý sự cố'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (order.hasResolvedIssue &&
                order.issueReportText?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(
                'Sự cố đã xử lý: ${order.issueReportText}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(40),
                  ),
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrescriptionRow extends StatelessWidget {
  const _PrescriptionRow({required this.prescription});

  final Prescription prescription;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                prescription.prescriptionNo.isEmpty
                    ? 'Đơn #${prescription.id}'
                    : prescription.prescriptionNo,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              prescription.isFailed
                  ? StatusBadge.error('Thất bại')
                  : StatusBadge.success('Thành công'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            formatDateTime(prescription.createdAt),
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
            ),
          ),

          // Chi tiết lý do thất bại giúp cải thiện chất lượng OCR.
          if (prescription.isFailed) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                prescription.errorMessage ?? 'Không rõ lý do',
                style: const TextStyle(fontSize: 13.5, color: AppTheme.error),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              '${prescription.items.length} thuốc được nhận diện • '
              '${prescription.matchedCount} khớp kho',
              style: const TextStyle(fontSize: 14, color: AppTheme.textBody),
            ),
          ],
        ],
      ),
    );
  }
}

/// Modal Thêm / Chỉnh sửa thuốc chuẩn Modern Soft Medical Blue kèm Upload & Xem trước ảnh.
class _MedicineFormDialog extends StatefulWidget {
  const _MedicineFormDialog({
    required this.api,
    required this.categories,
    required this.onPickImage,
    this.medicine,
  });

  final AdminApi api;
  final List<MedicineCategory> categories;
  final Future<({Uint8List bytes, String name})?> Function() onPickImage;
  final Medicine? medicine;

  @override
  State<_MedicineFormDialog> createState() => _MedicineFormDialogState();
}

class _MedicineFormDialogState extends State<_MedicineFormDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.medicine?.name ?? '');
  late final TextEditingController _generic =
      TextEditingController(text: widget.medicine?.genericName ?? '');
  late final TextEditingController _brand =
      TextEditingController(text: widget.medicine?.brandName ?? '');
  late final TextEditingController _strength =
      TextEditingController(text: widget.medicine?.dosage ?? '');
  late final TextEditingController _form =
      TextEditingController(text: widget.medicine?.dosageForm ?? '');
  late final TextEditingController _unit =
      TextEditingController(text: widget.medicine?.unit ?? '');
  late final TextEditingController _packagingSpec =
      TextEditingController(text: widget.medicine?.packagingSpec ?? '');
  late final TextEditingController _unitsPerPack = TextEditingController(
    text: widget.medicine?.unitsPerPack?.toString() ?? '',
  );
  late final TextEditingController _blistersPerPack = TextEditingController(
    text: widget.medicine?.blistersPerPack?.toString() ?? '',
  );
  late final TextEditingController _price = TextEditingController(
    text: widget.medicine == null
        ? ''
        : widget.medicine!.price.toStringAsFixed(0),
  );
  late final TextEditingController _stock = TextEditingController(
    text: widget.medicine == null ? '0' : '${widget.medicine!.stock}',
  );
  final TextEditingController _source = TextEditingController();
  late final TextEditingController _max = TextEditingController(
    text: widget.medicine?.maxPurchaseQuantity?.toString() ?? '',
  );
  late final TextEditingController _days = TextEditingController(
    text: widget.medicine?.purchaseLimitDays?.toString() ?? '',
  );
  late final TextEditingController _reason =
      TextEditingController(text: widget.medicine?.restrictionReason ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.medicine?.description ?? '');

  late String _classification =
      widget.medicine?.saleClassification ?? 'UNKNOWN';
  late bool _online = _classification == 'OTC' &&
      (widget.medicine?.onlineSaleAllowed ?? false);
  late bool _limited = widget.medicine?.purchaseLimitEnabled ?? false;
  late int? _categoryId =
      widget.categories.any((c) => c.id == widget.medicine?.categoryId)
          ? widget.medicine?.categoryId
          : null;

  Uint8List? _previewBytes;
  String? _uploadedImageUrl;
  bool _removeImage = false;
  bool _isUploadingImage = false;
  bool _isSaving = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _generic,
      _brand,
      _strength,
      _form,
      _unit,
      _packagingSpec,
      _unitsPerPack,
      _blistersPerPack,
      _price,
      _stock,
      _source,
      _max,
      _days,
      _reason,
      _description,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _selectAndUploadImage() async {
    if (_isUploadingImage || _isSaving) return;
    try {
      final picked = await widget.onPickImage();
      if (picked == null || !mounted) return;
      final previousBytes = _previewBytes;
      final previousRemove = _removeImage;
      setState(() {
        _previewBytes = picked.bytes;
        _removeImage = false;
        _isUploadingImage = true;
      });
      try {
        final imageUrl = await widget.api.uploadMedicineImage(
          bytes: picked.bytes,
          filename: picked.name,
        );
        if (!mounted) return;
        setState(() {
          _uploadedImageUrl = imageUrl;
          _isUploadingImage = false;
        });
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _previewBytes = previousBytes;
          _removeImage = previousRemove;
          _isUploadingImage = false;
        });
        showError(context, e.message);
      }
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingImage = false);
      showError(context, 'Không mở được trình chọn ảnh: $e');
    }
  }

  void _useDefaultImage() {
    if (_isUploadingImage || _isSaving) return;
    setState(() {
      _previewBytes = null;
      _uploadedImageUrl = null;
      _removeImage = true;
    });
  }

  Future<void> _save() async {
    if (_isUploadingImage || _isSaving) return;
    final medicine = widget.medicine;
    final priceValue = double.tryParse(_price.text.trim());
    final stockValue = int.tryParse(_stock.text.trim());
    final unitsPerPackText = _unitsPerPack.text.trim();
    final blistersPerPackText = _blistersPerPack.text.trim();
    final unitsPerPackValue = unitsPerPackText.isEmpty
        ? null
        : int.tryParse(unitsPerPackText);
    final blistersPerPackValue = blistersPerPackText.isEmpty
        ? null
        : int.tryParse(blistersPerPackText);
    final maxValue = int.tryParse(_max.text.trim());
    final daysValue = int.tryParse(_days.text.trim());
    final classificationChanged =
        medicine == null || _classification != medicine.saleClassification;

    if (_name.text.trim().length < 2 ||
        _unit.text.trim().isEmpty ||
        priceValue == null ||
        priceValue < 0 ||
        (unitsPerPackText.isNotEmpty && (unitsPerPackValue ?? 0) < 1) ||
        (blistersPerPackText.isNotEmpty && (blistersPerPackValue ?? 0) < 1) ||
        (medicine == null && (stockValue == null || stockValue < 0)) ||
        (_limited && ((maxValue ?? 0) < 1 || (daysValue ?? 0) < 1)) ||
        (_classification != 'UNKNOWN' &&
            classificationChanged &&
            _source.text.trim().isEmpty)) {
      showError(
        context,
        'Kiểm tra tên, đơn vị, giá, quy cách, nguồn phân loại và giới hạn mua.',
      );
      return;
    }

    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'generic_name': _generic.text.trim(),
      'brand_name': _brand.text.trim(),
      'dosage': _strength.text.trim(),
      'dosage_form': _form.text.trim(),
      'unit': _unit.text.trim(),
      'packaging_spec': _packagingSpec.text.trim().isEmpty
          ? null
          : _packagingSpec.text.trim(),
      'units_per_pack': unitsPerPackValue,
      'blisters_per_pack': blistersPerPackValue,
      'price': priceValue,
      'online_sale_allowed': _online,
      'purchase_limit_enabled': _limited,
      'restriction_reason': _reason.text.trim(),
      if (_uploadedImageUrl != null)
        'image_url': _uploadedImageUrl
      else if (_removeImage)
        'image_url': null,
      if (_description.text.trim().isNotEmpty)
        'description': _description.text.trim(),
      if (_categoryId != null) 'category_id': _categoryId,
      if (medicine == null) 'stock': stockValue,
      if (_limited) 'max_purchase_quantity': maxValue,
      if (_limited) 'purchase_limit_days': daysValue,
      if (classificationChanged) 'sale_classification': _classification,
      if (_classification != 'UNKNOWN' && classificationChanged)
        'classification_source': _source.text.trim(),
    };

    setState(() => _isSaving = true);
    try {
      await widget.api.saveMedicine(body, id: medicine?.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showError(context, e.message);
    }
  }

  Widget _fieldPair(BuildContext context, Widget first, Widget second) {
    if (MediaQuery.sizeOf(context).width < 600) {
      return Column(children: [first, const SizedBox(height: 14), second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 12),
        Expanded(child: second),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    final isEdit = medicine != null;
    final hasCustomOrExistingImage = _previewBytes != null ||
        _uploadedImageUrl != null ||
        (!_removeImage && (medicine?.imageUrl?.isNotEmpty ?? false));
    final imageStatusText = _isUploadingImage
        ? 'Đang tải ảnh lên máy chủ...'
        : _uploadedImageUrl != null
            ? 'Đã tải ảnh mới lên sẵn sàng lưu'
            : (!_removeImage && (medicine?.imageUrl?.isNotEmpty ?? false))
                ? 'Đang dùng ảnh hiện tại của sản phẩm'
                : 'Đang dùng ảnh mặc định (chưa chọn ảnh)';

    return Dialog(
      backgroundColor: AppTheme.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppTheme.navBorder)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.medication_outlined,
                      color: AppTheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEdit ? 'Chỉnh sửa thuốc' : 'Thêm thuốc mới',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Ảnh sản phẩm, quy cách đóng gói và chính sách bán',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: Theme(
                data: Theme.of(context).copyWith(
                  inputDecorationTheme: Theme.of(context).inputDecorationTheme
                      .copyWith(
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                      ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Khu vực Upload & Xem trước ảnh sản phẩm
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: LayoutBuilder(
                          builder: (context, cardBox) {
                            final compact = cardBox.maxWidth < 380;
                            final preview = Stack(
                              alignment: Alignment.center,
                              children: [
                                MedicineThumbnail(
                                  imageUrl: _removeImage
                                      ? null
                                      : (_uploadedImageUrl ??
                                            medicine?.imageUrl),
                                  memoryBytes: _previewBytes,
                                  size: 96,
                                  borderRadius: 16,
                                  padding: 6,
                                ),
                                if (_isUploadingImage)
                                  Container(
                                    width: 96,
                                    height: 96,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                            final controls = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ảnh minh họa sản phẩm',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  imageStatusText,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: _uploadedImageUrl != null
                                        ? AppTheme.success
                                        : AppTheme.textSecondary,
                                    fontWeight: _uploadedImageUrl != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: _isUploadingImage || _isSaving
                                          ? null
                                          : _selectAndUploadImage,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.primaryDark,
                                        backgroundColor: AppTheme.surface,
                                        minimumSize: const Size(0, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Chọn ảnh sản phẩm'),
                                    ),
                                    TextButton.icon(
                                      onPressed: hasCustomOrExistingImage &&
                                              !_isUploadingImage &&
                                              !_isSaving
                                          ? _useDefaultImage
                                          : null,
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppTheme.textSecondary,
                                        minimumSize: const Size(0, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.hide_image_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Dùng ảnh mặc định'),
                                    ),
                                  ],
                                ),
                              ],
                            );
                            if (compact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Center(child: preview),
                                  const SizedBox(height: 14),
                                  controls,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                preview,
                                const SizedBox(width: 16),
                                Expanded(child: controls),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'Tên thuốc *',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _generic,
                        decoration: const InputDecoration(
                          labelText: 'Hoạt chất',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _brand,
                        decoration: const InputDecoration(
                          labelText: 'Nhà sản xuất',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _fieldPair(
                        context,
                        TextField(
                          controller: _strength,
                          decoration: const InputDecoration(
                            labelText: 'Hàm lượng',
                          ),
                        ),
                        TextField(
                          controller: _form,
                          decoration: const InputDecoration(
                            labelText: 'Dạng bào chế',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _fieldPair(
                        context,
                        TextField(
                          controller: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Đơn vị bán *',
                          ),
                        ),
                        TextField(
                          controller: _price,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Giá bán *',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _packagingSpec,
                        decoration: const InputDecoration(
                          labelText: 'Quy cách đóng gói',
                          hintText: 'Ví dụ: Hộp 3 vỉ x 10 viên',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _fieldPair(
                        context,
                        TextField(
                          controller: _unitsPerPack,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Tổng số viên/gói mỗi hộp',
                          ),
                        ),
                        TextField(
                          controller: _blistersPerPack,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Số vỉ mỗi hộp',
                          ),
                        ),
                      ),
                      if (!isEdit) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _stock,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Tồn kho ban đầu',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int?>(
                        initialValue: _categoryId,
                        decoration: const InputDecoration(
                          labelText: 'Danh mục',
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Chưa chọn'),
                          ),
                          for (final category in widget.categories)
                            DropdownMenuItem<int?>(
                              value: category.id,
                              child: Text(category.name),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _categoryId = value),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Phân loại và chính sách mua',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _classification,
                        decoration: const InputDecoration(
                          labelText: 'Phân loại *',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'UNKNOWN',
                            child: Text('Chưa xác định'),
                          ),
                          DropdownMenuItem(
                            value: 'OTC',
                            child: Text('OTC · Không kê đơn'),
                          ),
                          DropdownMenuItem(
                            value: 'RX',
                            child: Text('Rx · Kê đơn'),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _classification = value ?? 'UNKNOWN';
                          if (_classification != 'OTC') _online = false;
                        }),
                      ),
                      if (_classification != 'UNKNOWN' &&
                          (medicine == null ||
                              _classification !=
                                  medicine.saleClassification)) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _source,
                          decoration: const InputDecoration(
                            labelText: 'Nguồn phân loại đã kiểm chứng *',
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Cho phép bán trực tuyến'),
                        subtitle: const Text(
                          'Chỉ thuốc OTC đủ điều kiện mới có thể bật',
                        ),
                        value: _online,
                        onChanged: _classification == 'OTC'
                            ? (value) => setState(() => _online = value)
                            : null,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Giới hạn mua theo thời gian'),
                        value: _limited,
                        onChanged: (value) =>
                            setState(() => _limited = value),
                      ),
                      if (_limited) ...[
                        const SizedBox(height: 8),
                        _fieldPair(
                          context,
                          TextField(
                            controller: _max,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText:
                                  'Tối đa (${_unit.text.trim().isEmpty ? 'đơn vị' : _unit.text.trim()})',
                            ),
                          ),
                          TextField(
                            controller: _days,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Chu kỳ (ngày)',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: _reason,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Lý do hạn chế (nếu có)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _description,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Mô tả sản phẩm (nếu có)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.navBorder)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(100, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Hủy'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed:
                        (_isUploadingImage || _isSaving) ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryDark,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(148, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Lưu sản phẩm'),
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
