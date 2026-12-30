import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/add_contact_sheet.dart';
import '../widgets/record_debt_sheet.dart';
import '../widgets/record_payment_sheet.dart';
import 'contacts_screen.dart';
import 'home_screen.dart';
import 'ledger_screen.dart';
import 'settings_screen.dart';
import 'store_shell.dart';

/// Dual-environment root shell:
/// • Page 0: TradeLedger (Navy & Cool Slate — Finance & 3-Party Debt)
/// • Page 1: StoreHouse (Deep Forest Teal & Warm Stone — Pure Store Management)
/// Users glide smoothly sideways via swipe OR the top switch pill.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final PageController _pageCtrl = PageController();
  int _selectedIndex = 0;
  int _storeIndex = 0;
  int _activeEnvPage = 0;
  int _ledgerTab = 0;

  bool get _canSwipeEnvironments =>
      _activeEnvPage == 0 ? _selectedIndex == 0 : _storeIndex == 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _slideToPage(int page) {
    _pageCtrl.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _openLedgerTab(int tabIndex) {
    setState(() {
      _ledgerTab = tabIndex;
      _selectedIndex = 1;
    });
  }

  void _showQuickEntrySheet() {
    final s = context.read<LedgerController>().strings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.quickEntry,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            _QuickMenuTile(
              icon: Icons.swap_horiz_rounded,
              color: AppColors.navy,
              title: s.payDirectToImporter,
              subtitle: s.payDirectDesc,
              onTap: () {
                Navigator.of(ctx).pop();
                showRecordPaymentSheet(
                  context,
                  initialType: PaymentType.directToImporter,
                );
              },
            ),
            _QuickMenuTile(
              icon: Icons.south_west_rounded,
              color: AppColors.emerald,
              title: s.payCustomerToMe,
              subtitle: s.payCustomerToMeDesc,
              onTap: () {
                Navigator.of(ctx).pop();
                showRecordPaymentSheet(
                  context,
                  initialType: PaymentType.customerToTrader,
                );
              },
            ),
            _QuickMenuTile(
              icon: Icons.north_east_rounded,
              color: AppColors.amber,
              title: s.payMeToImporter,
              subtitle: s.payMeToImporterDesc,
              onTap: () {
                Navigator.of(ctx).pop();
                showRecordPaymentSheet(
                  context,
                  initialType: PaymentType.traderToImporter,
                );
              },
            ),
            const Divider(height: 16),
            _QuickMenuTile(
              icon: Icons.sell_outlined,
              color: AppColors.slateBlue,
              title: s.actionCreditSale,
              subtitle: s.tabCustomers,
              onTap: () {
                Navigator.of(ctx).pop();
                showRecordDebtSheet(
                  context,
                  initialType: LedgerEntryType.customerSale,
                );
              },
            ),
            _QuickMenuTile(
              icon: Icons.inventory_2_outlined,
              color: AppColors.navyDark,
              title: s.actionStockCredit,
              subtitle: s.tabImporters,
              onTap: () {
                Navigator.of(ctx).pop();
                showRecordDebtSheet(
                  context,
                  initialType: LedgerEntryType.importerIntake,
                );
              },
            ),
            _QuickMenuTile(
              icon: Icons.person_add_alt_1_rounded,
              color: AppColors.inkSecondary,
              title: s.addContact,
              subtitle:
                  '${s.roleLabel(ContactRole.customer)} / ${s.roleLabel(ContactRole.importer)}',
              onTap: () {
                Navigator.of(ctx).pop();
                showAddContactSheet(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final pendingCount = controller.pendingPassThroughs.length +
        controller.disputedPassThroughs.length;

    final ledgerPages = [
      HomeScreen(
        onNavigateLedger: _openLedgerTab,
        onOpenStore: () => _slideToPage(1),
      ),
      LedgerScreen(initialTab: _ledgerTab),
      const ContactsScreen(),
      const SettingsScreen(),
    ];

    final ledgerScaffold = Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: ledgerPages,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showQuickEntrySheet,
        tooltip: s.quickEntry,
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.space_dashboard_outlined),
              selectedIcon: const Icon(Icons.space_dashboard_rounded),
              label: s.navHome,
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: pendingCount > 0,
                backgroundColor: AppColors.amber,
                label: Text('$pendingCount'),
                child: const Icon(Icons.account_balance_wallet_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: pendingCount > 0,
                backgroundColor: AppColors.amber,
                label: Text('$pendingCount'),
                child: const Icon(Icons.account_balance_wallet_rounded),
              ),
              label: s.navLedger,
            ),
            NavigationDestination(
              icon: const Icon(Icons.people_outline_rounded),
              selectedIcon: const Icon(Icons.people_rounded),
              label: s.navContacts,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: s.navSettings,
            ),
          ],
        ),
      ),
    );

    final storeShell = StoreShell(
      onSwitchToLedger: () => _slideToPage(0),
      onTabChanged: (idx) {
        if (_storeIndex != idx) {
          setState(() => _storeIndex = idx);
        }
      },
    );

    // Performance design:
    // • Both environments are wrapped in RepaintBoundary & passed via `child:`
    //   so dragging sideways causes ZERO widget rebuilds and tracks 1:1 with touch.
    // • No ClipRRect, no full-screen BoxShadow blur, no Opacity saveLayer.
    // • Depth + fade effect uses only GPU Transform.scale + translucent scrim overlay.
    // • Environment swipe is enabled ONLY on Home (Ledger) or Overview (Store),
    //   so inner tabs (e.g. Ledger TabBarView) and filter chips own horizontal swipes.
    return ColoredBox(
      color: const Color(0xFF0E2A33),
      child: PageView(
        controller: _pageCtrl,
        physics: _canSwipeEnvironments
            ? const PageScrollPhysics(parent: ClampingScrollPhysics())
            : const NeverScrollableScrollPhysics(),
        onPageChanged: (idx) {
          if (_activeEnvPage != idx) {
            setState(() => _activeEnvPage = idx);
          }
        },
        children: [
          _LightweightEnvPage(
            controller: _pageCtrl,
            index: 0,
            scrimColor: const Color(0xFF0E233A),
            child: RepaintBoundary(child: ledgerScaffold),
          ),
          _LightweightEnvPage(
            controller: _pageCtrl,
            index: 1,
            scrimColor: const Color(0xFF09312B),
            child: RepaintBoundary(child: storeShell),
          ),
        ],
      ),
    );
  }
}

class _LightweightEnvPage extends StatelessWidget {
  const _LightweightEnvPage({
    required this.controller,
    required this.index,
    required this.scrimColor,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Color scrimColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, cachedChild) {
        final double page =
            (controller.hasClients && controller.position.haveDimensions)
                ? (controller.page ?? controller.initialPage.toDouble())
                : controller.initialPage.toDouble();
        final double abs = (page - index).abs().clamp(0.0, 1.0);

        // Zero transform / overlay cost while resting on a page.
        if (abs < 0.001) {
          return cachedChild!;
        }

        final double scale = 1.0 - (0.045 * abs);
        final int scrimAlpha = (abs * 115).round();

        return Transform.scale(
          scale: scale,
          child: Stack(
            fit: StackFit.expand,
            children: [
              cachedChild!,
              IgnorePointer(
                child: ColoredBox(color: scrimColor.withAlpha(scrimAlpha)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickMenuTile extends StatelessWidget {
  const _QuickMenuTile({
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
          color: color.withAlpha(22),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          color: AppColors.inkMuted,
          height: 1.25,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.inkMuted,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
