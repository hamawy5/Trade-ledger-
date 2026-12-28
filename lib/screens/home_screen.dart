import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/record_debt_sheet.dart';
import '../widgets/record_payment_sheet.dart';
import 'approvals_screen.dart';
import 'contact_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateLedger,
    this.onOpenStore,
  });

  final ValueChanged<int> onNavigateLedger;
  final VoidCallback? onOpenStore;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;

    final pending = [
      ...controller.disputedPassThroughs,
      ...controller.pendingPassThroughs,
    ];
    final overdue = controller.overdueCustomers;
    final recent = controller.recentActivity;
    final net = controller.netPosition;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.settings.businessName,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              s.overviewSubtitle,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
          if (onOpenStore != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: onOpenStore,
                style: TextButton.styleFrom(
                  foregroundColor: StoreColors.teal,
                  backgroundColor: StoreColors.tealSoft,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.warehouse_outlined, size: 15),
                label: Text(
                  s.storeSwitchLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (controller.isCloudSignedIn)
            IconButton(
              tooltip: s.liveSyncNow,
              icon: controller.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.navy,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
              onPressed: () async {
                await controller.refreshFromCloud();
                if (!context.mounted) return;
                final err = controller.lastCloudError;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: err != null ? AppColors.crimson : null,
                    content: Text(err ?? s.syncedJustNow),
                  ),
                );
              },
            ),
          const LanguageToggleButton(),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.navy,
        onRefresh: () async {
          if (controller.isCloudSignedIn) {
            await controller.refreshFromCloud();
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
          if (controller.isDemoData) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.navySoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderStrong.withAlpha(120)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 16, color: AppColors.navy),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.demoBanner,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Hero Net Position Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.navy.withAlpha(42),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      s.netSpread,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withAlpha(200),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(26),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        s.netSpreadHint,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withAlpha(220),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  AppFormatters.etb(net, showSign: true),
                  style: AppTextStyles.money.copyWith(
                    fontSize: 28,
                    color: Colors.white,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 1,
                  color: Colors.white.withAlpha(32),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        label: s.cashOnHand,
                        value: AppFormatters.etb(controller.cashOnHand),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: Colors.white.withAlpha(32),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _HeroStat(
                        label: s.pendingChecks,
                        value: AppFormatters.etbCompact(
                            controller.pendingPassThroughTotal),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 2x2 KPI Strip
          Row(
            children: [
              Expanded(
                child: KpiMetricCard(
                  label: s.customersOweYou,
                  value: AppFormatters.etbCompact(controller.totalReceivable),
                  subtitle: controller.totalReceivable < -0.01
                      ? s.advanceCredit
                      : '${overdue.length} ${s.filterOverdue.toLowerCase()}',
                  icon: Icons.south_west_rounded,
                  accent: controller.totalReceivable < -0.01
                      ? AppColors.slateBlue
                      : AppColors.emerald,
                  onTap: () => onNavigateLedger(0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiMetricCard(
                  label: s.youOweImporters,
                  value: AppFormatters.etbCompact(controller.totalPayable),
                  subtitle:
                      '${controller.overdueImporters.length} ${s.filterOverdue.toLowerCase()}',
                  icon: Icons.north_east_rounded,
                  accent: AppColors.crimson,
                  onTap: () => onNavigateLedger(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Quick Actions
          SectionHeader(title: s.quickActions),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.swap_horiz_rounded,
                    label: s.actionDirectTransfer,
                    accent: AppColors.navy,
                    onTap: () => showRecordPaymentSheet(
                      context,
                      initialType: PaymentType.directToImporter,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.payments_outlined,
                    label: s.actionRecordPayment,
                    accent: AppColors.emerald,
                    onTap: () => showRecordPaymentSheet(
                      context,
                      initialType: PaymentType.customerToTrader,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.sell_outlined,
                    label: s.actionCreditSale,
                    accent: AppColors.slateBlue,
                    onTap: () => showRecordDebtSheet(
                      context,
                      initialType: LedgerEntryType.customerSale,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.inventory_2_outlined,
                    label: s.actionStockCredit,
                    accent: AppColors.amber,
                    onTap: () => showRecordDebtSheet(
                      context,
                      initialType: LedgerEntryType.importerIntake,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Telegram Receipt Approvals Entry Card
          InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ApprovalsScreen()),
            ),
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: controller.pendingReceipts.isNotEmpty
                    ? AppColors.amberSoft
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: controller.pendingReceipts.isNotEmpty
                      ? AppColors.amber.withAlpha(110)
                      : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: controller.pendingReceipts.isNotEmpty
                          ? AppColors.amber.withAlpha(32)
                          : AppColors.navySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.telegram_rounded,
                      size: 20,
                      color: controller.pendingReceipts.isNotEmpty
                          ? AppColors.amber
                          : AppColors.navy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.approvalsTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          controller.pendingReceipts.isNotEmpty
                              ? '${controller.pendingReceipts.length} ${s.statusPendingReview} · ${controller.activeMember.fullName}'
                              : s.noPendingReceipts,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: controller.pendingReceipts.isNotEmpty
                                ? AppColors.amber
                                : AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Pending & Disputed Pass-Through Verification Queue
          SectionHeader(
            title: s.needsConfirmation,
            trailingLabel: pending.isNotEmpty ? s.seeAll : null,
            onTrailingTap: () => onNavigateLedger(2),
          ),
          const SizedBox(height: 8),
          if (pending.isEmpty)
            EmptyStateCard(
              icon: Icons.verified_outlined,
              message: s.noPendingTransfers,
            )
          else
            ...pending.take(3).map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: PassThroughCard(payment: p),
                  ),
                ),
          const SizedBox(height: 16),
          // Overdue Follow-Ups
          SectionHeader(
            title: s.overdueFollowUp,
            trailingLabel: overdue.isNotEmpty ? s.seeAll : null,
            onTrailingTap: () => onNavigateLedger(0),
          ),
          const SizedBox(height: 8),
          if (overdue.isEmpty)
            EmptyStateCard(
              icon: Icons.check_circle_outline_rounded,
              message: s.allCaughtUp,
            )
          else
            ...overdue.take(3).map(
                  (bal) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _OverdueRow(balance: bal),
                  ),
                ),
          const SizedBox(height: 16),
          // Recent Activity
          SectionHeader(title: s.recentActivity),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            EmptyStateCard(
              icon: Icons.history_rounded,
              message: s.noTransactionsYet,
            )
          else
            Material(
              color: AppColors.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < recent.take(5).length; i++) ...[
                    if (i > 0) const Divider(indent: 62),
                    _RecentActivityRow(item: recent[i]),
                  ],
                ],
              ),
            ),
        ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: Colors.white.withAlpha(190),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.money.copyWith(
            fontSize: 15,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverdueRow extends StatelessWidget {
  const _OverdueRow({required this.balance});

  final ContactBalance balance;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ContactDetailScreen(
            contactId: balance.contact.id,
            initialImporterView: false,
          ),
        ),
      ),
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            InitialsAvatar(name: balance.contact.name, radius: 19),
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  StatusBadge(
                    label: s.daysOverdue(balance.maxDaysOverdue),
                    color: AppColors.crimson,
                    background: AppColors.crimsonSoft,
                    icon: Icons.warning_amber_rounded,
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
                    fontSize: 14,
                    color: AppColors.crimson,
                  ),
                ),
                if (balance.pendingPassThrough > 0)
                  Text(
                    s.pendingAmount(
                      AppFormatters.etbCompact(balance.pendingPassThrough),
                    ),
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.amber,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivityRow extends StatelessWidget {
  const _RecentActivityRow({required this.item});

  final TimelineItem item;

  Future<void> _openDetails(BuildContext context) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final isEntry = item.entry != null;
        if (isEntry) {
          final e = item.entry!;
          final contact = controller.contactById(e.contactId);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.entryDetailsTitle,
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                _DetailLine(label: s.fieldItem, value: e.itemSummary),
                _DetailLine(
                  label: s.fieldName,
                  value: contact?.name ?? s.unlinkedParty,
                ),
                _DetailLine(
                  label: s.fieldAmount,
                  value: AppFormatters.etb(e.amount),
                ),
                _DetailLine(
                  label: s.fieldDate,
                  value: AppFormatters.shortDate(e.issueDate),
                ),
                _DetailLine(
                  label: s.fieldDueDate,
                  value: AppFormatters.shortDate(e.dueDate),
                ),
                if (e.note.isNotEmpty)
                  _DetailLine(label: s.fieldNote, value: e.note),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (dCtx) => AlertDialog(
                          title: Text(s.deleteEntryTitle),
                          content: Text(s.deleteEntryBody),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dCtx).pop(false),
                              child: Text(s.cancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(dCtx).pop(true),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.crimson,
                              ),
                              child: Text(s.delete),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      final err = await controller.deleteLedgerEntry(e.id);
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.crimson,
                            content: Text(err),
                          ),
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.crimson,
                      side: BorderSide(color: AppColors.crimson.withAlpha(90)),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(s.delete),
                  ),
                ),
              ],
            ),
          );
        }

        final p = item.payment!;
        final cust = controller.contactById(p.customerId)?.name;
        final imp = controller.contactById(p.importerId)?.name;
        final isPassThrough = p.type == PaymentType.directToImporter;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.paymentDetailsTitle,
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  if (p.isFromTelegram)
                    StatusBadge(
                      label: s.sourceTelegram,
                      color: AppColors.navy,
                      background: AppColors.navySoft,
                      icon: Icons.telegram_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _DetailLine(
                label: s.balanceImpactPreview,
                value: s.paymentTypeLabel(p.type),
              ),
              _DetailLine(
                label: s.fieldAmount,
                value: AppFormatters.etb(p.amount),
              ),
              _DetailLine(
                label: s.fieldChannel,
                value: s.channelLabel(p.channel),
              ),
              _DetailLine(
                label: s.fieldDate,
                value: AppFormatters.dateTime(p.date),
              ),
              if (p.type != PaymentType.traderToImporter)
                _DetailLine(
                  label: s.fieldCustomer,
                  value: cust ??
                      (p.senderName.isNotEmpty
                          ? p.senderName
                          : s.unlinkedParty),
                ),
              if (p.type != PaymentType.customerToTrader)
                _DetailLine(
                  label: s.fieldImporter,
                  value: imp ??
                      (p.receiverName.isNotEmpty
                          ? p.receiverName
                          : s.unlinkedParty),
                ),
              if (p.senderName.isNotEmpty && cust != null)
                _DetailLine(label: s.receiptFrom, value: p.senderName),
              if (p.receiverName.isNotEmpty && imp != null)
                _DetailLine(label: s.receiptTo, value: p.receiverName),
              if (p.referenceNo.isNotEmpty)
                _DetailLine(label: s.receiptRef, value: p.referenceNo),
              if (p.note.isNotEmpty)
                _DetailLine(label: s.fieldNote, value: p.note),
              if (isPassThrough) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (p.verificationStatus != VerificationStatus.confirmed)
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            await controller.updateVerificationStatus(
                              p.id,
                              VerificationStatus.confirmed,
                            );
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                          ),
                          child: Text(s.confirm),
                        ),
                      ),
                    if (p.verificationStatus != VerificationStatus.confirmed &&
                        p.verificationStatus != VerificationStatus.disputed)
                      const SizedBox(width: 8),
                    if (p.verificationStatus != VerificationStatus.disputed)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await controller.updateVerificationStatus(
                              p.id,
                              VerificationStatus.disputed,
                            );
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                          },
                          child: Text(s.dispute),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (dCtx) => AlertDialog(
                        title: Text(s.deleteEntryTitle),
                        content: Text(s.deleteEntryBody),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dCtx).pop(false),
                            child: Text(s.cancel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(dCtx).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.crimson,
                            ),
                            child: Text(s.delete),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    final err = await controller.deletePayment(p.id);
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    if (err != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.crimson,
                          content: Text(err),
                        ),
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.crimson,
                    side: BorderSide(color: AppColors.crimson.withAlpha(90)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(s.delete),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    if (item.entry != null) {
      final e = item.entry!;
      final contact = controller.contactById(e.contactId);
      final isSale = e.type == LedgerEntryType.customerSale;
      return ListTile(
        onTap: () => _openDetails(context),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: (isSale ? AppColors.slateBlue : AppColors.amber)
                .withAlpha(24),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            isSale ? Icons.sell_outlined : Icons.inventory_2_outlined,
            size: 18,
            color: isSale ? AppColors.slateBlue : AppColors.amber,
          ),
        ),
        title: Text(
          e.itemSummary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${contact?.name ?? ''} · ${AppFormatters.dayMonth(e.issueDate)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
        ),
        trailing: Text(
          AppFormatters.etb(e.amount),
          style: AppTextStyles.money.copyWith(
            fontSize: 13,
            color: AppColors.ink,
          ),
        ),
      );
    }

    final p = item.payment!;
    final cust = controller.contactById(p.customerId)?.name ?? p.senderName;
    final imp = controller.contactById(p.importerId)?.name ?? p.receiverName;
    final subtitle = p.type == PaymentType.directToImporter
        ? [cust, imp].where((x) => x.isNotEmpty).join(' → ')
        : p.type == PaymentType.customerToTrader
            ? cust
            : imp;
    final dateText = AppFormatters.dayMonth(p.date);
    final displaySubtitle =
        subtitle.isNotEmpty ? '$subtitle · $dateText' : dateText;
    final isCashOut = p.type == PaymentType.traderToImporter;
    final isCashIn = p.type == PaymentType.customerToTrader;
    final accent = p.verificationStatus == VerificationStatus.disputed
        ? AppColors.crimson
        : p.verificationStatus == VerificationStatus.pending
            ? AppColors.amber
            : isCashOut
                ? AppColors.crimson
                : AppColors.emerald;
    final amountText = isCashOut
        ? AppFormatters.etb(-p.amount)
        : isCashIn
            ? AppFormatters.etb(p.amount, showSign: true)
            : AppFormatters.etb(p.amount);

    return ListTile(
      onTap: () => _openDetails(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: accent.withAlpha(24),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          p.type == PaymentType.directToImporter
              ? Icons.swap_horiz_rounded
              : isCashIn
                  ? Icons.south_west_rounded
                  : Icons.north_east_rounded,
          size: 18,
          color: accent,
        ),
      ),
      title: Text(
        s.paymentTypeLabel(p.type),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        displaySubtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            amountText,
            style: AppTextStyles.money.copyWith(fontSize: 13, color: accent),
          ),
          Text(
            s.channelLabel(p.channel),
            style: const TextStyle(fontSize: 10.5, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable card for Direct-to-Importer pass-through verification actions.
class PassThroughCard extends StatelessWidget {
  const PassThroughCard({super.key, required this.payment});

  final PaymentRecord payment;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final customerName = controller.contactById(payment.customerId)?.name ?? '—';
    final importerName = controller.contactById(payment.importerId)?.name ?? '—';
    final isConfirmed =
        payment.verificationStatus == VerificationStatus.confirmed;
    final isDisputed =
        payment.verificationStatus == VerificationStatus.disputed;

    Future<void> setStatus(VerificationStatus next) async {
      await controller.updateVerificationStatus(payment.id, next);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.statusUpdated)));
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDisputed
              ? AppColors.crimson.withAlpha(110)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: StatusBadge.verification(
                  context,
                  payment.verificationStatus,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppFormatters.etb(payment.amount),
                style: AppTextStyles.money.copyWith(
                  fontSize: 15.5,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 5,
            runSpacing: 2,
            children: [
              Text(
                customerName,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const Icon(Icons.arrow_forward_rounded,
                  size: 14, color: AppColors.navy),
              Text(
                importerName,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${s.channelLabel(payment.channel)}'
                  '${payment.referenceNo.isNotEmpty ? " · Ref: ${payment.referenceNo}" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                AppFormatters.dayMonth(payment.date),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.inkMuted,
                ),
              ),
            ],
          ),
          if (payment.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              payment.note,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.inkMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (!isConfirmed) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => setStatus(VerificationStatus.confirmed),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(s.confirm),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (!isDisputed)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setStatus(VerificationStatus.disputed),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.crimson,
                      minimumSize: const Size(0, 36),
                      side: BorderSide(color: AppColors.crimson.withAlpha(90)),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    icon: const Icon(Icons.flag_outlined, size: 15),
                    label: Text(s.dispute),
                  ),
                ),
              if (isConfirmed || isDisputed) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setStatus(VerificationStatus.pending),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  child: Text(s.reopenPending),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
