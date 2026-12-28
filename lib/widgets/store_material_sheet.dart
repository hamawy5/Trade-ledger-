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
  late final TextEditingController _openingQtyCtrl;
  late final TextEditingController _thresholdCtrl;
  late final TextEditingController _noteCtrl;
  bool _saving = false;

  static const _commonUnits = [
    'pcs',
    'bag',
    'bar',
    'carton',
    'kg',
    'roll',
    'gallon',
    'box',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _categoryCtrl = TextEditingController(text: e?.category ?? '');
    _unitCtrl = TextEditingController(text: e?.unit ?? 'pcs');
    _openingQtyCtrl = TextEditingController(
      text: e != null ? formatQty(e.currentQty) : '',
    );
    _thresholdCtrl = TextEditingController(
      text: formatQty(e?.lowStockThreshold ?? 5),
    );
    _noteCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _unitCtrl.dispose();
    _openingQtyCtrl.dispose();
    _thresholdCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<LedgerController>();
    final s = controller.strings;

    final qty =
        double.tryParse(_openingQtyCtrl.text.replaceAll(',', '').trim()) ?? 0;
    final threshold =
        double.tryParse(_thresholdCtrl.text.replaceAll(',', '').trim()) ?? 5;

    setState(() => _saving = true);
    StoreMaterial saved;
    if (widget.existing == null) {
      saved = await controller.addStoreMaterial(
        name: _nameCtrl.text,
        category: _categoryCtrl.text,
        unit: _unitCtrl.text,
        openingQty: qty,
        lowStockThreshold: threshold,
        notes: _noteCtrl.text,
      );
    } else {
      saved = widget.existing!.copyWith(
        name: _nameCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        unit: _unitCtrl.text.trim().isEmpty ? 'pcs' : _unitCtrl.text.trim(),
        lowStockThreshold: threshold < 0 ? 0 : threshold,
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
                hintText: 'Cement, Steel, Paint...',
                prefixIcon: const Icon(Icons.category_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              s.storeFieldUnit,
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
              decoration: InputDecoration(
                labelText: s.storeFieldUnit,
                prefixIcon: const Icon(Icons.straighten_rounded),
              ),
            ),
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
                        labelText: s.storeFieldOpeningQty,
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
                      labelText: s.storeFieldAlertAt,
                    ),
                  ),
                ),
              ],
            ),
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
