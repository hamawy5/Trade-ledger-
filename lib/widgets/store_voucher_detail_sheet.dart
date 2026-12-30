import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import 'common_widgets.dart';

/// Shows a rich detail bottom sheet for a StoreHouse voucher, displaying
/// exact date/time, party label, every material/variant line with entered and
/// base units, note, summary totals, and a Reverse & Delete action.
Future<void> showStoreVoucherDetailSheet(
  BuildContext context,
  StoreVoucher voucher,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Theme(
      data: StoreTheme.light(),
      child: _StoreVoucherDetailSheet(voucher: voucher),
    ),
  );
}

class _StoreVoucherDetailSheet extends StatefulWidget {
  const _StoreVoucherDetailSheet({required this.voucher});

  final StoreVoucher voucher;

  @override
  State<_StoreVoucherDetailSheet> createState() =>
      _StoreVoucherDetailSheetState();
}

class _StoreVoucherDetailSheetState extends State<_StoreVoucherDetailSheet> {
  bool _deleting = false;

  Future<void> _confirmDelete() async {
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
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    final err = await controller.deleteStoreVoucher(widget.voucher.id);
    if (!mounted) return;
    if (err != null) {
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StoreColors.terracotta,
          content: Text(err),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.storeVoucherDeleted)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LedgerController>().strings;
    final v = widget.voucher;
    final isIn = v.type == StoreMovementType.stockIn;
    final isOut = v.type == StoreMovementType.stockOut;
    final accent = isIn
        ? StoreColors.teal
        : isOut
            ? StoreColors.ochre
            : StoreColors.inkSecondary;
    final softBg = isIn
        ? StoreColors.tealSoft
        : isOut
            ? StoreColors.ochreSoft
            : StoreColors.surfaceMuted;
    final typeIcon = isIn
        ? Icons.south_west_rounded
        : isOut
            ? Icons.north_east_rounded
            : Icons.tune_rounded;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(typeIcon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.voucherNo,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(height: 3),
                    StatusBadge(
                      label: s.storeMovementTypeLabel(v.type.name),
                      color: accent,
                      background: softBg,
                      icon: typeIcon,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Metadata Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: StoreColors.canvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StoreColors.border),
            ),
            child: Column(
              children: [
                _MetaRow(
                  icon: Icons.schedule_rounded,
                  label: s.storeVoucherDate,
                  value: AppFormatters.dateTime(v.date),
                ),
                if (v.partyLabel.isNotEmpty) ...[
                  const Divider(height: 16, color: StoreColors.border),
                  _MetaRow(
                    icon: isOut
                        ? Icons.storefront_outlined
                        : Icons.local_shipping_outlined,
                    label: s.storeVoucherParty,
                    value: s.displayStorePartyLabel(v.partyLabel),
                  ),
                ],
                const Divider(height: 16, color: StoreColors.border),
                _MetaRow(
                  icon: Icons.inventory_2_outlined,
                  label: s.storeVoucherSummary,
                  value: s.storeItemsCount(v.itemCount),
                ),
                const Divider(height: 16, color: StoreColors.border),
                _MetaRow(
                  icon: Icons.calculate_outlined,
                  label: s.storeVoucherTotalMoved,
                  value:
                      '${isIn ? '+' : isOut ? '−' : ''}${formatQty(v.totalAbsQty)}',
                  valueColor: accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Line Items
          Text(
            s.storeVoucherLineItems,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: StoreColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          ...v.items.map((item) {
            final positive = item.qtyDelta >= 0;
            final itemColor = positive ? StoreColors.teal : StoreColors.ochre;
            final hasPackRate = item.enteredUnit.isNotEmpty &&
                item.enteredUnit.toLowerCase() != item.unit.toLowerCase() &&
                item.enteredQty.abs() > 0.001;
            final impliedRate = hasPackRate
                ? (item.qtyDelta.abs() / item.enteredQty.abs())
                : null;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StoreColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: StoreColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: itemColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.materialName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: StoreColors.ink,
                          ),
                        ),
                        if (item.variantLabel.isNotEmpty || hasPackRate) ...[
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (item.variantLabel.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StoreColors.tealSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.variantLabel,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: StoreColors.tealDark,
                                    ),
                                  ),
                                ),
                              if (impliedRate != null)
                                Text(
                                  '1 ${item.enteredUnit} = ${formatQty(impliedRate)} ${item.unit}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: StoreColors.inkMuted,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.formatMovementQty(),
                    textAlign: TextAlign.right,
                    style: AppTextStyles.money.copyWith(
                      fontSize: 13.5,
                      color: itemColor,
                    ),
                  ),
                ],
              ),
            );
          }),
          if (v.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StoreColors.ochreSoft.withAlpha(110),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: StoreColors.ochre.withAlpha(70)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.notes_rounded,
                    size: 16,
                    color: StoreColors.ochre,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      v.note,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: StoreColors.ink,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _deleting ? null : _confirmDelete,
              style: OutlinedButton.styleFrom(
                foregroundColor: StoreColors.terracotta,
                side: BorderSide(color: StoreColors.terracotta.withAlpha(130)),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              label: Text(s.storeVoucherReverseDelete),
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
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: StoreColors.inkMuted),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: StoreColors.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? StoreColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
