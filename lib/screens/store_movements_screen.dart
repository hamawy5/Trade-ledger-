import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/store_voucher_detail_sheet.dart';

class StoreMovementsScreen extends StatefulWidget {
  const StoreMovementsScreen({super.key, required this.onSwitchToLedger});

  final VoidCallback onSwitchToLedger;

  @override
  State<StoreMovementsScreen> createState() => _StoreMovementsScreenState();
}

class _StoreMovementsScreenState extends State<StoreMovementsScreen> {
  String _filter = 'all';

  Future<void> _confirmDeleteVoucher(StoreVoucher voucher) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: StoreTheme.light(),
        child: AlertDialog(
          title: Text(s.storeDeleteVoucherTitle),
          content: Text(s.storeDeleteVoucherBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: StoreColors.terracotta,
              ),
              child: Text(s.delete),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final err = await controller.deleteStoreVoucher(voucher.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: err != null ? StoreColors.terracotta : null,
        content: Text(err ?? s.storeVoucherDeleted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;

    final vouchers = controller.storeVouchers.where((v) {
      if (_filter == 'in') return v.type == StoreMovementType.stockIn;
      if (_filter == 'out') return v.type == StoreMovementType.stockOut;
      if (_filter == 'adj') return v.type == StoreMovementType.adjustment;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: StoreColors.canvas,
      appBar: AppBar(
        backgroundColor: StoreColors.canvas,
        title: Text(
          s.storeNavMovements,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: StoreColors.tealDark,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: widget.onSwitchToLedger,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.navy,
              backgroundColor: AppColors.navySoft,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 15),
            label: Text(
              s.ledgerSwitchLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const LanguageToggleButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('all', s.filterAll),
                ('in', s.storeFilterEntered),
                ('out', s.storeFilterExited),
                ('adj', s.storeFilterAdjusted),
              ].map((c) {
                final selected = _filter == c.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(c.$2),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = c.$1),
                    selectedColor: StoreColors.tealSoft,
                    checkmarkColor: StoreColors.teal,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected ? StoreColors.teal : StoreColors.inkSecondary,
                    ),
                    side: BorderSide(
                      color: selected ? StoreColors.teal : StoreColors.border,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (vouchers.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: StoreColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: StoreColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 30,
                    color: StoreColors.inkMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.storeNoVouchers,
                    style: const TextStyle(color: StoreColors.inkMuted),
                  ),
                ],
              ),
            )
          else
            ...vouchers.map((v) {
              final isIn = v.type == StoreMovementType.stockIn;
              final isOut = v.type == StoreMovementType.stockOut;
              final color = isIn
                  ? StoreColors.teal
                  : isOut
                      ? StoreColors.ochre
                      : StoreColors.inkSecondary;
              final bg = isIn
                  ? StoreColors.tealSoft
                  : isOut
                      ? StoreColors.ochreSoft
                      : StoreColors.surfaceMuted;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: StoreColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => showStoreVoucherDetailSheet(context, v),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: StoreColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusBadge(
                                label:
                                    '${v.voucherNo} · ${s.storeMovementTypeLabel(v.type.name)}',
                                color: color,
                                background: bg,
                                icon: isIn
                                    ? Icons.south_west_rounded
                                    : isOut
                                        ? Icons.north_east_rounded
                                        : Icons.tune_rounded,
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: s.delete,
                                visualDensity: VisualDensity.compact,
                                color: StoreColors.inkMuted,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                onPressed: () => _confirmDeleteVoucher(v),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (v.partyLabel.isNotEmpty)
                                s.displayStorePartyLabel(v.partyLabel),
                              AppFormatters.dateTime(v.date),
                            ].join(' · '),
                            style: const TextStyle(
                              fontSize: 12,
                              color: StoreColors.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...v.items.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.displayName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: StoreColors.ink,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    item.formatMovementQty(),
                                    style: AppTextStyles.money.copyWith(
                                      fontSize: 13,
                                      color: item.qtyDelta >= 0
                                          ? StoreColors.teal
                                          : StoreColors.ochre,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (v.note.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              v.note,
                              style: const TextStyle(
                                fontSize: 12,
                                color: StoreColors.inkMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                s.storeTapForDetails,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: StoreColors.teal,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 15,
                                color: StoreColors.teal,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
