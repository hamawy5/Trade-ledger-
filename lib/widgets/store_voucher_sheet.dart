import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import 'store_material_sheet.dart';

Future<void> showStoreVoucherSheet(
  BuildContext context, {
  required StoreMovementType initialType,
  String? preselectedMaterialId,
  String? preselectedVariantId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Theme(
      data: StoreTheme.light(),
      child: _StoreVoucherSheet(
        initialType: initialType,
        preselectedMaterialId: preselectedMaterialId,
        preselectedVariantId: preselectedVariantId,
      ),
    ),
  );
}

class _VoucherLineDraft {
  _VoucherLineDraft({
    this.materialId,
    this.variantId,
    this.selectedUnit,
    String qtyText = '',
  })  : qtyCtrl = TextEditingController(text: qtyText),
        customFactorCtrl = TextEditingController();

  String? materialId;
  String? variantId;
  String? selectedUnit;
  bool overridePackSize = false;
  final TextEditingController qtyCtrl;
  final TextEditingController customFactorCtrl;

  void dispose() {
    qtyCtrl.dispose();
    customFactorCtrl.dispose();
  }
}

class _StoreVoucherSheet extends StatefulWidget {
  const _StoreVoucherSheet({
    required this.initialType,
    this.preselectedMaterialId,
    this.preselectedVariantId,
  });

  final StoreMovementType initialType;
  final String? preselectedMaterialId;
  final String? preselectedVariantId;

  @override
  State<_StoreVoucherSheet> createState() => _StoreVoucherSheetState();
}

class _StoreVoucherSheetState extends State<_StoreVoucherSheet> {
  late StoreMovementType _type;
  late final TextEditingController _partyCtrl;
  late final TextEditingController _noteCtrl;
  final List<_VoucherLineDraft> _lines = [];
  bool _saving = false;
  bool _partyTouched = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    _partyCtrl = TextEditingController(
      text: _type == StoreMovementType.stockOut ? s.storeDefaultToShop : '',
    );
    _noteCtrl = TextEditingController();

    final materials = controller.storeMaterials;
    final defaultMat = widget.preselectedMaterialId != null
        ? controller.materialById(widget.preselectedMaterialId)
        : (materials.isNotEmpty ? materials.first : null);
    _lines.add(_createLineForMaterial(
      defaultMat,
      variantId: widget.preselectedVariantId,
    ));
  }

  _VoucherLineDraft _createLineForMaterial(
    StoreMaterial? mat, {
    String? variantId,
  }) {
    final defaultUnit = mat == null
        ? null
        : (_type == StoreMovementType.stockIn && mat.hasPackUnit
            ? mat.packUnit
            : mat.availableUnits.last.unit);
    final defaultVarId = mat != null && mat.hasVariants
        ? (variantId != null && mat.variantById(variantId) != null
            ? variantId
            : mat.variants.first.id)
        : null;
    return _VoucherLineDraft(
      materialId: mat?.id,
      variantId: defaultVarId,
      selectedUnit: defaultUnit,
    );
  }

  @override
  void dispose() {
    _partyCtrl.dispose();
    _noteCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _switchType(StoreMovementType next) {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    setState(() {
      _type = next;
      if (!_partyTouched) {
        _partyCtrl.text =
            next == StoreMovementType.stockOut ? s.storeDefaultToShop : '';
      }
      // Smart default unit on direction switch: outer pack for IN, smallest for OUT
      for (final line in _lines) {
        final mat = controller.materialById(line.materialId);
        if (mat == null) continue;
        line.selectedUnit = next == StoreMovementType.stockIn && mat.hasPackUnit
            ? mat.packUnit
            : mat.unit;
        line.overridePackSize = false;
        line.customFactorCtrl.clear();
      }
    });
  }

  void _addLine() {
    final materials = context.read<LedgerController>().storeMaterials;
    final used = _lines.map((l) => l.materialId).toSet();
    StoreMaterial? nextMat;
    for (final m in materials) {
      if (!used.contains(m.id) || m.hasVariants) {
        nextMat = m;
        break;
      }
    }
    nextMat ??= materials.isNotEmpty ? materials.first : null;
    setState(() {
      _lines.add(_createLineForMaterial(nextMat));
    });
  }

  Future<void> _pickContactLabel() async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final list = _type == StoreMovementType.stockIn
        ? [...controller.importers, ...controller.customers]
        : [...controller.customers, ...controller.importers];
    if (list.isEmpty) return;

    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Theme(
        data: StoreTheme.light(),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Text(
              s.storePickContact,
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (_type == StoreMovementType.stockOut)
              ListTile(
                leading: const Icon(
                  Icons.storefront_outlined,
                  color: StoreColors.teal,
                ),
                title: Text(s.storeDefaultToShop),
                onTap: () => Navigator.of(ctx).pop(s.storeDefaultToShop),
              ),
            ...list.map(
              (c) => ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: Text(c.name),
                subtitle: c.phone.isNotEmpty ? Text(c.phone) : null,
                onTap: () => Navigator.of(ctx).pop(c.name),
              ),
            ),
          ],
        ),
      ),
    );

    if (picked != null) {
      setState(() {
        _partyTouched = true;
        _partyCtrl.text = picked;
      });
    }
  }

  Future<void> _submit() async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    final parsedLines = <({
      String materialId,
      String? variantId,
      double qty,
      String? unit,
      double? factorOverride,
    })>[];
    for (final line in _lines) {
      if (line.materialId == null) continue;
      final mat = controller.materialById(line.materialId);
      if (mat == null) continue;
      final qty =
          double.tryParse(line.qtyCtrl.text.replaceAll(',', '').trim()) ?? 0;
      if (qty.abs() > 0.0001) {
        final resolvedUnit = mat.resolveUnitName(line.selectedUnit);
        final canOverride = mat.availableUnits.length > 1 &&
            resolvedUnit.toLowerCase() != mat.unit.toLowerCase();
        final customFactor = double.tryParse(
          line.customFactorCtrl.text.replaceAll(',', '').trim(),
        );
        final factorOverride = (canOverride &&
                line.overridePackSize &&
                customFactor != null &&
                customFactor > 0)
            ? customFactor
            : null;
        parsedLines.add((
          materialId: line.materialId!,
          variantId: line.variantId,
          qty: qty,
          unit: line.selectedUnit,
          factorOverride: factorOverride,
        ));
      }
    }

    if (parsedLines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StoreColors.terracotta,
          content: Text(s.storeAddOneLineError),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final rawParty = _partyCtrl.text.trim();
    final canonicalParty =
        (rawParty == 'To Shop' || rawParty == 'ወደ ሱቅ') ? 'To Shop' : rawParty;
    final res = await controller.createStoreVoucher(
      type: _type,
      lines: parsedLines,
      partyLabel: canonicalParty,
      note: _noteCtrl.text.trim(),
    );

    if (!mounted) return;
    if (res.error != null) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StoreColors.terracotta,
          content: Text(res.error!),
        ),
      );
      return;
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.storeSavedVoucher(res.voucher!.voucherNo))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final materials = controller.storeMaterials;
    final inset = MediaQuery.of(context).viewInsets.bottom;

    final accent = _type == StoreMovementType.stockIn
        ? StoreColors.teal
        : _type == StoreMovementType.stockOut
            ? StoreColors.ochre
            : StoreColors.inkSecondary;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.storeMovementTypeLabel(_type.name),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final created = await showStoreMaterialSheet(context);
                  if (created != null && mounted) {
                    setState(() {
                      if (_lines.length == 1 &&
                          _lines.first.materialId == null) {
                        _lines[0] = _createLineForMaterial(created);
                      } else {
                        _lines.add(_createLineForMaterial(created));
                      }
                    });
                  }
                },
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.add_box_outlined, size: 17),
                label: Text(s.storeNewMaterial),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<StoreMovementType>(
            segments: [
              ButtonSegment(
                value: StoreMovementType.stockIn,
                icon: const Icon(Icons.south_west_rounded, size: 16),
                label: Text(s.storeActionIn),
              ),
              ButtonSegment(
                value: StoreMovementType.stockOut,
                icon: const Icon(Icons.north_east_rounded, size: 16),
                label: Text(s.storeActionOut),
              ),
              ButtonSegment(
                value: StoreMovementType.adjustment,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(s.storeFilterAdjusted),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (v) => _switchType(v.first),
          ),
          const SizedBox(height: 14),
          // Optional From / To label (defaults to "To Shop" on OUT, empty on IN)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _partyCtrl,
                  onChanged: (_) => _partyTouched = true,
                  decoration: InputDecoration(
                    labelText: _type == StoreMovementType.stockOut
                        ? s.storeFieldToOptional
                        : s.storeFieldFromOptional,
                    hintText: _type == StoreMovementType.stockOut
                        ? s.storeDefaultToShop
                        : s.storeFieldFromHint,
                    prefixIcon: Icon(
                      _type == StoreMovementType.stockOut
                          ? Icons.storefront_outlined
                          : Icons.local_shipping_outlined,
                      size: 19,
                    ),
                    suffixIcon: _partyCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 17),
                            onPressed: () => setState(() {
                              _partyTouched = true;
                              _partyCtrl.clear();
                            }),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: IconButton.outlined(
                  tooltip: s.storePickContact,
                  onPressed: _pickContactLabel,
                  icon: const Icon(Icons.people_outline_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (materials.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: StoreColors.ochreSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: StoreColors.ochre.withAlpha(80)),
              ),
              child: Column(
                children: [
                  Text(
                    s.storeNoMaterials,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: StoreColors.ochre,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      final created = await showStoreMaterialSheet(context);
                      if (created != null && mounted) {
                        setState(() {
                          if (_lines.isEmpty) {
                            _lines.add(_createLineForMaterial(created));
                          } else {
                            _lines[0] = _createLineForMaterial(created);
                          }
                        });
                      }
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(s.storeNewMaterial),
                  ),
                ],
              ),
            )
          else ...[
            if (_type == StoreMovementType.adjustment)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  s.storeAdjustmentQtyHint,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StoreColors.inkMuted,
                  ),
                ),
              ),
            ...List.generate(_lines.length, (i) {
              final line = _lines[i];
              final mat = controller.materialById(line.materialId);
              final selectedVariant = (mat != null && mat.hasVariants)
                  ? (mat.variantById(line.variantId) ?? mat.variants.first)
                  : null;
              final unitOptions = mat?.availableUnitsFor(
                    variant: selectedVariant,
                  ) ??
                  const <StoreUnitOption>[];
              final resolvedUnit = mat != null
                  ? mat.resolveUnitName(line.selectedUnit)
                  : '';
              final defaultFactor = mat?.factorForUnit(
                    resolvedUnit,
                    variant: selectedVariant,
                  ) ??
                  1.0;
              final canOverridePack = mat != null &&
                  unitOptions.length > 1 &&
                  resolvedUnit.toLowerCase() != mat.unit.toLowerCase();
              final customFactor = double.tryParse(
                line.customFactorCtrl.text.replaceAll(',', '').trim(),
              );
              final isOverrideActive = canOverridePack && line.overridePackSize;
              final hasValidCustomFactor =
                  isOverrideActive && customFactor != null && customFactor > 0;
              final effectiveFactor =
                  hasValidCustomFactor ? customFactor : defaultFactor;

              final rawQty = double.tryParse(
                    line.qtyCtrl.text.replaceAll(',', '').trim(),
                  ) ??
                  0;
              final baseDelta = (_type == StoreMovementType.stockIn
                      ? rawQty.abs()
                      : _type == StoreMovementType.stockOut
                          ? -rawQty.abs()
                          : rawQty) *
                  effectiveFactor;

              final currentBaseQty = mat?.qtyFor(variantId: selectedVariant?.id);
              final afterQty =
                  currentBaseQty != null ? currentBaseQty + baseDelta : null;
              final overStock = _type == StoreMovementType.stockOut &&
                  afterQty != null &&
                  afterQty < -0.001;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: StoreColors.canvas,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: overStock
                        ? StoreColors.terracotta.withAlpha(140)
                        : StoreColors.border,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Material picker (no misleading combined sum on multi-variant items!)
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String?>(
                            initialValue: materials.any(
                              (m) => m.id == line.materialId,
                            )
                                ? line.materialId
                                : null,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: s.storeSelectMaterial,
                              isDense: true,
                              prefixIcon: const Icon(
                                Icons.inventory_2_outlined,
                                size: 18,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            items: materials
                                .map(
                                  (m) => DropdownMenuItem<String?>(
                                    value: m.id,
                                    child: Text(
                                      m.hasVariants
                                          ? '${m.name} · ${s.storeVariantCount(m.variants.length)}'
                                          : '${m.name} (${m.formatStock(m.effectiveQty)})',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              final nextMat = controller.materialById(v);
                              setState(() {
                                line.materialId = v;
                                line.variantId =
                                    nextMat != null && nextMat.hasVariants
                                        ? nextMat.variants.first.id
                                        : null;
                                line.selectedUnit = nextMat == null
                                    ? null
                                    : (_type == StoreMovementType.stockIn &&
                                            nextMat.hasPackUnit
                                        ? nextMat.packUnit
                                        : nextMat.unit);
                                line.overridePackSize = false;
                                line.customFactorCtrl.clear();
                              });
                            },
                          ),
                        ),
                        if (_lines.length > 1) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            color: StoreColors.terracotta,
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () {
                              setState(() {
                                final removed = _lines.removeAt(i);
                                removed.dispose();
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                    // Polished Variant / Size Dropdown Selector
                    if (mat != null && mat.hasVariants) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        key: ValueKey('var_${i}_${mat.id}_${line.variantId}'),
                        initialValue: mat.variants.any(
                          (v) => v.id == line.variantId,
                        )
                            ? line.variantId
                            : mat.variants.first.id,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.storeSelectVariant,
                          isDense: true,
                          prefixIcon: const Icon(
                            Icons.style_outlined,
                            size: 18,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        items: mat.variants.map((v) {
                          final dotColor = v.isFinished
                              ? StoreColors.terracotta
                              : v.isLowStock
                                  ? StoreColors.ochre
                                  : StoreColors.teal;
                          return DropdownMenuItem<String?>(
                            value: v.id,
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: dotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    v.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: StoreColors.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  mat.formatStock(v.currentQty, variant: v),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: dotColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (v) => setState(() {
                          line.variantId = v;
                          line.overridePackSize = false;
                          line.customFactorCtrl.clear();
                        }),
                      ),
                    ],
                    const SizedBox(height: 10),
                    // Qty + Expandable Unit Dropdown (strictly only this material's configured units!)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: line.qtyCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: true,
                              signed: _type == StoreMovementType.adjustment,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            decoration: InputDecoration(
                              labelText: s.storeQtyLabel,
                              suffixText:
                                  unitOptions.length <= 1 ? resolvedUnit : null,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        if (unitOptions.length > 1) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'unit_${i}_${mat?.id}_${selectedVariant?.id}_$resolvedUnit',
                              ),
                              initialValue: resolvedUnit,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: s.storeUnitLabel,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              items: unitOptions
                                  .map(
                                    (opt) => DropdownMenuItem<String>(
                                      value: opt.unit,
                                      child: Text(
                                        opt.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) => setState(() {
                                line.selectedUnit = val;
                                line.overridePackSize = false;
                                line.customFactorCtrl.clear();
                              }),
                            ),
                          ),
                        ],
                      ],
                    ),
                    // Per-batch pack-size override (e.g. 500 vs 350 pcs/carton)
                    if (canOverridePack) ...[
                      const SizedBox(height: 8),
                      if (!isOverrideActive)
                        Material(
                          color: StoreColors.ochreSoft.withAlpha(135),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() {
                              line.overridePackSize = true;
                              if (line.customFactorCtrl.text.trim().isEmpty) {
                                line.customFactorCtrl.text =
                                    formatQty(defaultFactor);
                              }
                            }),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: StoreColors.ochre.withAlpha(135),
                                  width: 1.1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: StoreColors.ochre.withAlpha(36),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.tune_rounded,
                                      size: 16,
                                      color: StoreColors.ochre,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.storePackOverrideToggle,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: StoreColors.ink,
                                          ),
                                        ),
                                        Text(
                                          '1 $resolvedUnit = ${formatQty(defaultFactor)} ${mat.unit}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: StoreColors.ochre,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: StoreColors.ochre.withAlpha(110),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          s.edit,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: StoreColors.ochre,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(
                                          Icons.edit_outlined,
                                          size: 13,
                                          color: StoreColors.ochre,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                          decoration: BoxDecoration(
                            color: StoreColors.ochreSoft.withAlpha(150),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: StoreColors.ochre.withAlpha(90),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: line.customFactorCtrl,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: StoreColors.ink,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    labelText: s.storePackSizeThisVoucher(
                                      mat.unit,
                                      resolvedUnit,
                                    ),
                                    hintText: formatQty(defaultFactor),
                                    suffixText: mat.unit,
                                    isDense: true,
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: StoreColors.ochre,
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () => setState(() {
                                  line.overridePackSize = false;
                                  line.customFactorCtrl.clear();
                                }),
                                child: Text(s.storeResetDefault),
                              ),
                            ],
                          ),
                        ),
                    ],
                    // Live Remaining Stock Preview Banner
                    if (mat != null &&
                        currentBaseQty != null &&
                        afterQty != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: overStock
                              ? StoreColors.terracottaSoft
                              : StoreColors.tealSoft.withAlpha(180),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              overStock
                                  ? Icons.warning_amber_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 15,
                              color: overStock
                                  ? StoreColors.terracotta
                                  : StoreColors.teal,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${mat.formatStock(currentBaseQty, variant: selectedVariant)}  →  ${mat.formatStock(afterQty, variant: selectedVariant)}'
                                    '${mat.hasMultiUnit && rawQty.abs() > 0.001 ? "  (= ${formatQty(afterQty)} ${mat.unit})" : ""}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: overStock
                                          ? StoreColors.terracotta
                                          : StoreColors.tealDark,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (hasValidCustomFactor &&
                                      rawQty.abs() > 0.001)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        '${baseDelta >= 0 ? '+' : '−'}${formatQty(rawQty.abs())} $resolvedUnit'
                                        ' = ${baseDelta >= 0 ? '+' : '−'}${formatQty(baseDelta.abs())} ${mat.unit}'
                                        ' (1 $resolvedUnit = ${formatQty(customFactor)} ${mat.unit})',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: overStock
                                              ? StoreColors.terracotta
                                              : StoreColors.ochre,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addLine,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(s.storeAddItemLine),
              ),
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: s.fieldNote,
              hintText: s.storeVoucherNoteHint,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving || materials.isEmpty ? null : _submit,
              style: FilledButton.styleFrom(backgroundColor: accent),
              icon: const Icon(Icons.check_rounded),
              label: Text(s.save),
            ),
          ),
        ],
      ),
    );
  }
}
