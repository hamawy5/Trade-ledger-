import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';

Future<StoreMaterial?> showStoreMaterialSheet(
  BuildContext context, {
  StoreMaterial? existing,
}) {
  return showModalBottomSheet<StoreMaterial>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Theme(
      data: StoreTheme.light(),
      child: _StoreMaterialSheet(existing: existing),
    ),
  );
}

class _VariantDraft {
  _VariantDraft({
    required this.id,
    String label = '',
    String qty = '',
    String threshold = '5',
    this.qtyUnit,
    this.thresholdUnit,
    this.useCustomPackSize = false,
    String packSize = '',
  })  : labelCtrl = TextEditingController(text: label),
        qtyCtrl = TextEditingController(text: qty),
        thresholdCtrl = TextEditingController(text: threshold),
        packSizeCtrl = TextEditingController(text: packSize);

  final String id;
  final TextEditingController labelCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController thresholdCtrl;
  final TextEditingController packSizeCtrl;
  String? qtyUnit;
  String? thresholdUnit;
  bool useCustomPackSize;

  double? get parsedCustomPack {
    final val = double.tryParse(packSizeCtrl.text.replaceAll(',', '').trim());
    return (val != null && val > 1) ? val : null;
  }

  void dispose() {
    labelCtrl.dispose();
    qtyCtrl.dispose();
    thresholdCtrl.dispose();
    packSizeCtrl.dispose();
  }
}

class _StoreMaterialSheet extends StatefulWidget {
  const _StoreMaterialSheet({this.existing});

  final StoreMaterial? existing;

  @override
  State<_StoreMaterialSheet> createState() => _StoreMaterialSheetState();
}

class _StoreMaterialSheetState extends State<_StoreMaterialSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _baseUnitCtrl;
  late final TextEditingController _packUnitCtrl;
  late final TextEditingController _midUnitCtrl;
  late final TextEditingController _midsPerPackCtrl;
  late final TextEditingController _unitsPerInnerCtrl;
  late final TextEditingController _openingQtyCtrl;
  late final TextEditingController _thresholdCtrl;
  late final TextEditingController _noteCtrl;

  final List<_VariantDraft> _variants = [];
  bool _multiUnitMode = false;
  bool _hasMidLevel = false;
  bool _useVariants = false;
  bool _saving = false;
  String? _openingUnit;
  String? _thresholdUnit;
  String? _inlineError;

  static const _singleUnits = [
    'pcs',
    'bag',
    'bar',
    'roll',
    'kg',
    'g',
    'm',
    'gallon',
    'box',
    'carton',
  ];
  static const _outerUnits = ['carton', 'bag', 'box', 'bundle', 'sack', 'drum'];
  static const _middleUnits = ['packet', 'pack', 'inner box', 'dozen', 'tray'];
  static const _baseUnits = ['pcs', 'kg', 'g', 'm', 'L', 'sheet', 'bar', 'roll'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _categoryCtrl = TextEditingController(text: e?.category ?? '');

    final hadMulti = e?.hasMultiUnit ?? false;
    final hadSameUnitMistake = e != null &&
        e.packUnit.trim().isNotEmpty &&
        e.packUnit.trim().toLowerCase() == e.unit.trim().toLowerCase() &&
        e.unitsPerPack > 1;

    _multiUnitMode = hadMulti || hadSameUnitMistake;
    _hasMidLevel = e?.hasMidUnit ?? false;

    _baseUnitCtrl = TextEditingController(
      text: hadSameUnitMistake ? 'pcs' : (e?.unit ?? 'pcs'),
    );
    _packUnitCtrl = TextEditingController(
      text: e != null && e.packUnit.trim().isNotEmpty ? e.packUnit : 'carton',
    );
    _midUnitCtrl = TextEditingController(
      text: e != null && e.midUnit.trim().isNotEmpty ? e.midUnit : 'packet',
    );

    if (e != null && e.hasPackUnit && e.hasMidUnit) {
      _midsPerPackCtrl = TextEditingController(text: formatQty(e.midsPerPack));
      _unitsPerInnerCtrl = TextEditingController(text: formatQty(e.unitsPerMid));
    } else if (e != null && (e.hasPackUnit || hadSameUnitMistake)) {
      _midsPerPackCtrl = TextEditingController(text: '4');
      _unitsPerInnerCtrl =
          TextEditingController(text: formatQty(e.unitsPerPack));
    } else {
      _midsPerPackCtrl = TextEditingController(text: '4');
      _unitsPerInnerCtrl = TextEditingController(text: '');
    }

    if (e != null) {
      final qtyBest = e.bestDisplayUnit(e.currentQty);
      _openingQtyCtrl = TextEditingController(text: formatQty(qtyBest.qty));
      _openingUnit = qtyBest.unit;

      final alertBest = e.bestDisplayUnit(e.lowStockThreshold);
      _thresholdCtrl = TextEditingController(text: formatQty(alertBest.qty));
      _thresholdUnit = alertBest.unit;
    } else {
      _openingQtyCtrl = TextEditingController(text: '');
      _thresholdCtrl = TextEditingController(text: '5');
      _openingUnit = _multiUnitMode ? _packUnitCtrl.text : _baseUnitCtrl.text;
      _thresholdUnit = _baseUnitCtrl.text;
    }
    _noteCtrl = TextEditingController(text: e?.notes ?? '');

    if (e != null && e.variants.isNotEmpty) {
      _useVariants = true;
      for (final v in e.variants) {
        final vQtyBest = e.bestDisplayUnit(v.currentQty, variant: v);
        final vAlertBest = e.bestDisplayUnit(v.lowStockThreshold, variant: v);
        _variants.add(_VariantDraft(
          id: v.id,
          label: v.label,
          qty: formatQty(vQtyBest.qty),
          threshold: formatQty(vAlertBest.qty),
          qtyUnit: vQtyBest.unit,
          thresholdUnit: vAlertBest.unit,
          useCustomPackSize: v.hasCustomPackSize,
          packSize: v.hasCustomPackSize ? formatQty(v.unitsPerPack!) : '',
        ));
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _baseUnitCtrl.dispose();
    _packUnitCtrl.dispose();
    _midUnitCtrl.dispose();
    _midsPerPackCtrl.dispose();
    _unitsPerInnerCtrl.dispose();
    _openingQtyCtrl.dispose();
    _thresholdCtrl.dispose();
    _noteCtrl.dispose();
    for (final v in _variants) {
      v.dispose();
    }
    super.dispose();
  }

  String get _cleanBase =>
      _baseUnitCtrl.text.trim().isEmpty ? 'pcs' : _baseUnitCtrl.text.trim();
  String get _cleanOuter => _packUnitCtrl.text.trim().isEmpty
      ? 'carton'
      : _packUnitCtrl.text.trim();
  String get _cleanMid =>
      _midUnitCtrl.text.trim().isEmpty ? 'packet' : _midUnitCtrl.text.trim();

  double get _parsedMidsPerPack =>
      double.tryParse(_midsPerPackCtrl.text.replaceAll(',', '').trim()) ?? 0;
  double get _parsedUnitsPerInner =>
      double.tryParse(_unitsPerInnerCtrl.text.replaceAll(',', '').trim()) ?? 0;

  double get _computedUnitsPerPack {
    if (!_multiUnitMode) return 1;
    if (_hasMidLevel) return _parsedMidsPerPack * _parsedUnitsPerInner;
    return _parsedUnitsPerInner;
  }

  double _factorForDraftUnit(String? u, {_VariantDraft? variant}) {
    if (!_multiUnitMode || u == null) return 1;
    final norm = u.trim().toLowerCase();
    final variantPack = (variant != null && variant.useCustomPackSize)
        ? variant.parsedCustomPack
        : null;
    final effPack = variantPack ?? _computedUnitsPerPack;
    if (norm == _cleanOuter.toLowerCase() && effPack > 1) {
      return effPack;
    }
    if (_hasMidLevel &&
        norm == _cleanMid.toLowerCase() &&
        _parsedUnitsPerInner > 1) {
      return _parsedUnitsPerInner;
    }
    return 1;
  }

  List<String> get _draftUnitChoices {
    if (!_multiUnitMode) return [_cleanBase];
    final choices = <String>[];
    final seen = <String>{};
    for (final u in [
      _cleanOuter,
      if (_hasMidLevel) _cleanMid,
      _cleanBase,
    ]) {
      if (u.isNotEmpty && seen.add(u.toLowerCase())) {
        choices.add(u);
      }
    }
    return choices;
  }

  void _addVariantRow() {
    setState(() {
      final base = _cleanBase;
      _variants.add(_VariantDraft(
        id: 'var_${DateTime.now().microsecondsSinceEpoch}_${_variants.length}',
        qtyUnit: _multiUnitMode ? _cleanOuter : base,
        thresholdUnit: _multiUnitMode ? _cleanOuter : base,
      ));
    });
  }

  Future<void> _submit() async {
    setState(() => _inlineError = null);
    if (!_formKey.currentState!.validate()) return;

    final controller = context.read<LedgerController>();
    final s = controller.strings;

    if (_multiUnitMode) {
      final base = _cleanBase.toLowerCase();
      final outer = _cleanOuter.toLowerCase();
      final mid = _cleanMid.toLowerCase();
      if (base == outer || (_hasMidLevel && (mid == base || mid == outer))) {
        setState(() => _inlineError = s.storeUnitsMustDiffer);
        return;
      }
      if (_parsedUnitsPerInner <= 1 ||
          (_hasMidLevel && _parsedMidsPerPack <= 1)) {
        setState(() => _inlineError = s.storeEnterCountGreaterOne);
        return;
      }
    }

    final baseUnit = _cleanBase;
    final packUnit = _multiUnitMode ? _cleanOuter : '';
    final midUnit = _multiUnitMode && _hasMidLevel ? _cleanMid : '';
    final unitsPerMid =
        _multiUnitMode && _hasMidLevel ? _parsedUnitsPerInner : 1.0;
    final unitsPerPack = _multiUnitMode ? _computedUnitsPerPack : 1.0;

    final rawThreshold =
        double.tryParse(_thresholdCtrl.text.replaceAll(',', '').trim()) ?? 5;
    final thresholdInBase =
        rawThreshold * _factorForDraftUnit(_thresholdUnit ?? baseUnit);
    final openingRaw =
        double.tryParse(_openingQtyCtrl.text.replaceAll(',', '').trim()) ?? 0;
    final openingInBase =
        openingRaw * _factorForDraftUnit(_openingUnit ?? baseUnit);

    final parsedVariants = _useVariants
        ? _variants
            .where((v) => v.labelCtrl.text.trim().isNotEmpty)
            .map((v) {
              final rawQ = double.tryParse(
                    v.qtyCtrl.text.replaceAll(',', '').trim(),
                  ) ??
                  0;
              final qtyInBase = rawQ * _factorForDraftUnit(v.qtyUnit, variant: v);
              final parsedVarThresh = double.tryParse(
                v.thresholdCtrl.text.replaceAll(',', '').trim(),
              );
              final threshInBase = parsedVarThresh != null
                  ? parsedVarThresh *
                      _factorForDraftUnit(
                        v.thresholdUnit ?? baseUnit,
                        variant: v,
                      )
                  : thresholdInBase;
              return StoreVariant(
                id: v.id,
                label: v.labelCtrl.text.trim(),
                currentQty: qtyInBase,
                lowStockThreshold: threshInBase < 0 ? 0 : threshInBase,
                unitsPerPack:
                    (_multiUnitMode && v.useCustomPackSize) ? v.parsedCustomPack : null,
              );
            })
            .toList()
        : const <StoreVariant>[];

    setState(() => _saving = true);
    StoreMaterial saved;
    if (widget.existing == null) {
      saved = await controller.addStoreMaterial(
        name: _nameCtrl.text,
        category: _categoryCtrl.text,
        unit: baseUnit,
        midUnit: midUnit,
        unitsPerMid: unitsPerMid,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
        openingQty: openingInBase,
        lowStockThreshold: thresholdInBase < 0 ? 0 : thresholdInBase,
        variants: parsedVariants,
        notes: _noteCtrl.text,
      );
    } else {
      final totalFromVariants =
          parsedVariants.fold<double>(0, (sum, v) => sum + v.currentQty);
      saved = widget.existing!.copyWith(
        name: _nameCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        unit: baseUnit,
        midUnit: midUnit,
        unitsPerMid: unitsPerMid,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
        lowStockThreshold: thresholdInBase < 0 ? 0 : thresholdInBase,
        currentQty: parsedVariants.isNotEmpty
            ? totalFromVariants
            : widget.existing!.currentQty,
        variants: parsedVariants,
        notes: _noteCtrl.text.trim(),
      );
      await controller.updateStoreMaterial(saved);
    }

    if (!mounted) return;
    Navigator.of(context).pop(saved);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.storeSavedMaterial)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LedgerController>().strings;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final isNew = widget.existing == null;

    final choices = _draftUnitChoices;
    if (_openingUnit == null || !choices.contains(_openingUnit)) {
      _openingUnit = choices.first;
    }

    final previewText = _multiUnitMode
        ? (_hasMidLevel
            ? '1 $_cleanOuter = ${_parsedMidsPerPack > 0 ? formatQty(_parsedMidsPerPack) : "?"} $_cleanMid = ${_computedUnitsPerPack > 0 ? formatQty(_computedUnitsPerPack) : "?"} $_cleanBase'
            : '1 $_cleanOuter = ${_parsedUnitsPerInner > 0 ? formatQty(_parsedUnitsPerInner) : "?"} $_cleanBase')
        : '1 $_cleanBase';

    final unitConflict = _multiUnitMode &&
        (_cleanBase.toLowerCase() == _cleanOuter.toLowerCase() ||
            (_hasMidLevel &&
                (_cleanMid.toLowerCase() == _cleanBase.toLowerCase() ||
                    _cleanMid.toLowerCase() == _cleanOuter.toLowerCase())));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + inset),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isNew ? s.storeNewMaterial : s.storeEditMaterial,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: s.storeFieldName,
                hintText: 'e.g. Lead Roll, LG Back Light, Cement',
                prefixIcon: const Icon(Icons.inventory_2_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? s.requiredField : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _categoryCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: s.storeFieldCategory,
                hintText: 'Cement, Steel, IC, Lighting...',
                prefixIcon: const Icon(Icons.category_outlined),
              ),
            ),
            const SizedBox(height: 16),
            // Clear Mode Switch: Single Unit vs Pack Conversion
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.straighten_rounded, size: 16),
                    label: Text(
                      s.storeSingleUnitMode,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.layers_outlined, size: 16),
                    label: Text(
                      s.storePackConversionMode,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
                selected: {_multiUnitMode},
                onSelectionChanged: (v) {
                  setState(() {
                    _multiUnitMode = v.first;
                    _inlineError = null;
                    if (_multiUnitMode &&
                        _packUnitCtrl.text.trim().toLowerCase() ==
                            _baseUnitCtrl.text.trim().toLowerCase()) {
                      _baseUnitCtrl.text = 'pcs';
                    }
                    _openingUnit = _draftUnitChoices.first;
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: !_multiUnitMode
                  ? _buildSingleUnitCard(s)
                  : _buildMultiUnitBuilder(s, previewText, unitConflict),
            ),
            const SizedBox(height: 14),
            // Variants / Sizes Card (Redesigned stacked mini-cards)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: StoreColors.canvas,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _useVariants
                      ? StoreColors.teal.withAlpha(115)
                      : StoreColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _useVariants
                              ? StoreColors.tealSoft
                              : StoreColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: _useVariants
                              ? StoreColors.teal
                              : StoreColors.inkMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.storeVariantsSection,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: StoreColors.ink,
                              ),
                            ),
                            Text(
                              s.storeVariantsDesc,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: StoreColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _useVariants,
                        activeThumbColor: StoreColors.teal,
                        onChanged: (v) {
                          setState(() {
                            _useVariants = v;
                            if (v && _variants.isEmpty) {
                              _addVariantRow();
                            }
                          });
                        },
                      ),
                    ],
                  ),
                  if (_useVariants) ...[
                    const SizedBox(height: 12),
                    ...List.generate(_variants.length, (i) {
                      final v = _variants[i];
                      final vUnit = choices.contains(v.qtyUnit)
                          ? v.qtyUnit!
                          : _cleanBase;
                      final vRawQty = double.tryParse(
                            v.qtyCtrl.text.replaceAll(',', '').trim(),
                          ) ??
                          0;
                      final vBaseQty =
                          vRawQty * _factorForDraftUnit(vUnit, variant: v);
                      final parentDefaultFormula = _hasMidLevel
                          ? '1 $_cleanOuter = ${_parsedMidsPerPack > 0 ? formatQty(_parsedMidsPerPack) : "?"} $_cleanMid = ${_computedUnitsPerPack > 0 ? formatQty(_computedUnitsPerPack) : "?"} $_cleanBase'
                          : '1 $_cleanOuter = ${_computedUnitsPerPack > 0 ? formatQty(_computedUnitsPerPack) : "?"} $_cleanBase';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: StoreColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StoreColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StoreColors.tealSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '#${i + 1}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: StoreColors.teal,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (_variants.length > 1)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    color: StoreColors.terracotta,
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 19,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        final removed = _variants.removeAt(i);
                                        removed.dispose();
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: v.labelCtrl,
                              decoration: InputDecoration(
                                labelText: s.storeVariantNameLabel,
                                hintText: s.storeVariantLabelHint,
                                isDense: true,
                              ),
                            ),
                            if (_multiUnitMode) ...[
                              const SizedBox(height: 8),
                              if (!v.useCustomPackSize)
                                Material(
                                  color: StoreColors.ochreSoft.withAlpha(115),
                                  borderRadius: BorderRadius.circular(12),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => setState(() {
                                      v.useCustomPackSize = true;
                                      if (v.packSizeCtrl.text.trim().isEmpty &&
                                          _computedUnitsPerPack > 1) {
                                        v.packSizeCtrl.text =
                                            formatQty(_computedUnitsPerPack);
                                      }
                                    }),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: StoreColors.ochre.withAlpha(120),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: StoreColors.ochre
                                                  .withAlpha(32),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              Icons.inventory_2_outlined,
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
                                                  s.storeVariantCustomPack,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: StoreColors.ink,
                                                  ),
                                                ),
                                                Text(
                                                  s.storeVariantPackDefault(
                                                    parentDefaultFormula,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: StoreColors.ochre,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.edit_outlined,
                                            size: 17,
                                            color: StoreColors.ochre,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 8, 6, 8),
                                  decoration: BoxDecoration(
                                    color: StoreColors.ochreSoft.withAlpha(140),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: StoreColors.ochre.withAlpha(90),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: v.packSizeCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                          decoration: InputDecoration(
                                            labelText: s.storeVariantPackLabel(
                                              _cleanBase,
                                              _cleanOuter,
                                            ),
                                            hintText: _computedUnitsPerPack > 1
                                                ? formatQty(
                                                    _computedUnitsPerPack,
                                                  )
                                                : '350',
                                            suffixText: _cleanBase,
                                            isDense: true,
                                            filled: true,
                                            fillColor: Colors.white,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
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
                                          v.useCustomPackSize = false;
                                          v.packSizeCtrl.clear();
                                        }),
                                        child: Text(s.storeResetDefault),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: v.qtyCtrl,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: s.storeQtyLabel,
                                      suffixText: _multiUnitMode ? null : _cleanBase,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                if (_multiUnitMode) ...[
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 112,
                                    child: DropdownButtonFormField<String>(
                                      key: ValueKey(
                                        'v_qty_${v.id}_${choices.join('|')}_$vUnit',
                                      ),
                                      initialValue: vUnit,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: s.storeUnitLabel,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 12,
                                        ),
                                      ),
                                      items: choices
                                          .map(
                                            (u) => DropdownMenuItem(
                                              value: u,
                                              child: Text(
                                                u,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (val) =>
                                          setState(() => v.qtyUnit = val),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_multiUnitMode &&
                                vRawQty > 0 &&
                                vUnit.toLowerCase() != _cleanBase.toLowerCase())
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${formatQty(vRawQty)} $vUnit = ${formatQty(vBaseQty)} $_cleanBase',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: StoreColors.teal,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            Builder(builder: (_) {
                              final vAlertUnit =
                                  choices.contains(v.thresholdUnit)
                                      ? v.thresholdUnit!
                                      : _cleanBase;
                              final vRawAlert = double.tryParse(
                                    v.thresholdCtrl.text
                                        .replaceAll(',', '')
                                        .trim(),
                                  ) ??
                                  0;
                              final vBaseAlert = vRawAlert *
                                  _factorForDraftUnit(vAlertUnit, variant: v);

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: v.thresholdCtrl,
                                          onChanged: (_) => setState(() {}),
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: InputDecoration(
                                            labelText: s.storeThresholdLabel,
                                            suffixText: _multiUnitMode
                                                ? null
                                                : _cleanBase,
                                            isDense: true,
                                            prefixIcon: const Icon(
                                              Icons
                                                  .notifications_active_outlined,
                                              size: 17,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_multiUnitMode) ...[
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          width: 112,
                                          child:
                                              DropdownButtonFormField<String>(
                                            key: ValueKey(
                                              'v_alert_${v.id}_${choices.join('|')}_$vAlertUnit',
                                            ),
                                            initialValue: vAlertUnit,
                                            isExpanded: true,
                                            decoration: InputDecoration(
                                              labelText: s.storeUnitLabel,
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 12,
                                              ),
                                            ),
                                            items: choices
                                                .map(
                                                  (u) => DropdownMenuItem(
                                                    value: u,
                                                    child: Text(
                                                      u,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (val) => setState(
                                              () => v.thresholdUnit = val,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (_multiUnitMode &&
                                      vRawAlert > 0 &&
                                      vAlertUnit.toLowerCase() !=
                                          _cleanBase.toLowerCase())
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        s.storeAlertPreview(
                                          '${formatQty(vRawAlert)} $vAlertUnit (${formatQty(vBaseAlert)} $_cleanBase)',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: StoreColors.ochre,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            }),
                          ],
                        ),
                      );
                    }),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _addVariantRow,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(s.storeAddVariant),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!_useVariants) ...[
              const SizedBox(height: 14),
              if (isNew) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _openingQtyCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.storeFieldOpeningQty,
                          suffixText: _multiUnitMode ? null : _cleanBase,
                        ),
                      ),
                    ),
                    if (_multiUnitMode) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 118,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(
                            'open_${choices.join('|')}_$_openingUnit',
                          ),
                          initialValue: _openingUnit,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: s.storeUnitLabel,
                          ),
                          items: choices
                              .map(
                                (u) => DropdownMenuItem(
                                  value: u,
                                  child: Text(u, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _openingUnit = val),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Builder(builder: (_) {
                final alertUnit = choices.contains(_thresholdUnit)
                    ? _thresholdUnit!
                    : _cleanBase;
                final rawAlert = double.tryParse(
                      _thresholdCtrl.text.replaceAll(',', '').trim(),
                    ) ??
                    0;
                final baseAlert = rawAlert * _factorForDraftUnit(alertUnit);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _thresholdCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: s.storeFieldAlertAt,
                              suffixText: _multiUnitMode ? null : _cleanBase,
                              prefixIcon: const Icon(
                                Icons.notifications_active_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        if (_multiUnitMode) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 118,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'alert_${choices.join('|')}_$alertUnit',
                              ),
                              initialValue: alertUnit,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: s.storeUnitLabel,
                              ),
                              items: choices
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(
                                        u,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) =>
                                  setState(() => _thresholdUnit = val),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_multiUnitMode &&
                        rawAlert > 0 &&
                        alertUnit.toLowerCase() != _cleanBase.toLowerCase())
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          s.storeAlertPreview(
                            '${formatQty(rawAlert)} $alertUnit (${formatQty(baseAlert)} $_cleanBase)',
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: StoreColors.ochre,
                          ),
                        ),
                      ),
                  ],
                );
              }),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: s.fieldNote),
            ),
            if (_inlineError != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StoreColors.terracottaSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: StoreColors.terracotta.withAlpha(90),
                  ),
                ),
                child: Text(
                  _inlineError!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StoreColors.terracotta,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(s.save),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSingleUnitCard(dynamic s) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StoreColors.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StoreColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.storeFieldUnit,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: StoreColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _singleUnits.map((u) {
              final selected =
                  _baseUnitCtrl.text.trim().toLowerCase() == u.toLowerCase();
              return ChoiceChip(
                label: Text(u),
                selected: selected,
                onSelected: (_) => setState(() => _baseUnitCtrl.text = u),
                selectedColor: StoreColors.tealSoft,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? StoreColors.teal : StoreColors.inkSecondary,
                ),
                side: BorderSide(
                  color: selected ? StoreColors.teal : StoreColors.border,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _baseUnitCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.storeCustomUnitHint,
              prefixIcon: const Icon(Icons.straighten_rounded, size: 18),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiUnitBuilder(
    dynamic s,
    String previewText,
    bool unitConflict,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StoreColors.canvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unitConflict
              ? StoreColors.terracotta.withAlpha(140)
              : StoreColors.teal.withAlpha(115),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: StoreColors.tealSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.layers_outlined,
                  size: 18,
                  color: StoreColors.teal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.storePackUnitSection,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: StoreColors.ink,
                      ),
                    ),
                    Text(
                      s.storePackUnitDesc,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: StoreColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Level 1: Outer / Bulk Unit
          _UnitStepHeader(step: '1', label: s.storeOuterUnitLabel),
          const SizedBox(height: 6),
          _UnitChipPicker(
            options: _outerUnits,
            currentValue: _packUnitCtrl.text,
            accent: StoreColors.ochre,
            softBg: StoreColors.ochreSoft,
            onPicked: (u) => setState(() {
              _packUnitCtrl.text = u;
              _inlineError = null;
            }),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _packUnitCtrl,
            onChanged: (_) => setState(() => _inlineError = null),
            decoration: InputDecoration(
              labelText: s.storeOuterUnitLabel,
              isDense: true,
              prefixIcon: const Icon(Icons.inventory_rounded, size: 18),
            ),
          ),
          const SizedBox(height: 12),
          // Optional Middle Tier: Inner Packet / Box Level
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: StoreColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _hasMidLevel
                    ? StoreColors.teal.withAlpha(90)
                    : StoreColors.border,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.storeMiddleUnitToggle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StoreColors.ink,
                    ),
                  ),
                ),
                Switch(
                  value: _hasMidLevel,
                  activeThumbColor: StoreColors.teal,
                  onChanged: (v) => setState(() {
                    _hasMidLevel = v;
                    _inlineError = null;
                  }),
                ),
              ],
            ),
          ),
          if (_hasMidLevel) ...[
            const SizedBox(height: 12),
            _UnitStepHeader(step: '2', label: s.storeMiddleUnitLabel),
            const SizedBox(height: 6),
            _UnitChipPicker(
              options: _middleUnits,
              currentValue: _midUnitCtrl.text,
              accent: StoreColors.teal,
              softBg: StoreColors.tealSoft,
              onPicked: (u) => setState(() {
                _midUnitCtrl.text = u;
                _inlineError = null;
              }),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _midUnitCtrl,
              onChanged: (_) => setState(() => _inlineError = null),
              decoration: InputDecoration(
                labelText: s.storeMiddleUnitLabel,
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _midsPerPackCtrl,
              onChanged: (_) => setState(() => _inlineError = null),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: s.storeCountPerUnit(_cleanMid, _cleanOuter),
                hintText: '4',
                isDense: true,
                prefixIcon: const Icon(Icons.close_rounded, size: 17),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Final Level: Smallest Unit
          _UnitStepHeader(
            step: _hasMidLevel ? '3' : '2',
            label: s.storeSmallestUnitLabel,
          ),
          const SizedBox(height: 6),
          _UnitChipPicker(
            options: _baseUnits,
            currentValue: _baseUnitCtrl.text,
            accent: StoreColors.teal,
            softBg: StoreColors.tealSoft,
            onPicked: (u) => setState(() {
              _baseUnitCtrl.text = u;
              _inlineError = null;
            }),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _baseUnitCtrl,
            onChanged: (_) => setState(() => _inlineError = null),
            decoration: InputDecoration(
              labelText: s.storeSmallestUnitLabel,
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _unitsPerInnerCtrl,
            onChanged: (_) => setState(() => _inlineError = null),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: s.storeCountPerUnit(
                _cleanBase,
                _hasMidLevel ? _cleanMid : _cleanOuter,
              ),
              hintText: _hasMidLevel ? '10' : '24',
              isDense: true,
              prefixIcon: const Icon(Icons.close_rounded, size: 17),
            ),
          ),
          const SizedBox(height: 12),
          // Live Conversion Preview Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: unitConflict
                  ? StoreColors.terracottaSoft
                  : StoreColors.tealSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (unitConflict
                        ? StoreColors.terracotta
                        : StoreColors.teal)
                    .withAlpha(80),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  unitConflict
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: unitConflict
                      ? StoreColors.terracotta
                      : StoreColors.teal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.storeLivePreview,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: unitConflict
                              ? StoreColors.terracotta
                              : StoreColors.teal,
                        ),
                      ),
                      Text(
                        unitConflict ? s.storeUnitsMustDiffer : previewText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: unitConflict
                              ? StoreColors.terracotta
                              : StoreColors.tealDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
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

class _UnitStepHeader extends StatelessWidget {
  const _UnitStepHeader({required this.step, required this.label});

  final String step;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: StoreColors.teal,
            shape: BoxShape.circle,
          ),
          child: Text(
            step,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: StoreColors.ink,
          ),
        ),
      ],
    );
  }
}

class _UnitChipPicker extends StatelessWidget {
  const _UnitChipPicker({
    required this.options,
    required this.currentValue,
    required this.accent,
    required this.softBg,
    required this.onPicked,
  });

  final List<String> options;
  final String currentValue;
  final Color accent;
  final Color softBg;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) {
    final norm = currentValue.trim().toLowerCase();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: options.map((u) {
        final selected = norm == u.toLowerCase();
        return ChoiceChip(
          label: Text(u),
          selected: selected,
          onSelected: (_) => onPicked(u),
          selectedColor: softBg,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : StoreColors.inkSecondary,
          ),
          side: BorderSide(
            color: selected ? accent : StoreColors.border,
          ),
        );
      }).toList(),
    );
  }
}
