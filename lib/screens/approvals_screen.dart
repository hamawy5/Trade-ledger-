import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/approval_models.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import 'team_settings_screen.dart';

class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  String _filter = 'pending';

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final actor = controller.activeMember;
    final defaultLimit = controller.settings.defaultEmployeeApprovalLimit;

    final items = controller.receiptSubmissions.where((r) {
      if (_filter == 'pending') return r.status == ReceiptStatus.pendingReview;
      if (_filter == 'approved') return r.status == ReceiptStatus.approved;
      if (_filter == 'rejected') return r.status == ReceiptStatus.rejected;
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.approvalsTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              s.approvalsSubtitle,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: AppColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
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
          IconButton(
            tooltip: s.teamTitle,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TeamSettingsScreen()),
            ),
            icon: const Icon(Icons.admin_panel_settings_outlined),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            // Active role & approval limit pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: actor.isAdmin ? AppColors.navySoft : AppColors.amberSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (actor.isAdmin ? AppColors.navy : AppColors.amber)
                      .withAlpha(80),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    actor.isAdmin
                        ? Icons.shield_outlined
                        : Icons.person_outline_rounded,
                    size: 18,
                    color: actor.isAdmin ? AppColors.navy : AppColors.amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${s.activeUserBanner}: ${actor.fullName} · '
                      '${actor.isAdmin ? s.unlimitedApproval : s.limitLabel(AppFormatters.etb(actor.effectiveLimit(defaultLimit)))}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: actor.isAdmin ? AppColors.navy : AppColors.amber,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TeamSettingsScreen(),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(
                      s.edit,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ('pending', s.statusPendingReview),
                  ('approved', s.statusApprovedLabel),
                  ('rejected', s.statusRejectedLabel),
                  ('all', s.filterAll),
                ].map((c) {
                  final selected = _filter == c.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(c.$2),
                      selected: selected,
                      onSelected: (_) => setState(() => _filter = c.$1),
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
            const SizedBox(height: 12),
            if (items.isEmpty)
              EmptyStateCard(
                icon: Icons.mark_email_read_outlined,
                message: s.noPendingReceipts,
              )
            else
              ...items.map(
                (sub) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ReceiptReviewCard(submission: sub),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptReviewCard extends StatelessWidget {
  const _ReceiptReviewCard({required this.submission});

  final ReceiptSubmission submission;

  Future<void> _showEditAndApproveSheet(BuildContext context) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    final suggestedCust = submission.matchedCustomerId ??
        controller
            .suggestContactForReceipt(
              isImporter: false,
              name: submission.senderName,
              account: submission.senderAccount,
            )
            ?.id;
    final suggestedImp = submission.matchedImporterId ??
        controller
            .suggestContactForReceipt(
              isImporter: true,
              name: submission.receiverName,
              account: submission.receiverAccount,
            )
            ?.id;

    var paymentType = submission.suggestedPaymentType;
    var channel = submission.channel;
    String? customerId = suggestedCust;
    String? importerId = suggestedImp;
    var saveSenderAlias = false;
    var saveReceiverAlias = false;
    var saving = false;

    final amountCtrl = TextEditingController(
      text: submission.amount > 0 ? submission.amount.toStringAsFixed(0) : '',
    );
    final refCtrl = TextEditingController(text: submission.referenceNo);
    final senderCtrl = TextEditingController(text: submission.senderName);
    final receiverCtrl = TextEditingController(text: submission.receiverName);
    final receiverAccCtrl =
        TextEditingController(text: submission.receiverAccount);
    final noteCtrl = TextEditingController(text: submission.note);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          final showCustomer = paymentType != PaymentType.traderToImporter;
          final showImporter = paymentType != PaymentType.customerToTrader;
          final custItems = controller.customers;
          final impItems = controller.importers;

          // Keep IDs valid in dropdowns
          if (customerId != null && !custItems.any((c) => c.id == customerId)) {
            customerId = null;
          }
          if (importerId != null && !impItems.any((c) => c.id == importerId)) {
            importerId = null;
          }

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.reviewReceiptTitle,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                // Payment Type (3-way direction)
                Text(
                  s.balanceImpactPreview,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PaymentType.values.map((t) {
                    final selected = paymentType == t;
                    return ChoiceChip(
                      label: Text(s.paymentTypeLabel(t)),
                      selected: selected,
                      onSelected: (_) => setSheetState(() => paymentType = t),
                      selectedColor: AppColors.navySoft,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.navy : AppColors.inkSecondary,
                      ),
                      side: BorderSide(
                        color: selected ? AppColors.navy : AppColors.border,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                // Payment Channel
                Text(
                  s.fieldChannel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PaymentChannel.values.map((ch) {
                    final selected = channel == ch;
                    return ChoiceChip(
                      label: Text(s.channelLabel(ch)),
                      selected: selected,
                      onSelected: (_) => setSheetState(() => channel = ch),
                      selectedColor: AppColors.navySoft,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.navy : AppColors.inkSecondary,
                      ),
                      side: BorderSide(
                        color: selected ? AppColors.navy : AppColors.border,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                // Sender (Customer contact + editable name)
                if (showCustomer) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: customerId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.fieldCustomer,
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                      helperText: suggestedCust != null &&
                              submission.matchedCustomerId == null
                          ? s.suggestedMatchHint
                          : null,
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(s.noneUnlinked),
                      ),
                      ...custItems.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setSheetState(() {
                      customerId = v;
                      if (v == null) saveSenderAlias = false;
                    }),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: senderCtrl,
                  decoration: InputDecoration(
                    labelText: s.senderNameOcr,
                    prefixIcon: const Icon(Icons.north_east_rounded, size: 18),
                  ),
                ),
                if (showCustomer && customerId != null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: saveSenderAlias,
                    dense: true,
                    onChanged: (v) =>
                        setSheetState(() => saveSenderAlias = v ?? false),
                    title: Text(
                      s.saveSenderToCustomer,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 10),
                // Receiver (Importer contact + editable name & account)
                if (showImporter) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: importerId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.fieldImporter,
                      prefixIcon: const Icon(Icons.storefront_outlined),
                      helperText: suggestedImp != null &&
                              submission.matchedImporterId == null
                          ? s.suggestedMatchHint
                          : null,
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(s.noneUnlinked),
                      ),
                      ...impItems.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setSheetState(() {
                      importerId = v;
                      if (v == null) saveReceiverAlias = false;
                    }),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: receiverCtrl,
                  decoration: InputDecoration(
                    labelText: s.receiverNameOcr,
                    prefixIcon: const Icon(Icons.south_west_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: receiverAccCtrl,
                  decoration: InputDecoration(
                    labelText: s.receiverAccountOcr,
                    prefixIcon: const Icon(Icons.numbers_rounded, size: 18),
                  ),
                ),
                if (showImporter && importerId != null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: saveReceiverAlias,
                    dense: true,
                    onChanged: (v) =>
                        setSheetState(() => saveReceiverAlias = v ?? false),
                    title: Text(
                      s.saveReceiverToImporter,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 10),
                // Amount & Reference
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: AppTextStyles.money.copyWith(fontSize: 15),
                        decoration: InputDecoration(
                          labelText: s.fieldAmount,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: refCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: s.receiptRef,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: s.fieldNote),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            final parsedAmount = double.tryParse(
                              amountCtrl.text.replaceAll(',', '').trim(),
                            );
                            if (parsedAmount == null || parsedAmount <= 0) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.crimson,
                                  content: Text(s.invalidAmount),
                                ),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            final edited = submission.copyWith(
                              suggestedPaymentType: paymentType,
                              channel: channel,
                              matchedCustomerId: customerId,
                              clearMatchedCustomer:
                                  !showCustomer || customerId == null,
                              matchedImporterId: importerId,
                              clearMatchedImporter:
                                  !showImporter || importerId == null,
                              senderName: senderCtrl.text.trim(),
                              receiverName: receiverCtrl.text.trim(),
                              receiverAccount: receiverAccCtrl.text.trim(),
                              amount: parsedAmount,
                              referenceNo: refCtrl.text.trim().toUpperCase(),
                              note: noteCtrl.text.trim(),
                            );
                            final err = await controller.approveReceipt(
                              edited,
                              saveSenderToCustomer: saveSenderAlias,
                              saveReceiverToImporter: saveReceiverAlias,
                            );
                            if (!ctx.mounted) return;
                            if (err != null) {
                              setSheetState(() => saving = false);
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.crimson,
                                  content: Text(err),
                                ),
                              );
                              return;
                            }
                            Navigator.of(ctx).pop();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(s.receiptApproved)),
                            );
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(s.approveAndRecord),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final isApproved = submission.status == ReceiptStatus.approved;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isApproved ? s.deleteApprovedTitle : s.deletePendingReceiptTitle,
        ),
        content: Text(
          isApproved ? s.deleteApprovedBody : s.deleteEntryBody,
        ),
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
    final err = await controller.deleteReceiptSubmission(submission);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: err != null ? AppColors.crimson : null,
        content: Text(err ?? s.receiptDeleted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final actor = controller.activeMember;
    final defaultLimit = controller.settings.defaultEmployeeApprovalLimit;

    final isPending = submission.status == ReceiptStatus.pendingReview;
    final isApproved = submission.status == ReceiptStatus.approved;
    final isDuplicate = controller.hasDuplicateReference(submission.referenceNo);
    final blockedForActor = submission.requiresAdminFor(actor, defaultLimit);

    final matchedCust =
        controller.contactById(submission.matchedCustomerId)?.name ??
            (isPending
                ? controller
                    .suggestContactForReceipt(
                      isImporter: false,
                      name: submission.senderName,
                      account: submission.senderAccount,
                    )
                    ?.name
                : null);
    final matchedImp =
        controller.contactById(submission.matchedImporterId)?.name ??
            (isPending
                ? controller
                    .suggestContactForReceipt(
                      isImporter: true,
                      name: submission.receiverName,
                      account: submission.receiverAccount,
                    )
                    ?.name
                : null);

    final hasCriticalFlag = submission.hasBlockingFlag || isDuplicate;

    Future<void> onReject() async {
      await controller.rejectReceipt(submission.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.receiptRejected)),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPending && hasCriticalFlag
              ? AppColors.crimson.withAlpha(110)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top header: status badge + amount
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: StatusBadge(
                  label: isApproved
                      ? s.statusApprovedLabel
                      : submission.status == ReceiptStatus.rejected
                          ? s.statusRejectedLabel
                          : blockedForActor
                              ? s.adminRequiredBadge
                              : s.statusPendingReview,
                  color: isApproved
                      ? AppColors.emerald
                      : submission.status == ReceiptStatus.rejected ||
                              (isPending && hasCriticalFlag)
                          ? AppColors.crimson
                          : AppColors.amber,
                  background: isApproved
                      ? AppColors.emeraldSoft
                      : submission.status == ReceiptStatus.rejected ||
                              (isPending && hasCriticalFlag)
                          ? AppColors.crimsonSoft
                          : AppColors.amberSoft,
                  icon: isApproved
                      ? Icons.verified_rounded
                      : blockedForActor
                          ? Icons.lock_outline_rounded
                          : Icons.receipt_long_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppFormatters.etb(submission.amount),
                style: AppTextStyles.money.copyWith(
                  fontSize: 16.5,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Structured extracted receipt fields
          _ReceiptFieldRow(
            label: s.receiptFrom,
            value:
                '${submission.senderName}${matchedCust != null ? " (✓ $matchedCust)" : ""}',
          ),
          _ReceiptFieldRow(
            label: s.receiptTo,
            value:
                '${submission.receiverName}${submission.receiverAccount.isNotEmpty ? "\n${submission.receiverAccount}" : ""}${matchedImp != null ? " (✓ $matchedImp)" : ""}',
          ),
          _ReceiptFieldRow(
            label: s.fieldChannel,
            value:
                '${s.channelLabel(submission.channel)} · ${s.paymentTypeLabel(submission.suggestedPaymentType)}',
          ),
          _ReceiptFieldRow(
            label: s.receiptDateTime,
            value: AppFormatters.dateTime(submission.paidAt),
          ),
          _ReceiptFieldRow(
            label: s.receiptRef,
            value: submission.referenceNo.isEmpty ? '—' : submission.referenceNo,
            mono: true,
          ),
          _ReceiptFieldRow(
            label: s.receiptConfidence,
            value:
                '${(submission.confidence * 100).round()}% · ${submission.submittedByName}',
          ),
          if (submission.riskFlags.isNotEmpty || (isPending && isDuplicate)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: {
                ...submission.riskFlags,
                if (isPending && isDuplicate) 'duplicate_ref',
              }.map((flag) {
                final critical =
                    ReceiptSubmission.blockingFlags.contains(flag);
                return StatusBadge(
                  label: s.riskFlagLabel(flag),
                  color: critical ? AppColors.crimson : AppColors.amber,
                  background:
                      critical ? AppColors.crimsonSoft : AppColors.amberSoft,
                  icon: critical
                      ? Icons.warning_amber_rounded
                      : Icons.info_outline_rounded,
                );
              }).toList(),
            ),
          ],
          if (isPending && blockedForActor) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.amberSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                s.adminRequiredNotice,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amber,
                ),
              ),
            ),
          ],
          if (!isPending && submission.reviewedByName != null) ...[
            const SizedBox(height: 8),
            Text(
              '${submission.reviewedByName} · ${submission.reviewedAt != null ? AppFormatters.dateTime(submission.reviewedAt!) : ""}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _showEditAndApproveSheet(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: blockedForActor
                          ? AppColors.inkMuted
                          : AppColors.emerald,
                      minimumSize: const Size(0, 40),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: Icon(
                      blockedForActor
                          ? Icons.lock_outline_rounded
                          : Icons.edit_note_rounded,
                      size: 18,
                    ),
                    label: Text(s.editAndApprove),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.crimson,
                    minimumSize: const Size(0, 40),
                    side: BorderSide(color: AppColors.crimson.withAlpha(90)),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(s.reject),
                ),
              ],
            ),
            if (actor.isAdmin) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _confirmDelete(context),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.inkMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: Text(s.delete, style: const TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ] else if (actor.isAdmin) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _confirmDelete(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.crimson,
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: AppColors.crimson.withAlpha(90)),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: Text(
                  isApproved ? s.deleteUndo : s.delete,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReceiptFieldRow extends StatelessWidget {
  const _ReceiptFieldRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
                fontFeatures:
                    mono ? const [FontFeature.tabularFigures()] : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
