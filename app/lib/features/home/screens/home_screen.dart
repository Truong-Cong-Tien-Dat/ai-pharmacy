import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../auth/providers/auth_provider.dart';
import '../../cart/providers/cart_provider.dart';
import '../../medicine/providers/medicine_provider.dart';

/// Customer storefront. Catalog and categories come only from the API.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialSection = 0});

  final int initialSection;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  late final int _section;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MedicineProvider>().load();
      context.read<CartProvider>().load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _navigate(int section) {
    final route = switch (section) {
      0 => '/',
      1 => '/catalog',
      2 => '/prescription/scan',
      3 => '/cart',
      4 => '/orders',
      _ => '/profile',
    };
    if ((section == 0 && _section == 0) ||
        (section == 1 && _section == 1)) {
      return;
    }
    Navigator.of(context).pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= AppTheme.desktopBreakpoint;
    final catalog = context.watch<MedicineProvider>();
    return CustomerShell(
      activeTab: _section == 0 ? CustomerTab.home : CustomerTab.catalog,
      title: _section == 0 ? 'Trang chủ' : 'Danh mục',
      body: RefreshIndicator(
        onRefresh: catalog.load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppTheme.contentWidth,
                  ),
                  child: Padding(
                    padding: AppTheme.pagePadding(context)
                        .copyWith(top: desktop ? 38 : 24, bottom: 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_section == 0) ...[
                          _Hero(
                            onScan: () => _navigate(2),
                            onBrowse: () => _navigate(1),
                          ),
                          const SizedBox(height: 40),
                          Row(
                            children: [
                              Expanded(
                                child: Text('Khám phá danh mục',
                                    style: desktop
                                        ? Theme.of(context).textTheme.headlineSmall
                                        : Theme.of(context).textTheme.titleLarge
                                            ?.copyWith(fontWeight: FontWeight.w700)),
                              ),
                              TextButton.icon(
                                onPressed: () => _navigate(1),
                                icon: desktop
                                    ? const Icon(Icons.arrow_forward, size: 18)
                                    : const SizedBox.shrink(),
                                label: const Text('Xem tất cả'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _CategoryStrip(
                            categories: catalog.categories,
                            onSelect: (id) async {
                              await catalog.filterByCategory(id);
                              if (mounted) _navigate(1);
                            },
                          ),
                          const SizedBox(height: 40),
                        ],
                        Text(
                          _section == 0
                              ? 'Sản phẩm trong danh mục'
                              : 'Tra cứu sản phẩm',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Tra cứu thông tin sản phẩm và kiểm tra tình trạng bán trước khi đặt hàng.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 20),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            onSubmitted: catalog.search,
                            decoration: InputDecoration(
                              hintText:
                                  'Tìm theo tên thuốc, hoạt chất hoặc hãng',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: IconButton(
                                tooltip: 'Tìm kiếm',
                                onPressed: () => catalog.search(_search.text),
                                icon: const Icon(Icons.arrow_forward),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('Tất cả'),
                              selected: catalog.categoryId == null,
                              onSelected: (_) => catalog.filterByCategory(null),
                            ),
                            for (final category in catalog.categories)
                              FilterChip(
                                label: Text(category.name),
                                selected: catalog.categoryId == category.id,
                                onSelected: (_) =>
                                    catalog.filterByCategory(category.id),
                              ),
                            FilterChip(
                              label: const Text('Còn hàng'),
                              selected: catalog.inStockOnly,
                              onSelected: catalog.toggleInStock,
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                catalog.selectedCategory?.name ?? 'Sản phẩm',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            if (catalog.searchKeyword != null ||
                                catalog.categoryId != null ||
                                catalog.inStockOnly)
                              TextButton(
                                onPressed: () {
                                  _search.clear();
                                  catalog.clearFilters();
                                },
                                child: const Text('Xóa bộ lọc'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (catalog.isLoading)
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppTheme.contentWidth,
                    ),
                    child: Padding(
                      padding: AppTheme.pagePadding(context),
                      child: const ProductSkeletonGrid(),
                    ),
                  ),
                ),
              )
            else if (catalog.error != null)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 300,
                  child: ErrorView(
                    message: catalog.error!,
                    onRetry: catalog.load,
                  ),
                ),
              )
            else if (catalog.isEmpty)
              const SliverToBoxAdapter(
                child: SizedBox(
                  height: 300,
                  child: EmptyState(
                    icon: Icons.search_off,
                    title: 'Chưa tìm thấy sản phẩm',
                    message: 'Thử một từ khóa hoặc danh mục khác.',
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppTheme.contentWidth,
                    ),
                    child: Padding(
                      padding: AppTheme.pagePadding(context),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 1000
                              ? 4
                              : constraints.maxWidth >= 650
                              ? 3
                              : 2;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: catalog.medicines.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                  mainAxisExtent: columns == 2 ? 292 : 318,
                                ),
                            itemBuilder: (context, index) {
                              final item = catalog.medicines[index];
                              return ProductTile(
                                medicine: item,
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  '/medicine/${item.id}',
                                ),
                                onAdd:
                                    item.canPurchaseOnline
                                    ? () => _addToCart(item)
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            if (catalog.hasMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: catalog.isLoadingMore
                        ? const CircularProgressIndicator()
                        : OutlinedButton(
                            onPressed: catalog.loadMore,
                            child: const Text('Xem thêm sản phẩm'),
                          ),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 48)),
          ],
        ),
      ),
    );
  }

  Future<void> _addToCart(Medicine medicine) async {
    if (!context.read<AuthProvider>().isAuthenticated) {
      showError(context, 'Vui lòng đăng nhập để thêm sản phẩm vào giỏ');
      Navigator.pushNamed(context, '/login');
      return;
    }
    final error = await context.read<CartProvider>().addItem(medicine);
    if (!mounted) return;
    if (error == null) {
      showSuccess(context, 'Đã thêm ${medicine.name} vào giỏ hàng');
    } else {
      showError(context, error);
    }
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onScan, required this.onBrowse});
  final VoidCallback onScan;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < AppTheme.mobileBreakpoint;
    return Container(
      padding: EdgeInsets.all(compact ? 20 : 40),
      decoration: BoxDecoration(
        color: compact ? AppTheme.primaryLight : AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.border),
      ),
      child: compact ? _mobile(context) : _desktop(context),
    );
  }

  Widget _desktop(BuildContext context) => Row(
    children: [
      Expanded(flex: 3, child: _copy(context, compact: false)),
      const SizedBox(width: 32),
      Expanded(flex: 2, child: _illustration(height: 270)),
    ],
  );

  Widget _mobile(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _eyebrow(),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              'Quét đơn thuốc in máy bằng AI',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 25,
                height: 1.18,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 116, child: _illustration(height: 112)),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Nhận diện tên thuốc, hàm lượng và số lượng từ đơn in máy. Bạn kiểm tra kết quả trước khi xác nhận.',
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 18),
      _actions(compact: true),
    ],
  );

  Widget _copy(BuildContext context, {required bool compact}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _eyebrow(),
      const SizedBox(height: 20),
      Text(
        'Quét đơn thuốc in máy nhanh chóng với AI',
        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
          fontSize: 38,
          height: 1.15,
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Tải ảnh đơn thuốc in máy để nhận diện tên thuốc, hàm lượng và số lượng. Kiểm tra sản phẩm đối chiếu trước khi xác nhận.',
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 15, height: 1.5),
      ),
      const SizedBox(height: 24),
      _actions(compact: compact),
    ],
  );

  Widget _eyebrow() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFDCE8FF),
      borderRadius: BorderRadius.circular(999),
    ),
    child: const Text(
      'AI Pharmacy · Trợ lý đơn thuốc',
      style: TextStyle(
        color: AppTheme.primaryDark,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _illustration({required double height}) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: Transform.scale(
        scale: 1.14,
        child: Image.asset('assets/images/home_hero_desktop.jpg',
            fit: BoxFit.cover),
      ),
    ),
  );

  Widget _actions({required bool compact}) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      FilledButton.icon(
        onPressed: onScan,
        icon: const Icon(Icons.document_scanner_outlined, size: 18),
        label: const Text('Quét đơn thuốc'),
      ),
      OutlinedButton(
        onPressed: onBrowse,
        child: const Text('Danh mục thuốc'),
      ),
    ],
  );
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.categories, required this.onSelect});

  final List<MedicineCategory> categories;
  final ValueChanged<int> onSelect;

  IconData _iconFor(String name) {
    final value = name.toLowerCase();
    if (value.contains('dị ứng')) return Icons.shield_outlined;
    if (value.contains('giảm đau')) return Icons.healing_outlined;
    if (value.contains('hô hấp')) return Icons.air_outlined;
    if (value.contains('kháng sinh')) return Icons.science_outlined;
    if (value.contains('mắt')) return Icons.visibility_outlined;
    if (value.contains('tiêu hóa')) return Icons.restaurant_outlined;
    if (value.contains('tim mạch')) return Icons.favorite_border;
    if (value.contains('vitamin')) return Icons.spa_outlined;
    return Icons.medication_outlined;
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const Text('Danh mục hiện chưa có dữ liệu.',
          style: TextStyle(color: AppTheme.textSecondary));
    }
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      if (desktop) {
        return Row(
          children: [
            for (final category in categories.take(6)) ...[
              Expanded(child: _tile(context, category, width: null)),
              if (category != categories.take(6).last)
                const SizedBox(width: 12),
            ],
          ],
        );
      }
      return SizedBox(
        height: 126,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) =>
              _tile(context, categories[index], width: 148),
        ),
      );
    });
  }

  Widget _tile(BuildContext context, MedicineCategory category,
      {required double? width}) => SizedBox(
            width: width,
            height: 126,
            child: Material(
              color: AppTheme.surface,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppTheme.border),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                onTap: () => onSelect(category.id),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Icon(_iconFor(category.name),
                            color: AppTheme.primary),
                      ),
                      const Spacer(),
                      Text(category.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ),
                ),
              ),
            ),
          );
}
