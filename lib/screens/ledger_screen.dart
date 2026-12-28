import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import 'contact_detail_screen.dart';
import 'home_screen.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key, required this.initialTab});

  final int initialTab;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _balanceFilter = 'all';
  String _transferFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void didUpdateWidget(covariant LedgerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tabController.animateTo(widget.initialTab.clamp(0, 2));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final pendingCount = controller.pendingPassThroughs.length +
        controller.disputedPassThroughs.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.navLedger),
        actions: const [LanguageToggleButton()],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              indicatorPadding: const EdgeInsets.all(3),
              labelColor: AppColors.navy,
              unselectedLabelColor: AppColors.inkMuted,
              labelStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              unselectedLabelStyle:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              tabs: [
                Tab(text: s.tabCustomers),
                Tab(text: s.tabImporters),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          s.tabPassThrough,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (pendingCount > 0) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: AppColors.amber,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$pendingCount',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => _searchCtrl.clear(),
                      )
                    : null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _BalanceListTab(
                  items: controller.customerBalances,
                  isImporter: false,
                  query: _query,
                  filter: _balanceFilter,
                  onFilterChanged: (v) => setState(() => _balanceFilter = v),
                ),
                _BalanceListTab(
                  items: controller.importerBalances,
                  isImporter: true,
                  query: _query,
                  filter: _balanceFilter,
                  onFilterChanged: (v) => setState(() => _balanceFilter = v),
                ),
                _PassThroughTab(
                  payments: controller.passThroughPayments,
                  query: _query,
                  filter: _transferFilter,
                  onFilterChanged: (v) => setState(() => _transferFilter = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceListTab extends StatelessWidget {
  const _BalanceListTab({
    required this.items,
    required this.isImporter,
    required this.query,
    required this.filter,
    required this.onFilterChanged,
  });

  final List<ContactBalance> items;
  final bool isImporter;
  final String query;
  final String filter;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;

    final filtered = items.where((b) {
      if (query.isNotEmpty) {
        final matchName = b.contact.name.toLowerCase().contains(query);
        final matchPhone = b.contact.phone.toLowerCase().contains(query);
        if (!matchName && !matchPhone) return false;
      }
      switch (filter) {
        case 'active':
          return b.balance > 0;
        case 'overdue':
          return b.isOverdue;
        case 'settled':
          return b.balance <= 0 && b.totalCharged > 0;
        default:
          return true;
      }
    }).toList();

    final chips = [
      ('all', s.filterAll),
      ('active', s.filterActive),
      ('overdue', s.filterOverdue),
      ('settled', s.filterSettled),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chips.map((c) {
              final selected = filter == c.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(c.$2),
                  selected: selected,
                  onSelected: (_) => onFilterChanged(c.$1),
                  selectedColor: AppColors.navySoft,
                  checkmarkColor: AppColors.navy,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.navy : AppColors.inkSecondary,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.navy : AppColors.border,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.account_balance_wallet_outlined,
            message: s.noContactsMatch,
          )
        else
          ...filtered.map(
            (bal) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ContactLedgerCard(
                balance: bal,
                isImporter: isImporter,
              ),
            ),
          ),
      ],
    );
  }
}

class _ContactLedgerCard extends StatelessWidget {
  const _ContactLedgerCard({
    required this.balance,
    required this.isImporter,
  });

  final ContactBalance balance;
  final bool isImporter;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;

    final statusWidget = balance.balance < -0.01
        ? StatusBadge(
            label: s.advanceCredit,
            color: AppColors.slateBlue,
            background: AppColors.navySoft,
            icon: Icons.savings_outlined,
          )
        : balance.isSettled
            ? StatusBadge(
                label: s.statusSettled,
                color: AppColors.emerald,
                background: AppColors.emeraldSoft,
                icon: Icons.check_circle_outline_rounded,
              )
            : balance.isOverdue
                ? StatusBadge(
                    label: s.daysOverdue(balance.maxDaysOverdue),
                    color: AppColors.crimson,
                    background: AppColors.crimsonSoft,
                    icon: Icons.warning_amber_rounded,
                  )
                : StatusBadge(
                    label: s.statusActive,
                    color: AppColors.navy,
                    background: AppColors.navySoft,
                  );

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ContactDetailScreen(
            contactId: balance.contact.id,
            initialImporterView: isImporter,
          ),
        ),
      ),
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                InitialsAvatar(
                  name: balance.contact.name,
                  isImporter: isImporter,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        balance.contact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          statusWidget,
                          if (balance.nextDueDate != null &&
                              !balance.isOverdue &&
                              balance.balance > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              AppFormatters.dayMonth(balance.nextDueDate!),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      AppFormatters.etb(balance.balance),
                      style: AppTextStyles.money.copyWith(
                        fontSize: 15.5,
                        color: balance.balance == 0
                            ? AppColors.emerald
                            : balance.isOverdue
                                ? AppColors.crimson
                                : AppColors.ink,
                      ),
                    ),
                    Text(
                      isImporter ? s.payablesShort : s.receivablesShort,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (balance.pendingPassThrough > 0 ||
                balance.disputedPassThrough > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: balance.disputedPassThrough > 0
                      ? AppColors.crimsonSoft
                      : AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      balance.disputedPassThrough > 0
                          ? Icons.error_outline_rounded
                          : Icons.schedule_rounded,
                      size: 14,
                      color: balance.disputedPassThrough > 0
                          ? AppColors.crimson
                          : AppColors.amber,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        balance.pendingPassThrough > 0
                            ? '${s.pendingAmount(AppFormatters.etb(balance.pendingPassThrough))} · ${s.expectedAfterConfirm}: ${AppFormatters.etb(balance.projectedBalance)}'
                            : '${s.statusDisputed}: ${AppFormatters.etb(balance.disputedPassThrough)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: balance.disputedPassThrough > 0
                              ? AppColors.crimson
                              : AppColors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PassThroughTab extends StatelessWidget {
  const _PassThroughTab({
    required this.payments,
    required this.query,
    required this.filter,
    required this.onFilterChanged,
  });

  final List<PaymentRecord> payments;
  final String query;
  final String filter;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    final filtered = payments.where((p) {
      if (filter == 'pending' &&
          p.verificationStatus != VerificationStatus.pending) {
        return false;
      }
      if (filter == 'confirmed' &&
          p.verificationStatus != VerificationStatus.confirmed) {
        return false;
      }
      if (filter == 'disputed' &&
          p.verificationStatus != VerificationStatus.disputed) {
        return false;
      }
      if (query.isNotEmpty) {
        final cust =
            controller.contactById(p.customerId)?.name.toLowerCase() ?? '';
        final imp =
            controller.contactById(p.importerId)?.name.toLowerCase() ?? '';
        final ref = p.referenceNo.toLowerCase();
        return cust.contains(query) ||
            imp.contains(query) ||
            ref.contains(query);
      }
      return true;
    }).toList();

    final chips = [
      ('all', s.filterAll),
      ('pending', s.filterPending),
      ('disputed', s.filterDisputed),
      ('confirmed', s.filterConfirmed),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: chips.map((c) {
              final selected = filter == c.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(c.$2),
                  selected: selected,
                  onSelected: (_) => onFilterChanged(c.$1),
                  selectedColor: AppColors.navySoft,
                  checkmarkColor: AppColors.navy,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.navy : AppColors.inkSecondary,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.navy : AppColors.border,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          EmptyStateCard(
            icon: Icons.swap_horiz_rounded,
            message: s.noTransfersMatch,
          )
        else
          ...filtered.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PassThroughCard(payment: p),
            ),
          ),
      ],
    );
  }
}
