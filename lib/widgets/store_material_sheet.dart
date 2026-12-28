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
  })  : labelCtrl = TextEditingController(text: label),
        qtyCtrl = TextEditingController(text: qty),
        thresholdCtrl = TextEditingController(text: threshold);

  final String id;
  final TextEditingController labelCtrl;
  final TextEditingController qtyCtrl;
  final TextEditingController thresholdCtrl;

  void dispose() {
    labelCtrl.dispose();
    qtyCtrl.dispose();
    thresholdCtrl.dispose();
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
  late final TextEditingController _unitCtrl;
  late final TextEditingController _packUnitCtrl;
  late final TextEditingController _unitsPerPackCtrl;
  late final TextEditingController _openingQtyCtrl;
  late final TextEditingController _thresholdCtrl;
  late final TextEditingController _noteCtrl;
  final List<_VariantDraft> _variants = [];
  bool _usePackConversion = false;
  bool _useVariants = false;
  bool _saving = false;

  static const _commonUnits = [
    'pcs',
    'kg',
    'g',
    'm',
    'bag',
    'bar',
    'roll',
    'gallon',
    'box',
    'carton',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _categoryCtrl = TextEditingController(text: e?.category ?? '');
    _unitCtrl = TextEditingController(text: e?.unit ?? 'pcs');
    _packUnitCtrl = TextEditingController(text: e?.packUnit ?? '');
    _unitsPerPackCtrl = TextEditingController(
      text: e != null && e.unitsPerPack > 1 ? formatQty(e.unitsPerPack) : '',
    );
    _usePackConversion = e?.hasPackUnit ?? false;

    _openingQtyCtrl = TextEditingController(
      text: e != null ? formatQty(e.currentQty) : '',
    );
    _thresholdCtrl = TextEditingController(
      text: formatQty(e?.lowStockThreshold ?? 5),
    );
    _noteCtrl = TextEditingController(text: e?.notes ?? '');

    if (e != null && e.variants.isNotEmpty) {
      _useVariants = true;
      for (final v in e.variants) {
        _variants.add(_VariantDraft(
          id: v.id,
          label: v.label,
          qty: formatQty(v.currentQty),
          threshold: formatQty(v.lowStockThreshold),
        ));
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _unitCtrl.dispose();
    _packUnitCtrl.dispose();
    _unitsPerPackCtrl.dispose();
    _openingQtyCtrl.dispose();
    _thresholdCtrl.dispose();
    _noteCtrl.dispose();
    for (final v in _variants) {
      v.dispose();
    }
    super.dispose();
  }

  void _addVariantRow() {
    setState(() {
      _variants.add(_VariantDraft(
        id: 'var_${DateTime.now().microsecondsSinceEpoch}_${_variants.length}',
      ));
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    final baseUnit =
        _unitCtrl.text.trim().isEmpty ? 'pcs' : _unitCtrl.text.trim();
    final packUnit = _usePackConversion ? _packUnitCtrl.text.trim() : '';
    final unitsPerPack = _usePackConversion
        ? (double.tryParse(_unitsPerPackCtrl.text.replaceAll(',', '').trim()) ??
            1)
        : 1.0;

    final qty =
        double.tryParse(_openingQtyCtrl.text.replaceAll(',', '').trim()) ?? 0;
    final threshold =
        double.tryParse(_thresholdCtrl.text.replaceAll(',', '').trim()) ?? 5;

    final parsedVariants = _useVariants
        ? _variants
            .where((v) => v.labelCtrl.text.trim().isNotEmpty)
            .map((v) => StoreVariant(
                  id: v.id,
                  label: v.labelCtrl.text.trim(),
                  currentQty: double.tryParse(
                        v.qtyCtrl.text.replaceAll(',', '').trim(),
                      ) ??
                      0,
                  lowStockThreshold: double.tryParse(
                        v.thresholdCtrl.text.replaceAll(',', '').trim(),
                      ) ??
                      threshold,
                ))
            .toList()
        : const <StoreVariant>[];

    setState(() => _saving = true);
    StoreMaterial saved;
    if (widget.existing == null) {
      saved = await controller.addStoreMaterial(
        name: _nameCtrl.text,
        category: _categoryCtrl.text,
        unit: baseUnit,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
        openingQty: qty,
        lowStockThreshold: threshold,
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
        packUnit: packUnit,
        unitsPerPack: packUnit.isNotEmpty && unitsPerPack > 1 ? unitsPerPack : 1,
        lowStockThreshold: threshold < 0 ? 0 : threshold,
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
    final baseUnitLabel =
        _unitCtrl.text.trim().isEmpty ? 'pcs' : _unitCtrl.text.trim();
    final packUnitLabel = _packUnitCtrl.text.trim().isEmpty
        ? 'carton'
        : _packUnitCtrl.text.trim();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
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
                hintText: 'e.g. Lead Roll, Screws, Cement',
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
                hintText: 'Cement, Steel, Hardware...',
                prefixIcon: const Icon(Icons.category_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              s.storeBaseUnitLabel,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: StoreColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _commonUnits.map((u) {
                final selected = _unitCtrl.text.trim().toLowerCase() == u;
                return ChoiceChip(
                  label: Text(u),
                  selected: selected,
                  onSelected: (_) => setState(() => _unitCtrl.text = u),
                  selectedColor: StoreColors.tealSoft,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontSize: 12,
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
              controller: _unitCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.storeBaseUnitLabel,
                prefixIcon: const Icon(Icons.straighten_rounded),
              ),
            ),
            const SizedBox(height: 12),
            // Optional Pack / Box Conversion (e.g. 1 carton = 24 pcs)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StoreColors.canvas,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _usePackConversion
                      ? StoreColors.teal.withAlpha(110)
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
                              s.storePackUnitSection,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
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
                      Switch(
                        value: _usePackConversion,
                        activeThumbColor: StoreColors.teal,
                        onChanged: (v) {
                          setState(() {
                            _usePackConversion = v;
                            if (v && _packUnitCtrl.text.trim().isEmpty) {
                              _packUnitCtrl.text = 'carton';
                            }
                          });
                        },
                      ),
                    ],
                  ),
                  if (_usePackConversion) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _packUnitCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: s.storePackUnitLabel,
                              hintText: 'carton',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _unitsPerPackCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: s.storePerPackLabel(
                                packUnitLabel,
                                baseUnitLabel,
                              ),
                              hintText: '24',
                              isDense: true,
                            ),
                            validator: (v) {
                              if (!_usePackConversion) return null;
                              final n = double.tryParse(
                                (v ?? '').replaceAll(',', '').trim(),
                              );
                              if (n == null || n <= 1) return '> 1';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Optional Variants / Sizes (e.g. Lead Roll: 150g, 200g, 250g)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StoreColors.canvas,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _useVariants
                      ? StoreColors.teal.withAlpha(110)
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
                              s.storeVariantsSection,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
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
                    const SizedBox(height: 10),
                    ...List.generate(_variants.length, (i) {
                      final v = _variants[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: v.labelCtrl,
                                decoration: InputDecoration(
                                  labelText: s.storeVariantLabelHint,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: v.qtyCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: s.storeQtyLabel,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: v.thresholdCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: s.storeLowStock,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                              ),
                            ),
                            if (_variants.length > 1)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                color: StoreColors.terracotta,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  setState(() {
                                    final removed = _variants.removeAt(i);
                                    removed.dispose();
                                  });
                                },
                              ),
                          ],
                        ),
                      );
                    }),
                    TextButton.icon(
                      onPressed: _addVariantRow,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(s.storeAddVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (!_useVariants) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (isNew) ...[
                    Expanded(
                      child: TextFormField(
                        controller: _openingQtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '${s.storeFieldOpeningQty} ($baseUnitLabel)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: TextFormField(
                      controller: _thresholdCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '${s.storeFieldAlertAt} ($baseUnitLabel)',
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: s.fieldNote),
            ),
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
}
