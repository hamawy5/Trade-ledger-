import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/store_material_sheet.dart';
import '../widgets/store_voucher_detail_sheet.dart';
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
                    onTap: () => showStoreVoucherDetailSheet(context, v),
                    leading: Icon(
                      positive
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      color: positive ? StoreColors.teal : StoreColors.ochre,
                      size: 19,
                    ),
                    title: Text(
                      '${v.voucherNo}${item.variantLabel.isNotEmpty ? " · ${item.variantLabel}" : ""}'
                      '${v.partyLabel.isNotEmpty ? " · ${s.displayStorePartyLabel(v.partyLabel)}" : ""}',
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
            ...filtered.map(
              (mat) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MaterialCard(
                  material: mat,
                  onTapHeader: () => _openMaterialHistory(mat),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MaterialCard extends StatefulWidget {
  const _MaterialCard({
    required this.material,
    required this.onTapHeader,
  });

  final StoreMaterial material;
  final VoidCallback onTapHeader;

  @override
  State<_MaterialCard> createState() => _MaterialCardState();
}

class _MaterialCardState extends State<_MaterialCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;
    final mat = widget.material;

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

    final convLine = mat.formatConversionLine(mat.effectiveQty);

    return Container(
      decoration: BoxDecoration(
        color: StoreColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expanded
              ? StoreColors.teal.withAlpha(115)
              : mat.isFinished
                  ? StoreColors.terracotta.withAlpha(90)
                  : StoreColors.border,
          width: _expanded ? 1.3 : 1,
        ),
        boxShadow: _expanded
            ? [
                BoxShadow(
                  color: StoreColors.teal.withAlpha(18),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main card header (tapping opens material history / edit / delete)
          InkWell(
            onTap: widget.onTapHeader,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mat.name,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: StoreColors.ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        if (mat.hasVariants)
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (mat.category.isNotEmpty)
                                Text(
                                  mat.category,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: StoreColors.inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (mat.inStockVariantCount > 0)
                                StatusBadge(
                                  label: s.storeInStockCount(
                                    mat.inStockVariantCount,
                                  ),
                                  color: StoreColors.teal,
                                  background: StoreColors.tealSoft,
                                ),
                              if (mat.lowVariantCount > 0)
                                StatusBadge(
                                  label: s.storeLowCount(mat.lowVariantCount),
                                  color: StoreColors.ochre,
                                  background: StoreColors.ochreSoft,
                                ),
                              if (mat.finishedVariantCount > 0)
                                StatusBadge(
                                  label: s.storeOutCount(
                                    mat.finishedVariantCount,
                                  ),
                                  color: StoreColors.terracotta,
                                  background: StoreColors.terracottaSoft,
                                ),
                            ],
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (mat.category.isNotEmpty)
                                Text(
                                  mat.category,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: StoreColors.inkMuted,
                                    fontWeight: FontWeight.w600,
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
                  const SizedBox(width: 10),
                  // Top-right area: NO summed total for multi-variant items!
                  if (mat.hasVariants)
                    InkWell(
                      onTap: () => setState(() => _expanded = !_expanded),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _expanded
                              ? StoreColors.teal
                              : StoreColors.tealSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: StoreColors.teal.withAlpha(
                              _expanded ? 220 : 75,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.storeVariantCount(mat.variants.length),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _expanded
                                    ? Colors.white
                                    : StoreColors.tealDark,
                              ),
                            ),
                            const SizedBox(width: 4),
                            AnimatedRotation(
                              turns: _expanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: _expanded
                                    ? Colors.white
                                    : StoreColors.teal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          mat.hasMultiUnit
                              ? mat.formatStock(mat.effectiveQty)
                              : formatQty(mat.effectiveQty),
                          style: AppTextStyles.money.copyWith(
                            fontSize: mat.hasMultiUnit ? 15 : 22,
                            color: accent,
                          ),
                        ),
                        Text(
                          convLine.isNotEmpty
                              ? convLine
                              : '${mat.unit} ${s.storeLeftSuffix}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: StoreColors.inkMuted,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          // Futuristic animated downward-expanding Variants drawer
          if (mat.hasVariants) ...[
            if (!_expanded)
              InkWell(
                onTap: () => setState(() => _expanded = true),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 16,
                        color: StoreColors.teal,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${s.storeShowVariants}'
                        '${mat.hasMultiUnit ? " · ${mat.conversionFormula}" : ""}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: StoreColors.teal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: StoreColors.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: StoreColors.teal.withAlpha(55)),
                ),
                child: Column(
                  children: [
                      if (mat.hasMultiUnit && !mat.hasCustomVariantPackSizes)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.layers_outlined,
                                size: 14,
                                color: StoreColors.teal,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  mat.conversionFormula,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: StoreColors.tealDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    for (var idx = 0; idx < mat.variants.length; idx++) ...[
                      if (idx > 0)
                        const Divider(height: 10, color: StoreColors.border),
                      _VariantRow(material: mat, variant: mat.variants[idx]),
                    ],
                  ],
                ),
              ),
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 260),
              sizeCurve: Curves.easeOutCubic,
            ),
          ],
          // Action Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Row(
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
                    icon: const Icon(Icons.south_west_rounded, size: 16),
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
                              initialType: StoreMovementType.stockOut,
                              preselectedMaterialId: mat.id,
                            ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: StoreColors.ochre,
                      minimumSize: const Size(0, 36),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.north_east_rounded, size: 16),
                    label: Text(
                      s.storeTakeOut,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VariantRow extends StatelessWidget {
  const _VariantRow({
    required this.material,
    required this.variant,
  });

  final StoreMaterial material;
  final StoreVariant variant;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;
    final vAccent = variant.isFinished
        ? StoreColors.terracotta
        : variant.isLowStock
            ? StoreColors.ochre
            : StoreColors.teal;
    final vBg = variant.isFinished
        ? StoreColors.terracottaSoft
        : variant.isLowStock
            ? StoreColors.ochreSoft
            : StoreColors.tealSoft;
    final vLabel = variant.isFinished
        ? s.storeFinished
        : variant.isLowStock
            ? s.storeLowStock
            : s.storeInStock;
    final convLine =
        material.formatConversionLine(variant.currentQty, variant: variant);
    final showCustomFormula =
        material.hasCustomVariantPackSizes && material.hasMultiUnit;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: StoreColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: vAccent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  variant.label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: StoreColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(label: vLabel, color: vAccent, background: vBg),
                    if (showCustomFormula)
                      Text(
                        material.conversionFormulaFor(variant: variant),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: StoreColors.inkMuted,
                        ),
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
                material.formatStock(variant.currentQty, variant: variant),
                style: AppTextStyles.money.copyWith(
                  fontSize: 13.5,
                  color: vAccent,
                ),
              ),
              if (convLine.isNotEmpty)
                Text(
                  convLine,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: StoreColors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: s.storeRestock,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
            color: StoreColors.teal,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
            onPressed: () => showStoreVoucherSheet(
              context,
              initialType: StoreMovementType.stockIn,
              preselectedMaterialId: material.id,
              preselectedVariantId: variant.id,
            ),
          ),
          const SizedBox(width: 2),
          IconButton(
            tooltip: s.storeTakeOut,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
            color: StoreColors.ochre,
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
            onPressed: variant.isFinished
                ? null
                : () => showStoreVoucherSheet(
                      context,
                      initialType: StoreMovementType.stockOut,
                      preselectedMaterialId: material.id,
                      preselectedVariantId: variant.id,
                    ),
          ),
        ],
      ),
    );
  }
}
