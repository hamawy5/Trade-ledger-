import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/store_material_sheet.dart';
import '../widgets/store_voucher_sheet.dart';
import 'settings_screen.dart';
import 'store_materials_screen.dart';
import 'store_movements_screen.dart';
import 'store_overview_screen.dart';

class StoreShell extends StatefulWidget {
  const StoreShell({
    super.key,
    required this.onSwitchToLedger,
    this.onTabChanged,
  });

  final VoidCallback onSwitchToLedger;
  final ValueChanged<int>? onTabChanged;

  @override
  State<StoreShell> createState() => _StoreShellState();
}

class _StoreShellState extends State<StoreShell> {
  int _selectedIndex = 0;
  String _materialsFilter = 'all';
  final Set<int> _visitedTabs = {0};

  void _selectTab(int idx) {
    setState(() {
      _selectedIndex = idx;
      _visitedTabs.add(idx);
    });
    widget.onTabChanged?.call(idx);
  }

  void _openMaterials(String filter) {
    setState(() {
      _materialsFilter = filter;
      _selectedIndex = 1;
      _visitedTabs.add(1);
    });
    widget.onTabChanged?.call(1);
  }

  void _showStoreQuickMenu() {
    final s = context.read<LedgerController>().strings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Theme(
        data: StoreTheme.light(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.storeQuickActions,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              _StoreMenuTile(
                icon: Icons.south_west_rounded,
                color: StoreColors.teal,
                title: s.storeActionIn,
                subtitle: s.storeActionInDesc,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showStoreVoucherSheet(
                    context,
                    initialType: StoreMovementType.stockIn,
                  );
                },
              ),
              _StoreMenuTile(
                icon: Icons.north_east_rounded,
                color: StoreColors.ochre,
                title: s.storeActionOut,
                subtitle: s.storeActionOutDesc,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showStoreVoucherSheet(
                    context,
                    initialType: StoreMovementType.stockOut,
                  );
                },
              ),
              const Divider(height: 16),
              _StoreMenuTile(
                icon: Icons.add_box_outlined,
                color: StoreColors.tealDark,
                title: s.storeNewMaterial,
                subtitle: s.storeFieldUnit,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showStoreMaterialSheet(context);
                },
              ),
              _StoreMenuTile(
                icon: Icons.tune_rounded,
                color: StoreColors.inkSecondary,
                title: s.storeActionAdjust,
                subtitle: s.storeActionAdjustDesc,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showStoreVoucherSheet(
                    context,
                    initialType: StoreMovementType.adjustment,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final alertCount = controller.finishedMaterials.length +
        controller.lowStockMaterials.length;

    final pages = [
      StoreOverviewScreen(
        onSwitchToLedger: widget.onSwitchToLedger,
        onOpenMaterialsTab: _openMaterials,
        onOpenMovementsTab: () => _selectTab(2),
      ),
      _visitedTabs.contains(1)
          ? StoreMaterialsScreen(
              onSwitchToLedger: widget.onSwitchToLedger,
              initialFilter: _materialsFilter,
            )
          : const SizedBox.shrink(),
      _visitedTabs.contains(2)
          ? StoreMovementsScreen(onSwitchToLedger: widget.onSwitchToLedger)
          : const SizedBox.shrink(),
      _visitedTabs.contains(3)
          ? Theme(
              data: AppTheme.light(),
              child: const SettingsScreen(),
            )
          : const SizedBox.shrink(),
    ];

    return Theme(
      data: StoreTheme.light(),
      child: Scaffold(
        backgroundColor: StoreColors.canvas,
        body: IndexedStack(
          index: _selectedIndex,
          children: pages,
        ),
        floatingActionButton: _selectedIndex == 3
            ? null
            : FloatingActionButton(
                backgroundColor: StoreColors.ochre,
                foregroundColor: Colors.white,
                onPressed: _showStoreQuickMenu,
                tooltip: s.storeQuickActions,
                child: const Icon(Icons.add_rounded, size: 28),
              ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: StoreColors.border)),
          ),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.warehouse_outlined),
                selectedIcon: const Icon(Icons.warehouse_rounded),
                label: s.storeNavOverview,
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: alertCount > 0,
                  backgroundColor: StoreColors.ochre,
                  label: Text('$alertCount'),
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: alertCount > 0,
                  backgroundColor: StoreColors.ochre,
                  label: Text('$alertCount'),
                  child: const Icon(Icons.inventory_2_rounded),
                ),
                label: s.storeNavMaterials,
              ),
              NavigationDestination(
                icon: const Icon(Icons.swap_vert_rounded),
                selectedIcon: const Icon(Icons.swap_vert_rounded),
                label: s.storeNavMovements,
              ),
              NavigationDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings_rounded),
                label: s.navSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreMenuTile extends StatelessWidget {
  const _StoreMenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withAlpha(24),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: StoreColors.ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          color: StoreColors.inkMuted,
          height: 1.25,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: StoreColors.inkMuted,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
