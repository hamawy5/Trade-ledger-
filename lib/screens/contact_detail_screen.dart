import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/add_contact_sheet.dart';
import '../widgets/common_widgets.dart';
import '../widgets/record_debt_sheet.dart';
import '../widgets/record_payment_sheet.dart';
import '../widgets/statement_sheet.dart';

class ContactDetailScreen extends StatefulWidget {
  const ContactDetailScreen({
    super.key,
    required this.contactId,
    required this.initialImporterView,
  });

  final String contactId;
  final bool initialImporterView;

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  late bool _isImporterView;

  @override
  void initState() {
    super.initState();
    _isImporterView = widget.initialImporterView;
  }

  Future<void> _confirmDeleteTimelineItem(TimelineItem item) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteEntryTitle),
        content: Text(s.deleteEntryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.crimson),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final err = item.entry != null
        ? await controller.deleteLedgerEntry(item.entry!.id)
        : await controller.deletePayment(item.payment!.id);
    if (!mounted || err == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: AppColors.crimson, content: Text(err)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final contact = controller.contactById(widget.contactId);

    if (contact == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(s.noContactsMatch)),
      );
    }

    final isBoth = contact.role == ContactRole.both;
    final effectiveImpView =
        isBoth ? _isImporterView : contact.role == ContactRole.importer;
    final balance = effectiveImpView
        ? controller.importerBalanceFor(contact)
        : controller.customerBalanceFor(contact);
    final timeline = controller.timelineForContact(contact.id);

    final creditRatio = !effectiveImpView && contact.creditLimit > 0
        ? (balance.balance / contact.creditLimit).clamp(0.0, 1.0)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(contact.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: s.edit,
            onPressed: () => showAddContactSheet(context, existing: contact),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: s.shareStatement,
            onPressed: () => showStatementSheet(
              context,
              contact: contact,
              isImporterView: effectiveImpView,
            ),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (isBoth) ...[
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(s.tabCustomers)),
                ButtonSegment(value: true, label: Text(s.tabImporters)),
              ],
              selected: {_isImporterView},
              onSelectionChanged: (v) =>
                  setState(() => _isImporterView = v.first),
            ),
            const SizedBox(height: 12),
          ],
          // Hero Balance Summary
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: effectiveImpView ? AppColors.navy : AppColors.navyDark,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      effectiveImpView ? s.youOweImporters : s.customersOweYou,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withAlpha(200),
                      ),
                    ),
                    const Spacer(),
                    if (balance.isOverdue)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.crimson,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.daysOverdue(balance.maxDaysOverdue),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else if (balance.balance < -0.01)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.slateBlue,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.advanceCredit,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else if (balance.isSettled)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.emerald,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.statusSettled,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppFormatters.etb(balance.balance),
                  style: AppTextStyles.money.copyWith(
                    fontSize: 28,
                    color: Colors.white,
                  ),
                ),
                if (balance.pendingPassThrough > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${s.pendingAmount(AppFormatters.etb(balance.pendingPassThrough))} · ${s.expectedAfterConfirm}: ${AppFormatters.etb(balance.projectedBalance)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.totalCharged,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withAlpha(180),
                            ),
                          ),
                          Text(
                            AppFormatters.etb(balance.totalCharged),
                            style: AppTextStyles.money.copyWith(
                              fontSize: 14,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.totalConfirmed,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withAlpha(180),
                            ),
                          ),
                          Text(
                            AppFormatters.etb(balance.confirmedPaid),
                            style: AppTextStyles.money.copyWith(
                              fontSize: 14,
                              color: const Color(0xFF6EE7B7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Action Bar
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showRecordPaymentSheet(
                    context,
                    initialType: effectiveImpView
                        ? PaymentType.traderToImporter
                        : PaymentType.directToImporter,
                    preselectedCustomerId:
                        effectiveImpView ? null : contact.id,
                    preselectedImporterId:
                        effectiveImpView ? contact.id : null,
                  ),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: Text(s.actionRecordPayment),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => showRecordDebtSheet(
                  context,
                  initialType: effectiveImpView
                      ? LedgerEntryType.importerIntake
                      : LedgerEntryType.customerSale,
                  preselectedContactId: contact.id,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(s.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Contact Meta Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (contact.phone.isNotEmpty)
                  _MetaRow(
                    icon: Icons.phone_outlined,
                    text: contact.phone,
                    onCopy: () async {
                      await Clipboard.setData(
                          ClipboardData(text: contact.phone));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(s.copied)));
                    },
                  ),
                if (contact.address.isNotEmpty)
                  _MetaRow(
                    icon: Icons.location_on_outlined,
                    text: contact.address,
                  ),
                if (contact.bankInfo.isNotEmpty)
                  _MetaRow(
                    icon: Icons.account_balance_outlined,
                    text: contact.bankInfo,
                    highlight: true,
                    onCopy: () async {
                      await Clipboard.setData(
                          ClipboardData(text: contact.bankInfo));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(s.copied)));
                    },
                  ),
                if (contact.extraAccounts.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    s.extraAccountsTitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...contact.extraAccounts.map((acc) {
                    final display = [
                      s.channelLabel(acc.channel),
                      if (acc.holderName.isNotEmpty) acc.holderName,
                      if (acc.accountNumber.isNotEmpty) acc.accountNumber,
                    ].join(' · ');
                    return _MetaRow(
                      icon: Icons.alternate_email_rounded,
                      text: display,
                      onCopy: acc.accountNumber.isNotEmpty
                          ? () async {
                              await Clipboard.setData(
                                ClipboardData(text: acc.accountNumber),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.copied)),
                              );
                            }
                          : null,
                    );
                  }),
                ],
                if (creditRatio != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${s.creditUsage}: ${(creditRatio * 100).round()}% (${AppFormatters.etbCompact(contact.creditLimit)})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: creditRatio,
                      minHeight: 7,
                      backgroundColor: AppColors.surfaceMuted,
                      valueColor: AlwaysStoppedAnimation(
                        creditRatio >= 0.85
                            ? AppColors.crimson
                            : creditRatio >= 0.6
                                ? AppColors.amber
                                : AppColors.emerald,
                      ),
                    ),
                  ),
                ],
                if (contact.notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    contact.notes,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkMuted,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: s.timeline,
            trailingLabel: s.shareStatement,
            onTrailingTap: () => showStatementSheet(
              context,
              contact: contact,
              isImporterView: effectiveImpView,
            ),
          ),
          const SizedBox(height: 8),
          if (timeline.isEmpty)
            EmptyStateCard(
              icon: Icons.history_rounded,
              message: s.noTransactionsYet,
            )
          else
            ...timeline.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _TimelineCard(
                  item: item,
                  onDelete: () => _confirmDeleteTimelineItem(item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.text,
    this.highlight = false,
    this.onCopy,
  });

  final IconData icon;
  final String text;
  final bool highlight;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon,
              size: 16,
              color: highlight ? AppColors.navy : AppColors.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: highlight ? AppColors.navy : AppColors.ink,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 15),
              visualDensity: VisualDensity.compact,
              color: AppColors.inkMuted,
            ),
        ],
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({
    required this.item,
    required this.onDelete,
  });

  final TimelineItem item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    if (item.entry != null) {
      final e = item.entry!;
      final linkedImp = controller.contactById(e.linkedImporterId);
      return Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.slateBlue.withAlpha(22),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                e.type == LedgerEntryType.customerSale
                    ? Icons.sell_outlined
                    : Icons.inventory_2_outlined,
                size: 18,
                color: AppColors.slateBlue,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.itemSummary,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${s.entryTypeLabel(e.type)} · ${AppFormatters.shortDate(e.issueDate)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  Text(
                    '${s.fieldDueDate}: ${AppFormatters.shortDate(e.dueDate)}'
                    '${linkedImp != null ? " · ${linkedImp.name}" : ""}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  if (e.note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      e.note,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '+${AppFormatters.etb(e.amount)}',
                  style: AppTextStyles.money.copyWith(
                    fontSize: 13.5,
                    color: AppColors.ink,
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  visualDensity: VisualDensity.compact,
                  color: AppColors.inkMuted,
                ),
              ],
            ),
          ],
        ),
      );
    }

    final p = item.payment!;
    final isPassThrough = p.type == PaymentType.directToImporter;
    final counterparty = p.type == PaymentType.directToImporter
        ? '${controller.contactById(p.customerId)?.name ?? ""} → ${controller.contactById(p.importerId)?.name ?? ""}'
        : '';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: p.verificationStatus == VerificationStatus.disputed
              ? AppColors.crimson.withAlpha(110)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (p.verificationStatus == VerificationStatus.disputed
                          ? AppColors.crimson
                          : p.verificationStatus == VerificationStatus.pending
                              ? AppColors.amber
                              : AppColors.emerald)
                      .withAlpha(22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isPassThrough
                      ? Icons.swap_horiz_rounded
                      : p.type == PaymentType.customerToTrader
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                  size: 18,
                  color: p.verificationStatus == VerificationStatus.disputed
                      ? AppColors.crimson
                      : p.verificationStatus == VerificationStatus.pending
                          ? AppColors.amber
                          : AppColors.emerald,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.paymentTypeLabel(p.type),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${s.channelLabel(p.channel)} · ${AppFormatters.shortDate(p.date)}'
                      '${p.referenceNo.isNotEmpty ? "\nRef: ${p.referenceNo}" : ""}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (counterparty.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        counterparty,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '-${AppFormatters.etb(p.amount)}',
                    style: AppTextStyles.money.copyWith(
                      fontSize: 13.5,
                      color: AppColors.emerald,
                    ),
                  ),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    visualDensity: VisualDensity.compact,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
            ],
          ),
          if (isPassThrough) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                StatusBadge.verification(context, p.verificationStatus),
                const Spacer(),
                if (p.verificationStatus != VerificationStatus.confirmed)
                  TextButton(
                    onPressed: () => controller.updateVerificationStatus(
                      p.id,
                      VerificationStatus.confirmed,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.emerald,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(s.confirm),
                  ),
                if (p.verificationStatus != VerificationStatus.disputed)
                  TextButton(
                    onPressed: () => controller.updateVerificationStatus(
                      p.id,
                      VerificationStatus.disputed,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.crimson,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(s.dispute),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
