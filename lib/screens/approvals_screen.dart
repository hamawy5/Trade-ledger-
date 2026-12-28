import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/approval_models.dart';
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
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final actor = controller.activeMember;
    final defaultLimit = controller.settings.defaultEmployeeApprovalLimit;

    final isPending = submission.status == ReceiptStatus.pendingReview;
    final isApproved = submission.status == ReceiptStatus.approved;
    final isDuplicate = controller.hasDuplicateReference(submission.referenceNo);
    final blockedForActor =
        submission.requiresAdminFor(actor, defaultLimit);

    final matchedCust =
        controller.contactById(submission.matchedCustomerId)?.name;
    final matchedImp =
        controller.contactById(submission.matchedImporterId)?.name;

    final hasCriticalFlag = submission.hasBlockingFlag || isDuplicate;

    Future<void> onApprove() async {
      final err = await controller.approveReceipt(submission);
      if (!context.mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.crimson,
            content: Text(err),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.receiptApproved)),
      );
    }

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
            value: submission.referenceNo.isEmpty
                ? '—'
                : submission.referenceNo,
            mono: true,
          ),
          _ReceiptFieldRow(
            label: s.receiptConfidence,
            value:
                '${(submission.confidence * 100).round()}% · ${submission.submittedByName}',
          ),
          if (submission.riskFlags.isNotEmpty || isDuplicate) ...[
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
                    onPressed: onApprove,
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
                          : Icons.check_rounded,
                      size: 17,
                    ),
                    label: Text(s.approveAndRecord),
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
