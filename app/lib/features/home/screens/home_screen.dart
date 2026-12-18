import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../../shared/widgets/medicine_search_bar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../cart/providers/cart_provider.dart';
import '../../medicine/providers/medicine_provider.dart';
import '../../../core/utils/formatters.dart';

/// Customer storefront — Modern Soft Medical Blue E-Commerce.
/// Catalog and categories come only from the API.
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
    final provider = context.read<MedicineProvider>();
    if ((provider.searchKeyword ?? '').isNotEmpty) {
      _search.text = provider.searchKeyword!;
    }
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
    final compact = width < AppTheme.mobileBreakpoint;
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
                    padding: AppTheme.pagePadding(context).copyWith(
                      top: desktop ? 28 : 18,
                      bottom: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- Thanh tìm kiếm gợi ý tức thì + nút Quét đơn AI nổi bật ---
                        _SearchAndScanBar(
                          controller: _search,
                          fetchSuggestions: (query, limit) =>
                              catalog.suggest(query, limit: limit),
                          onSelected: (medicine) => Navigator.pushNamed(
                            context,
                            '/medicine/${medicine.id}',
                          ),
                          onSearch: (query) => catalog.search(query),
                          onViewAll: (query) async {
                            await catalog.search(query);
                            if (mounted && _section == 0) {
                              _navigate(1);
                            }
                          },
                          onScanTap: () => _navigate(2),
                        ),
                        const SizedBox(height: 22),

                        if (_section == 0) ...[
                          _HeroBanner(
                            onScan: () => _navigate(2),
                            onBrowse: () => _navigate(1),
                          ),
                          const SizedBox(height: 32),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Danh mục thuốc',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _navigate(1),
                                icon: const Text('Xem tất cả'),
                                label: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.primaryDark,
                                  textStyle: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _CategoryStrip(
                            categories: catalog.categories,
                            selectedCategoryId: catalog.categoryId,
                            onSelect: (id) async {
                              await catalog.filterByCategory(id);
                              if (mounted) _navigate(1);
                            },
                          ),
                          const SizedBox(height: 34),
                        ],

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _section == 0
                                        ? 'Sản phẩm nổi bật'
                                        : 'Danh mục sản phẩm',
                                    style: desktop
                                        ? Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                        : Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Tra cứu thông tin sản phẩm và đặt mua trực tuyến nhanh chóng.',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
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
                        const SizedBox(height: 16),

                        // --- Dải FilterChip bo tròn mềm mại ---
                        Builder(
                          builder: (context) {
                            final filterPills = <Widget>[
                              _FilterPill(
                                label: 'Tất cả',
                                selected: catalog.categoryId == null,
                                onTap: () => catalog.filterByCategory(null),
                              ),
                              for (final category in catalog.categories)
                                _FilterPill(
                                  label: category.name,
                                  selected: catalog.categoryId == category.id,
                                  onTap: () =>
                                      catalog.filterByCategory(category.id),
                                ),
                              _FilterPill(
                                label: 'Còn hàng',
                                selected: catalog.inStockOnly,
                                onTap: () => catalog
                                    .toggleInStock(!catalog.inStockOnly),
                              ),
                            ];

                            if (width >= 768) {
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: filterPills,
                              );
                            }
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (var i = 0; i < filterPills.length; i++) ...[
                                    filterPills[i],
                                    if (i < filterPills.length - 1)
                                      const SizedBox(width: 8),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                        SizedBox(height: compact ? 8 : 12),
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
                    icon: Icons.search_off_rounded,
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
                                  crossAxisSpacing: columns == 2 ? 12 : 16,
                                  mainAxisSpacing: columns == 2 ? 14 : 18,
                                  mainAxisExtent: columns == 2 ? 304 : 334,
                                ),
                            itemBuilder: (context, index) {
                              final item = catalog.medicines[index];
                              return ProductTile(
                                medicine: item,
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  '/medicine/${item.id}',
                                ),
                                onAdd: item.canPurchaseOnline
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
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 14,
                              ),
                            ),
                            child: const Text('Xem thêm sản phẩm'),
                          ),
                  ),
                ),
              ),
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(height: 36),
                  WebAppFooter(),
                ],
              ),
            ),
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

class _SearchAndScanBar extends StatelessWidget {
  const _SearchAndScanBar({
    required this.controller,
    required this.fetchSuggestions,
    required this.onSelected,
    required this.onSearch,
    required this.onViewAll,
    required this.onScanTap,
  });

  final TextEditingController controller;
  final Future<List<Medicine>> Function(String query, int limit) fetchSuggestions;
  final ValueChanged<Medicine> onSelected;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onViewAll;
  final VoidCallback onScanTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: MedicineSearchBarWithSuggestions(
            key: const ValueKey('customer-medicine-search-bar'),
            controller: controller,
            mode: MedicineSearchMode.customer,
            fetchSuggestions: fetchSuggestions,
            onSelected: onSelected,
            onSubmitted: onSearch,
            onClear: () => onSearch(''),
            onViewAll: onViewAll,
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Quét đơn thuốc AI',
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.primary, AppTheme.primaryDark],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppTheme.primaryGlow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onScanTap,
                borderRadius: BorderRadius.circular(16),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onScan, required this.onBrowse});

  final VoidCallback onScan;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < AppTheme.mobileBreakpoint;

    return Container(
      padding: EdgeInsets.all(compact ? 20 : 34),
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        boxShadow: AppTheme.primaryGlow,
      ),
      child: compact ? _mobile(context) : _desktop(context),
    );
  }

  Widget _desktop(BuildContext context) => Row(
    children: [
      Expanded(flex: 3, child: _copy(context, compact: false)),
      const SizedBox(width: 32),
      Expanded(flex: 2, child: _illustration(height: 244)),
    ],
  );

  Widget _mobile(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _eyebrow(),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Text(
              'Quét đơn thuốc in máy bằng AI',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(width: 104, child: _illustration(height: 100)),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        'Nhận diện nhanh tên thuốc, hàm lượng và số lượng. Kiểm tra kết quả trước khi đặt hàng.',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.9),
          fontSize: 13,
          height: 1.48,
        ),
      ),
      const SizedBox(height: 18),
      _actions(compact: true),
    ],
  );

  Widget _copy(BuildContext context, {required bool compact}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _eyebrow(),
      const SizedBox(height: 16),
      const Text(
        'Quét đơn thuốc in máy nhanh chóng với AI',
        style: TextStyle(
          color: Colors.white,
          fontSize: 33,
          fontWeight: FontWeight.w700,
          height: 1.16,
          letterSpacing: -0.4,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Tải ảnh đơn thuốc in máy để AI trích xuất tên thuốc, hàm lượng và số lượng. Bạn luôn chủ động rà soát trước khi xác nhận đơn.',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 14.5,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 22),
      _actions(compact: compact),
    ],
  );

  Widget _eyebrow() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 14),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'AI Pharmacy · Trợ lý đơn thuốc',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _illustration({required double height}) => Container(
    height: height,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.28),
        width: 1.5,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: Transform.scale(
      scale: 1.08,
      child: Image.asset(
        'assets/images/home_hero_desktop.jpg',
        fit: BoxFit.cover,
      ),
    ),
  );

  Widget _actions({required bool compact}) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      ElevatedButton.icon(
        onPressed: onScan,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryDark,
          shape: const StadiumBorder(),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 18 : 22,
            vertical: 14,
          ),
        ),
        icon: const Icon(Icons.document_scanner_outlined, size: 18),
        label: const Text('Quét đơn thuốc ngay'),
      ),
      OutlinedButton(
        onPressed: onBrowse,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
          shape: const StadiumBorder(),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 20,
            vertical: 14,
          ),
        ),
        child: const Text('Danh mục thuốc'),
      ),
    ],
  );
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({
    required this.categories,
    required this.onSelect,
    this.selectedCategoryId,
  });

  final List<MedicineCategory> categories;
  final ValueChanged<int> onSelect;
  final int? selectedCategoryId;

  IconData _iconFor(String name) {
    final value = name.toLowerCase();
    if (value.contains('dị ứng')) return Icons.shield_outlined;
    if (value.contains('giảm đau')) return Icons.healing_outlined;
    if (value.contains('hô hấp')) return Icons.air_outlined;
    if (value.contains('kháng sinh')) return Icons.science_outlined;
    if (value.contains('mắt')) return Icons.visibility_outlined;
    if (value.contains('tiêu hóa')) return Icons.restaurant_outlined;
    if (value.contains('tim mạch')) return Icons.favorite_border_rounded;
    if (value.contains('vitamin')) return Icons.spa_outlined;
    return Icons.medication_outlined;
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const Text(
        'Danh mục hiện chưa có dữ liệu.',
        style: TextStyle(color: AppTheme.textSecondary),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;
        if (desktop) {
          final visible = categories.take(8).toList();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                Expanded(child: _categoryTile(visible[i])),
                if (i < visible.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: 92,
              child: _categoryTile(categories[index]),
            ),
          ),
        );
      },
    );
  }

  Widget _categoryTile(MedicineCategory category) {
    final selected = selectedCategoryId == category.id;
    return InkWell(
      onTap: () => onSelect(category.id),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: selected ? AppTheme.primary : AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? AppTheme.primary : AppTheme.cardBorder,
                ),
                boxShadow: AppTheme.softShadow,
              ),
              child: Icon(
                _iconFor(category.name),
                size: 27,
                color: selected ? Colors.white : AppTheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              category.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.25,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? AppTheme.primaryDark : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        boxShadow: selected ? null : AppTheme.softShadow,
      ),
      child: Material(
        color: selected ? AppTheme.primary : AppTheme.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
            width: 1.0,
          ),
        ),
        child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    ),
    );
  }
}
