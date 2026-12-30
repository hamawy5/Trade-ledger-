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
  bool _canSwipe = true;
  final Set<int> _visitedLedgerTabs = {0};

  void _syncSwipeLock() {
    final nextCanSwipe =
        _activeEnvPage == 0 ? _selectedIndex == 0 : _storeIndex == 0;
    if (nextCanSwipe != _canSwipe) {
      setState(() => _canSwipe = nextCanSwipe);
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _slideToPage(int page) {
    _pageCtrl.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _openLedgerTab(int tabIndex) {
    setState(() {
      _ledgerTab = tabIndex;
      _selectedIndex = 1;
      _visitedLedgerTabs.add(1);
      _canSwipe = false;
    });
  }

  void _selectLedgerTab(int idx) {
    setState(() {
      _selectedIndex = idx;
      _visitedLedgerTabs.add(idx);
      _canSwipe = _activeEnvPage == 0 ? idx == 0 : _storeIndex == 0;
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
      _visitedLedgerTabs.contains(1)
          ? LedgerScreen(initialTab: _ledgerTab)
          : const SizedBox.shrink(),
      _visitedLedgerTabs.contains(2)
          ? const ContactsScreen()
          : const SizedBox.shrink(),
      _visitedLedgerTabs.contains(3)
          ? const SettingsScreen()
          : const SizedBox.shrink(),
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
          onDestinationSelected: _selectLedgerTab,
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
          _storeIndex = idx;
          _syncSwipeLock();
        }
      },
    );

    // Pure native PageView engineered for zero mid-swipe / mid-animation stutter:
    // • `onPageChanged` NEVER calls setState (fires at 50% midpoint!).
    // • `_syncSwipeLock()` only runs on `ScrollEndNotification` (depth == 0),
    //   AFTER a drag or top-button `animateToPage` completely settles.
    // • `allowImplicitScrolling: true` pre-renders the adjacent page offscreen
    //   so even the very first drag tracks 1:1 with your finger.
    // • Each environment sits inside a RepaintBoundary (single GPU texture slide).
    // • Environment swipe is enabled ONLY on Home (Ledger) or Overview (Store).
    return NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            _pageCtrl.hasClients &&
            _pageCtrl.position.haveDimensions) {
          _activeEnvPage = (_pageCtrl.page ?? _activeEnvPage.toDouble()).round();
          _syncSwipeLock();
        }
        return false;
      },
      child: PageView(
        controller: _pageCtrl,
        allowImplicitScrolling: true,
        physics: _canSwipe
            ? const ClampingScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        onPageChanged: (idx) {
          _activeEnvPage = idx;
        },
        children: [
          _KeepAlivePage(child: RepaintBoundary(child: ledgerScaffold)),
          _KeepAlivePage(child: RepaintBoundary(child: storeShell)),
        ],
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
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
