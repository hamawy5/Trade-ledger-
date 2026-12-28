import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/store_material_sheet.dart';
import '../widgets/store_voucher_sheet.dart';

class StoreMaterialsScreen extends StatefulWidget {
  const StoreMaterialsScreen({
    super.key,
    required this.onSwitchToLedger,
    this.initialFilter = 'all',
  });

  final VoidCallback onSwitchToLedger;
  final String initialFilter;

  @override
  State<StoreMaterialsScreen> createState() => _StoreMaterialsScreenState();
}

class _StoreMaterialsScreenState extends State<StoreMaterialsScreen> {
  final _searchCtrl = TextEditingController();
  late String _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  @override
  void didUpdateWidget(covariant StoreMaterialsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != oldWidget.initialFilter) {
      _filter = widget.initialFilter;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openMaterialHistory(StoreMaterial mat) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final history = controller.vouchersForMaterial(mat.id);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Theme(
        data: StoreTheme.light(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mat.name,
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        if (mat.category.isNotEmpty)
                          Text(
                            mat.category,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: StoreColors.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: s.edit,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showStoreMaterialSheet(context, existing: mat);
                    },
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: s.delete,
                    color: StoreColors.terracotta,
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (dCtx) => AlertDialog(
                          title: Text(s.storeDeleteMaterialTitle),
                          content: Text(s.storeDeleteMaterialBody),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dCtx).pop(false),
                              child: Text(s.cancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(dCtx).pop(true),
                              style: FilledButton.styleFrom(
                                backgroundColor: StoreColors.terracotta,
                              ),
                              child: Text(s.delete),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      await controller.deleteStoreMaterial(mat.id);
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        showStoreVoucherSheet(
                          context,
                          initialType: StoreMovementType.stockIn,
                          preselectedMaterialId: mat.id,
                        );
                      },
                      icon: const Icon(Icons.south_west_rounded, size: 17),
                      label: Text(s.storeRestock),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: mat.isFinished
                          ? null
                          : () {
                              Navigator.of(ctx).pop();
                              showStoreVoucherSheet(
                                context,
                                initialType: StoreMovementType.stockOut,
                                preselectedMaterialId: mat.id,
                              );
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: StoreColors.ochre,
                      ),
                      icon: const Icon(Icons.north_east_rounded, size: 17),
                      label: Text(s.storeTakeOut),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.storeMovementHistory,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: StoreColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (history.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    s.storeNoVouchers,
                    style: const TextStyle(color: StoreColors.inkMuted),
                  ),
                )
              else
                ...history.expand((v) => v.items
                    .where((i) => i.materialId == mat.id)
                    .map((item) {
                  final positive = item.qtyDelta >= 0;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      positive
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      color: positive ? StoreColors.teal : StoreColors.ochre,
                      size: 19,
                    ),
                    title: Text(
                      '${v.voucherNo}${item.variantLabel.isNotEmpty ? " · ${item.variantLabel}" : ""}'
                      '${v.partyLabel.isNotEmpty ? " · ${v.partyLabel}" : ""}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      AppFormatters.shortDate(v.date),
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      item.formatMovementQty(),
                      style: AppTextStyles.money.copyWith(
                        fontSize: 13,
                        color: positive ? StoreColors.teal : StoreColors.ochre,
                      ),
                    ),
                  );
                })),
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
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = controller.storeMaterials.where((m) {
      if (_filter == 'in_stock' && !m.isInStock) return false;
      if (_filter == 'low' && !m.isLowStock && !m.isFinished) return false;
      if (_filter == 'finished' && !m.isFinished) return false;
      if (query.isNotEmpty) {
        return m.name.toLowerCase().contains(query) ||
            m.category.toLowerCase().contains(query) ||
            m.unit.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: StoreColors.canvas,
      appBar: AppBar(
        backgroundColor: StoreColors.canvas,
        title: Text(
          s.storeNavMaterials,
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
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s.storeSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('all', s.filterAll),
                ('in_stock', s.storeInStock),
                ('low', '${s.storeLowStock} / ${s.storeFinished}'),
                ('finished', s.storeFinished),
              ].map((chip) {
                final selected = _filter == chip.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(chip.$2),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = chip.$1),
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
          if (filtered.isEmpty)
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
                    Icons.inventory_2_outlined,
                    size: 30,
                    color: StoreColors.inkMuted,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.storeNoMaterials,
                    style: const TextStyle(color: StoreColors.inkMuted),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => showStoreMaterialSheet(context),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(s.storeNewMaterial),
                  ),
                ],
              ),
            )
          else
            ...filtered.map((mat) {
              final accent = mat.isFinished
                  ? StoreColors.terracotta
                  : mat.isLowStock
                      ? StoreColors.ochre
                      : StoreColors.teal;
              final bg = mat.isFinished
                  ? StoreColors.terracottaSoft
                  : mat.isLowStock
                      ? StoreColors.ochreSoft
                      : StoreColors.tealSoft;
              final statusLabel = mat.isFinished
                  ? s.storeFinished
                  : mat.isLowStock
                      ? s.storeLowStock
                      : s.storeInStock;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => _openMaterialHistory(mat),
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: StoreColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: mat.isFinished
                            ? StoreColors.terracotta.withAlpha(90)
                            : StoreColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mat.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: StoreColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (mat.category.isNotEmpty)
                                        Text(
                                          mat.category,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: StoreColors.inkMuted,
                                          ),
                                        ),
                                      StatusBadge(
                                        label: statusLabel,
                                        color: accent,
                                        background: bg,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  mat.hasPackUnit
                                      ? mat.formatStock(mat.effectiveQty)
                                      : formatQty(mat.effectiveQty),
                                  style: AppTextStyles.money.copyWith(
                                    fontSize: mat.hasPackUnit ? 14.5 : 22,
                                    color: accent,
                                  ),
                                ),
                                Text(
                                  mat.hasPackUnit
                                      ? '(${formatQty(mat.effectiveQty)} ${mat.unit} · 1 ${mat.packUnit}=${formatQty(mat.unitsPerPack)})'
                                      : '${mat.unit} ${s.storeLeftSuffix}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: StoreColors.inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (mat.hasVariants) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: mat.variants.map((v) {
                              final vAccent = v.isFinished
                                  ? StoreColors.terracotta
                                  : v.isLowStock
                                      ? StoreColors.ochre
                                      : StoreColors.teal;
                              final vBg = v.isFinished
                                  ? StoreColors.terracottaSoft
                                  : v.isLowStock
                                      ? StoreColors.ochreSoft
                                      : StoreColors.tealSoft;
                              return InkWell(
                                onTap: () => showStoreVoucherSheet(
                                  context,
                                  initialType: v.isFinished
                                      ? StoreMovementType.stockIn
                                      : StoreMovementType.stockOut,
                                  preselectedMaterialId: mat.id,
                                  preselectedVariantId: v.id,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: vBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: vAccent.withAlpha(65),
                                    ),
                                  ),
                                  child: Text(
                                    '${v.label}: ${formatQty(v.currentQty)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: vAccent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => showStoreVoucherSheet(
                                  context,
                                  initialType: StoreMovementType.stockIn,
                                  preselectedMaterialId: mat.id,
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(
                                  Icons.south_west_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  s.storeRestock,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: mat.isFinished
                                    ? null
                                    : () => showStoreVoucherSheet(
                                          context,
                                          initialType:
                                              StoreMovementType.stockOut,
                                          preselectedMaterialId: mat.id,
                                        ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: StoreColors.ochre,
                                  minimumSize: const Size(0, 36),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(
                                  Icons.north_east_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  s.storeTakeOut,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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
