/// Màn hình quản trị (mục 6.8, mục 57).
///
/// MVP tập trung hai nhóm việc có giá trị cao nhất:
/// - Cập nhật trạng thái đơn hàng (đơn đã thanh toán cần chuyển sang xử lý).
/// - Xem kết quả & lỗi quét đơn thuốc để biết AI cần cải thiện ở đâu.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/services/api_services.dart';
import '../../shared/widgets/common_widgets.dart';
import '../auth/providers/auth_provider.dart';


class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminApi _api = AdminApi(context.read<ApiClient>());
  final _medicineSearch = TextEditingController();

  List<Order> _orders = [];
  List<Prescription> _prescriptions = [];
  List<Medicine> _medicines = [];
  List<MedicineCategory> _categories = [];
  int _medicineTotal = 0;
  int _medicinePage = 1;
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
        body: EmptyState(
          icon: Icons.lock_outline,
          title: 'Không có quyền quản trị',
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
        title: Text(desktop ? 'AI Pharmacy · Quản trị' : labels[_section]),
        actions: [
          IconButton(
            tooltip: 'Làm mới dữ liệu',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      drawer: desktop
          ? null
          : Drawer(
              child: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(children: [
                        const ListTile(title: Text('KHÔNG GIAN QUẢN TRỊ')),
                        for (var i = 0; i < labels.length; i++)
                          ListTile(
                            leading: Icon(icons[i]),
                            title: Text(labels[i]),
                            selected: i == _section,
                            onTap: () {
                              Navigator.pop(context);
                              setState(() => _section = i);
                            },
                          ),
                      ]),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded,
                          color: AppTheme.error),
                      title: const Text('Đăng xuất',
                          style: TextStyle(color: AppTheme.error)),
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
                  width: 230,
                  decoration: const BoxDecoration(
                    border: Border(right: BorderSide(color: AppTheme.border)),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(20, 24, 20, 16),
                            child: Text('ĐIỀU HƯỚNG',
                                style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11)),
                          ),
                          for (var i = 0; i < labels.length; i++)
                            ListTile(
                              leading: Icon(icons[i]),
                              title: Text(labels[i]),
                              selected: i == _section,
                              onTap: () => setState(() => _section = i),
                            ),
                        ]),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.logout_rounded,
                            color: AppTheme.error),
                        title: const Text('Đăng xuất',
                            style: TextStyle(color: AppTheme.error)),
                        onTap: () => _logout(context),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(child: content),
            ])
          : content,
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
        const SizedBox(height: 8),
        const Text('Số liệu từ API; đơn hàng và lượt quét tính theo danh sách đã tải. Không hiển thị chỉ số AI chưa kiểm chứng.',
            style: TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900 ? 4 : 2;
          final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _MetricCard('Sản phẩm', '$_medicineTotal',
                Icons.medication_outlined, width: width),
            _MetricCard('Danh mục', '${_categories.length}',
                Icons.category_outlined, width: width),
            _MetricCard('Đơn hàng', '${_orders.length}',
                Icons.receipt_long_outlined, width: width),
            _MetricCard('Lượt quét', '${_prescriptions.length}',
                Icons.document_scanner_outlined, width: width),
          ]);
        }),
        const SizedBox(height: 32),
        Text('Truy cập nhanh', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final (index, label, icon) in [
            (1, 'Quản lý thuốc', Icons.medication_outlined),
            (2, 'Danh mục', Icons.category_outlined),
            (3, 'Tồn kho', Icons.inventory_2_outlined),
            (4, 'Đơn hàng', Icons.receipt_long_outlined),
            (5, 'Giám sát AI', Icons.document_scanner_outlined),
          ])
            OutlinedButton.icon(
              onPressed: () => setState(() => _section = index),
              icon: Icon(icon),
              label: Text(label),
            ),
        ]),
        const SizedBox(height: 32),
        Text('Hoạt động gần đây',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          final orders = _orders
              .where((order) => order.status == Order.statusPendingConfirmation)
              .take(3)
              .toList();
          final scans = _prescriptions.take(3).toList();
          final orderPanel = _dashboardPanel(
            title: 'Đơn chờ xác nhận',
            icon: Icons.receipt_long_outlined,
            empty: 'Chưa có đơn chờ xác nhận cần xử lý.',
            onOpen: () => setState(() => _section = 4),
            rows: [
              for (final order in orders)
                _dashboardRow(
                  order.orderNo.isEmpty ? 'Đơn #${order.id}' : order.orderNo,
                  '${formatPrice(order.totalAmount)} · ${formatDateTime(order.createdAt)}',
                ),
            ],
          );
          final scanPanel = _dashboardPanel(
            title: 'Lượt quét gần đây',
            icon: Icons.document_scanner_outlined,
            empty: 'Chưa có lượt quét nào.',
            onOpen: () => setState(() => _section = 5),
            rows: [
              for (final scan in scans)
                _dashboardRow(
                  scan.prescriptionNo.isEmpty
                      ? 'Đơn quét #${scan.id}'
                      : scan.prescriptionNo,
                  '${scan.statusLabel} · ${formatDateTime(scan.createdAt)}',
                ),
            ],
          );
          if (constraints.maxWidth < 720) {
            return Column(children: [orderPanel, const SizedBox(height: 12), scanPanel]);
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
  }) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: AppTheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title,
                  style: Theme.of(context).textTheme.titleMedium)),
              TextButton(onPressed: onOpen, child: const Text('Xem tất cả')),
            ]),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(empty,
                    style: const TextStyle(color: AppTheme.textSecondary)),
              )
            else
              ...rows,
          ]),
        ),
      );

  Widget _dashboardRow(String title, String subtitle) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: AppTheme.primaryLight,
            child: Icon(Icons.arrow_outward, color: AppTheme.primary, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12,
                      color: AppTheme.textSecondary)),
            ],
          )),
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
            icon: const Icon(Icons.add),
            label: const Text('Thêm thuốc'),
          ),
        ]),
        const SizedBox(height: 8),
        const Text('Phân loại Rx/OTC và chính sách bán trực tuyến theo từng đơn vị bán.',
            style: TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 18),
        TextField(
          controller: _medicineSearch,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            hintText: 'Tìm tên thuốc, hoạt chất hoặc nhà sản xuất',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Tìm kiếm',
              onPressed: _load,
              icon: const Icon(Icons.arrow_forward),
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_medicines.isEmpty)
          const EmptyState(icon: Icons.medication_outlined,
              title: 'Chưa có sản phẩm')
        else
          for (final medicine in _medicines)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    SizedBox(width: 290, child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(medicine.displayName,
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(medicine.genericName ?? medicine.categoryName ?? '',
                            style: const TextStyle(
                                color: AppTheme.textSecondary, fontSize: 12)),
                      ],
                    )),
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
                    Text('${formatPrice(medicine.price)} / ${medicine.unit}'),
                    Text('Tồn: ${medicine.stock}'),
                    Text(medicine.canPurchaseOnline
                        ? 'Bán trực tuyến'
                        : 'Không bán trực tuyến'),
                    OutlinedButton(
                      onPressed: () => _editMedicine(medicine),
                      child: const Text('Chỉnh sửa'),
                    ),
                  ],
                ),
              ),
            ),
        if (_medicines.isNotEmpty && _medicines.length < _medicineTotal)
          Center(
            child: OutlinedButton(
              onPressed: _loadMoreMedicines,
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
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(category.name),
                subtitle: category.description == null
                    ? null
                    : Text(category.description!),
                trailing: TextButton(
                  onPressed: () => _editCategory(category),
                  child: const Text('Chỉnh sửa'),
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
        const Text('Số lượng được tính theo đơn vị bán của từng sản phẩm.',
            style: TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 18),
        TextField(
          controller: _medicineSearch,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            hintText: 'Tìm tên thuốc, hoạt chất hoặc nhà sản xuất',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Tìm kiếm',
              onPressed: _load,
              icon: const Icon(Icons.arrow_forward),
            ),
          ),
        ),
        const SizedBox(height: 22),
        if (_medicines.isEmpty)
          const EmptyState(icon: Icons.inventory_2_outlined,
              title: 'Chưa có sản phẩm')
        else
          for (final medicine in _medicines)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(medicine.displayName),
                subtitle: Text('Còn ${medicine.stock} ${medicine.unit}'),
                trailing: OutlinedButton(
                  onPressed: () => _editStock(medicine),
                  child: const Text('Cập nhật'),
                ),
              ),
            ),
        if (_medicines.isNotEmpty && _medicines.length < _medicineTotal)
          Center(
            child: OutlinedButton(
              onPressed: _loadMoreMedicines,
              child: Text('Xem thêm (${_medicines.length}/$_medicineTotal)'),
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
    Widget fieldPair(Widget first, Widget second) {
      if (MediaQuery.sizeOf(context).width < 600) {
        return Column(children: [first, const SizedBox(height: 10), second]);
      }
      return Row(children: [
        Expanded(child: first),
        const SizedBox(width: 10),
        Expanded(child: second),
      ]);
    }

    final name = TextEditingController(text: medicine?.name ?? '');
    final generic = TextEditingController(text: medicine?.genericName ?? '');
    final brand = TextEditingController(text: medicine?.brandName ?? '');
    final strength = TextEditingController(text: medicine?.dosage ?? '');
    final form = TextEditingController(text: medicine?.dosageForm ?? '');
    final unit = TextEditingController(text: medicine?.unit ?? '');
    final price = TextEditingController(
        text: medicine == null ? '' : medicine.price.toStringAsFixed(0));
    final stock = TextEditingController(
        text: medicine == null ? '0' : '${medicine.stock}');
    final source = TextEditingController();
    final max = TextEditingController(
        text: medicine?.maxPurchaseQuantity?.toString() ?? '');
    final days = TextEditingController(
        text: medicine?.purchaseLimitDays?.toString() ?? '');
    final reason = TextEditingController(
        text: medicine?.restrictionReason ?? '');
    final description = TextEditingController(
        text: medicine?.description ?? '');
    var classification = medicine?.saleClassification ?? 'UNKNOWN';
    var online = classification == 'OTC' &&
        (medicine?.onlineSaleAllowed ?? false);
    var limited = medicine?.purchaseLimitEnabled ?? false;
    var categoryId =
        _categories.any((c) => c.id == medicine?.categoryId)
            ? medicine?.categoryId
            : null;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(medicine == null ? 'Thêm thuốc' : 'Chỉnh sửa thuốc'),
          content: SizedBox(width: 560, height: 560,
            child: SingleChildScrollView(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: name,
                    decoration: const InputDecoration(labelText: 'Tên thuốc *')),
                const SizedBox(height: 10),
                TextField(controller: generic,
                    decoration: const InputDecoration(labelText: 'Hoạt chất')),
                const SizedBox(height: 10),
                TextField(controller: brand,
                    decoration: const InputDecoration(labelText: 'Nhà sản xuất')),
                const SizedBox(height: 10),
                fieldPair(
                  TextField(controller: strength,
                      decoration: const InputDecoration(labelText: 'Hàm lượng')),
                  TextField(controller: form,
                      decoration: const InputDecoration(labelText: 'Dạng bào chế')),
                ),
                const SizedBox(height: 10),
                fieldPair(
                  TextField(controller: unit,
                      decoration: const InputDecoration(labelText: 'Đơn vị bán *')),
                  TextField(controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Giá bán *')),
                ),
                if (medicine == null) ...[
                  const SizedBox(height: 10),
                  TextField(controller: stock,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Tồn kho ban đầu')),
                ],
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: categoryId,
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: [
                    const DropdownMenuItem<int?>(value: null,
                        child: Text('Chưa chọn')),
                    for (final category in _categories)
                      DropdownMenuItem<int?>(value: category.id,
                          child: Text(category.name)),
                  ],
                  onChanged: (value) => update(() => categoryId = value),
                ),
                const SizedBox(height: 18),
                Text('Phân loại và chính sách mua',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: classification,
                  decoration: const InputDecoration(labelText: 'Phân loại *'),
                  items: const [
                    DropdownMenuItem(value: 'UNKNOWN', child: Text('Chưa xác định')),
                    DropdownMenuItem(value: 'OTC', child: Text('OTC · Không kê đơn')),
                    DropdownMenuItem(value: 'RX', child: Text('Rx · Kê đơn')),
                  ],
                  onChanged: (value) => update(() {
                    classification = value ?? 'UNKNOWN';
                    if (classification != 'OTC') online = false;
                  }),
                ),
                if (classification != 'UNKNOWN' &&
                    (medicine == null ||
                        classification != medicine.saleClassification)) ...[
                  const SizedBox(height: 10),
                  TextField(controller: source,
                      decoration: const InputDecoration(
                          labelText: 'Nguồn phân loại đã kiểm chứng *')),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cho phép bán trực tuyến'),
                  subtitle: const Text('Chỉ thuốc OTC đủ điều kiện mới có thể bật'),
                  value: online,
                  onChanged: classification == 'OTC'
                      ? (value) => update(() => online = value)
                      : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Giới hạn mua theo thời gian'),
                  value: limited,
                  onChanged: (value) => update(() => limited = value),
                ),
                if (limited) ...[
                  fieldPair(
                    TextField(controller: max,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText:
                                'Tối đa (${unit.text.trim().isEmpty ? 'đơn vị' : unit.text.trim()})')),
                    TextField(controller: days,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Chu kỳ (ngày)')),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(controller: reason, maxLines: 2,
                    decoration: const InputDecoration(
                        labelText: 'Lý do hạn chế (nếu có)')),
                const SizedBox(height: 10),
                TextField(controller: description, maxLines: 2,
                    decoration: const InputDecoration(
                        labelText: 'Mô tả sản phẩm (nếu có)')),
              ],
            )),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Hủy')),
            FilledButton(onPressed: () async {
              final priceValue = double.tryParse(price.text.trim());
              final stockValue = int.tryParse(stock.text.trim());
              final maxValue = int.tryParse(max.text.trim());
              final daysValue = int.tryParse(days.text.trim());
              final classificationChanged = medicine == null ||
                  classification != medicine.saleClassification;
              if (name.text.trim().length < 2 || unit.text.trim().isEmpty ||
                  priceValue == null || priceValue < 0 ||
                  (medicine == null && (stockValue == null || stockValue < 0)) ||
                  (limited && ((maxValue ?? 0) < 1 || (daysValue ?? 0) < 1)) ||
                  (classification != 'UNKNOWN' && classificationChanged &&
                      source.text.trim().isEmpty)) {
                showError(dialogContext, 'Kiểm tra tên, đơn vị, giá, nguồn phân loại và giới hạn mua.');
                return;
              }
              final body = <String, dynamic>{
                'name': name.text.trim(),
                'generic_name': generic.text.trim(),
                'brand_name': brand.text.trim(),
                'dosage': strength.text.trim(),
                'dosage_form': form.text.trim(),
                'unit': unit.text.trim(),
                'price': priceValue,
                'online_sale_allowed': online,
                'purchase_limit_enabled': limited,
                'restriction_reason': reason.text.trim(),
                if (description.text.trim().isNotEmpty)
                  'description': description.text.trim(),
                if (categoryId != null) 'category_id': categoryId,
                if (medicine == null) 'stock': stockValue,
                if (limited) 'max_purchase_quantity': maxValue,
                if (limited) 'purchase_limit_days': daysValue,
                if (classificationChanged)
                  'sale_classification': classification,
                if (classification != 'UNKNOWN' && classificationChanged)
                  'classification_source': source.text.trim(),
              };
              try {
                await _api.saveMedicine(body, id: medicine?.id);
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } on ApiException catch (e) {
                if (dialogContext.mounted) showError(dialogContext, e.message);
              }
            }, child: const Text('Lưu sản phẩm')),
          ],
        ),
      ),
    );
    for (final controller in [name, generic, brand, strength, form, unit,
      price, stock, source, max, days, reason, description]) {
      controller.dispose();
    }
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
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: stat.color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    stat.value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: stat.color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stat.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (stat != stats.last) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(this.label, this.value, this.icon, {required this.width});
  final String label;
  final String value;
  final IconData icon;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: 168,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppTheme.primary),
                const SizedBox(height: 14),
                Text(value,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(label,
                    style: const TextStyle(color: AppTheme.textSecondary)),
              ],
            ),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.textSecondary,
          letterSpacing: 0.5,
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasOpenIssue ? AppTheme.error : AppTheme.border,
          width: hasOpenIssue ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  order.orderNo,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (order.paymentMethod != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${order.paymentMethod!.toUpperCase()}'
                      '${order.paymentStatusLabel != null ? ' · ${order.paymentStatusLabel}' : ''}',
                      style: const TextStyle(
                        fontSize: 10,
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
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Người nhận: ${order.recipientName?.isNotEmpty == true ? order.recipientName! : (order.customerName ?? 'Chưa cập nhật')}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'SĐT nhận hàng: ${order.recipientPhone?.isNotEmpty == true ? order.recipientPhone! : 'Chưa cập nhật'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Địa chỉ giao hàng: ${order.shippingAddress?.isNotEmpty == true ? order.shippingAddress! : 'Chưa cập nhật'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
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
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),

            // Chi tiết lý do thất bại giúp cải thiện chất lượng OCR.
            if (prescription.isFailed) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  prescription.errorMessage ?? 'Không rõ lý do',
                  style: const TextStyle(fontSize: 12, color: AppTheme.error),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                '${prescription.items.length} thuốc được nhận diện • '
                '${prescription.matchedCount} khớp kho',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
