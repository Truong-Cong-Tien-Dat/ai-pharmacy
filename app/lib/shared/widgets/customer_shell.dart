import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../features/cart/providers/cart_provider.dart';

enum CustomerTab { home, catalog, scan, orders, profile }

/// Figma V5 customer navigation, shared across responsive storefront pages.
class CustomerShell extends StatelessWidget {
  const CustomerShell({
    super.key,
    required this.activeTab,
    required this.body,
    this.title,
    this.showBack = false,
    this.showBottomNav = true,
    this.bottomAction,
  });

  final CustomerTab activeTab;
  final Widget body;
  final String? title;
  final bool showBack;
  final bool showBottomNav;
  final Widget? bottomAction;

  static String routeFor(CustomerTab tab) => switch (tab) {
    CustomerTab.home => '/',
    CustomerTab.catalog => '/catalog',
    CustomerTab.scan => '/prescription/scan',
    CustomerTab.orders => '/orders',
    CustomerTab.profile => '/profile',
  };

  void _go(BuildContext context, CustomerTab tab) {
    if (tab == activeTab) return;
    Navigator.of(context).pushNamed(routeFor(tab));
  }

  @override
  Widget build(BuildContext context) {
    final desktop = AppTheme.isDesktop(context);
    final cartCount = context.watch<CartProvider>().totalItems;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        toolbarHeight: desktop ? 72 : 64,
        titleSpacing: desktop ? 28 : 16,
        leading: showBack
            ? IconButton(
                tooltip: 'Quay lại',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _BrandMark(),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AI Pharmacy',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (!desktop && title != null)
                  Text(title!,
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary)),
              ],
            ),
          ],
        ),
        actions: [
          if (desktop)
            for (final tab in const [
              CustomerTab.home,
              CustomerTab.catalog,
              CustomerTab.scan,
              CustomerTab.orders,
            ])
              TextButton(
                onPressed: () => _go(context, tab),
                child: Text(
                  _desktopLabel(tab),
                  style: TextStyle(
                    color: activeTab == tab
                        ? AppTheme.primaryDark
                        : AppTheme.textPrimary,
                    fontWeight: activeTab == tab
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Giỏ hàng',
            onPressed: () => Navigator.pushNamed(context, '/cart'),
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
          ),
          if (desktop)
            TextButton.icon(
              onPressed: () => _go(context, CustomerTab.profile),
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('Tài khoản'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: bottomAction ??
          (desktop || !showBottomNav
              ? null
              : _BottomNav(
                  active: activeTab,
                  onSelect: (tab) => _go(context, tab),
                )),
      body: body,
    );
  }

  static String _label(CustomerTab tab) => switch (tab) {
    CustomerTab.home => 'Trang chủ',
    CustomerTab.catalog => 'Danh mục',
    CustomerTab.scan => 'Quét đơn',
    CustomerTab.orders => 'Đơn hàng',
    CustomerTab.profile => 'Tài khoản',
  };

  static String _desktopLabel(CustomerTab tab) => switch (tab) {
    CustomerTab.home => 'Trang chủ',
    CustomerTab.catalog => 'Danh mục thuốc',
    CustomerTab.scan => 'Quét đơn thuốc',
    CustomerTab.orders => 'Đơn hàng',
    CustomerTab.profile => 'Tài khoản',
  };
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppTheme.primaryLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.medical_services_outlined,
            size: 21, color: AppTheme.primaryDark),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.active, required this.onSelect});
  final CustomerTab active;
  final ValueChanged<CustomerTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final tabs = CustomerTab.values;
    const icons = [
      Icons.home_outlined,
      Icons.grid_view_rounded,
      Icons.document_scanner_outlined,
      Icons.receipt_long_outlined,
      Icons.person_outline,
    ];
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => onSelect(tabs[i]),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active == tabs[i]
                              ? AppTheme.primary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icons[i], size: 20,
                            color: active == tabs[i]
                                ? Colors.white
                                : AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(CustomerShell._label(tabs[i]),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            color: active == tabs[i]
                                ? AppTheme.primaryDark
                                : AppTheme.textSecondary,
                            fontWeight: active == tabs[i]
                                ? FontWeight.w700
                                : FontWeight.w500,
                          )),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
