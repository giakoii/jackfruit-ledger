import 'package:flutter/material.dart';

import '../state/ledger_store.dart';
import '../theme/app_theme.dart';
import 'analytics_screen.dart';
import 'create_receipt_screen.dart';
import 'price_board_screen.dart';
import 'settings_catalog_screen.dart';

class HomeShell extends StatefulWidget {
  final LedgerStore store;

  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  void _goToTab(int idx) {
    final maxTab = widget.store.isOwner ? 3 : 1;
    setState(() {
      _currentIndex = idx.clamp(0, maxTab);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final isOwner = widget.store.isOwner;
        final safeIndex = _currentIndex.clamp(0, isOwner ? 3 : 1);

        final screens = isOwner
            ? [
                PriceBoardScreen(
                  store: widget.store,
                  onQuickCreateReceipt: () => _goToTab(1),
                ),
                CreateReceiptScreen(store: widget.store),
                AnalyticsScreen(store: widget.store),
                SettingsCatalogScreen(store: widget.store),
              ]
            : [
                PriceBoardScreen(
                  store: widget.store,
                  onQuickCreateReceipt: () => _goToTab(1),
                ),
                CreateReceiptScreen(store: widget.store),
              ];

        final destinations = isOwner
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.sell_outlined, size: 26),
                  selectedIcon: Icon(Icons.sell_rounded, size: 26),
                  label: 'Giá & Cân',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined, size: 26),
                  selectedIcon: Icon(Icons.receipt_long_rounded, size: 26),
                  label: 'Lập phiếu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined, size: 26),
                  selectedIcon: Icon(Icons.bar_chart_rounded, size: 26),
                  label: 'Thống kê',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined, size: 26),
                  selectedIcon: Icon(Icons.tune_rounded, size: 26),
                  label: 'Loại mít',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.sell_outlined, size: 26),
                  selectedIcon: Icon(Icons.sell_rounded, size: 26),
                  label: 'Bảng giá',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined, size: 26),
                  selectedIcon: Icon(Icons.receipt_long_rounded, size: 26),
                  label: 'Lập phiếu',
                ),
              ];

        return Scaffold(
          body: IndexedStack(
            index: safeIndex,
            children: screens,
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: AppColors.ivoryCard,
              boxShadow: AppColors.dockShadow,
            ),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: AppColors.ivoryCard,
                indicatorColor: AppColors.mossSoft,
                height: 76,
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.mossDark : AppColors.mutedInk,
                  );
                }),
                iconTheme: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    color: selected ? AppColors.mossDark : AppColors.mutedInk,
                  );
                }),
              ),
              child: NavigationBar(
                selectedIndex: safeIndex,
                onDestinationSelected: _goToTab,
                destinations: destinations,
              ),
            ),
          ),
        );
      },
    );
  }
}
