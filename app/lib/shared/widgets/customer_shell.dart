import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../features/cart/providers/cart_provider.dart';
import 'common_widgets.dart';

enum CustomerTab { home, catalog, scan, orders, profile }

/// Shared responsive customer navigation shell — Modern Soft Medical Blue.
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
        toolbarHeight: desktop ? 74 : 64,
        titleSpacing: desktop ? 28 : 14,
        backgroundColor: AppTheme.surface,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppTheme.navBorder,
          ),
        ),
        leading: showBack
            ? IconButton(
                tooltip: 'Quay lại',
                onPressed: () => Navigator.maybePop(context),
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceTint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    size: 19,
                    color: AppTheme.textPrimary,
                  ),
                ),
              )
            : null,
        title: InkWell(
          onTap: () => _go(context, CustomerTab.home),
          borderRadius: BorderRadius.circular(12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _BrandMark(),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'AI Pharmacy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (!desktop && title != null)
                      Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (desktop)
            for (final tab in const [
              CustomerTab.home,
              CustomerTab.catalog,
              CustomerTab.scan,
              CustomerTab.orders,
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: TextButton(
                  onPressed: () => _go(context, tab),
                  style: TextButton.styleFrom(
                    backgroundColor: activeTab == tab
                        ? AppTheme.primaryLight
                        : Colors.transparent,
                    foregroundColor: activeTab == tab
                        ? AppTheme.primaryDark
                        : AppTheme.textPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  child: Text(
                    _desktopLabel(tab),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: activeTab == tab
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Giỏ hàng',
            onPressed: () => Navigator.pushNamed(context, '/cart'),
            icon: Badge(
              backgroundColor: AppTheme.primary,
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  size: 20,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ),
          if (desktop) ...[
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: TextButton.icon(
                onPressed: () => _go(context, CustomerTab.profile),
                style: TextButton.styleFrom(
                  backgroundColor: activeTab == CustomerTab.profile
                      ? AppTheme.primaryLight
                      : AppTheme.surfaceTint,
                  foregroundColor: activeTab == CustomerTab.profile
                      ? AppTheme.primaryDark
                      : AppTheme.textPrimary,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                icon: const Icon(Icons.account_circle_outlined, size: 19),
                label: const Text(
                  'Tài khoản',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ] else
            const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: bottomAction ??
          (desktop || !showBottomNav
              ? null
              : _BottomNav(
                  active: activeTab,
                  onSelect: (tab) => _go(context, tab),
                )),
      body: MedicalPageBackground(child: body),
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
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.primary, AppTheme.secondary],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withValues(alpha: 0.24),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.medical_services_rounded,
          size: 20,
          color: Colors.white,
        ),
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
      Icons.document_scanner_rounded,
      Icons.receipt_long_outlined,
      Icons.person_outline_rounded,
    ];
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          border: const Border(
            top: BorderSide(color: AppTheme.navBorder),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.textPrimary.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => onSelect(tabs[i]),
                  borderRadius: BorderRadius.circular(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: tabs[i] == CustomerTab.scan ? 44 : 38,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active == tabs[i]
                              ? AppTheme.primary
                              : (tabs[i] == CustomerTab.scan
                                  ? AppTheme.primaryLight
                                  : Colors.transparent),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icons[i],
                          size: 20,
                          color: active == tabs[i]
                              ? Colors.white
                              : (tabs[i] == CustomerTab.scan
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        CustomerShell._label(tabs[i]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: active == tabs[i]
                              ? AppTheme.primaryDark
                              : AppTheme.textSecondary,
                          fontWeight: active == tabs[i]
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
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
