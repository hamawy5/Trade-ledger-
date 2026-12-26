import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';

Future<void> showRecordDebtSheet(
  BuildContext context, {
  LedgerEntryType initialType = LedgerEntryType.customerSale,
  String? preselectedContactId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _RecordDebtSheet(
      initialType: initialType,
      preselectedContactId: preselectedContactId,
    ),
  );
}

class _RecordDebtSheet extends StatefulWidget {
  const _RecordDebtSheet({
    required this.initialType,
    this.preselectedContactId,
  });

  final LedgerEntryType initialType;
  final String? preselectedContactId;

  @override
  State<_RecordDebtSheet> createState() => _RecordDebtSheetState();
}

class _RecordDebtSheetState extends State<_RecordDebtSheet> {
  final _formKey = GlobalKey<FormState>();
  final _itemCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late LedgerEntryType _type;
  String? _contactId;
  String? _linkedImporterId;
  DateTime _issueDate = DateTime.now();
  late DateTime _dueDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final controller = context.read<LedgerController>();
    _dueDate = DateTime.now()
        .add(Duration(days: controller.settings.defaultCreditDays));
    _syncDefaultContact(controller, prefer: widget.preselectedContactId);
  }

  void _syncDefaultContact(LedgerController controller, {String? prefer}) {
    final list = _type == LedgerEntryType.customerSale
        ? controller.customers
        : controller.importers;
    if (prefer != null && list.any((c) => c.id == prefer)) {
      _contactId = prefer;
    } else if (list.isNotEmpty) {
      _contactId = list.first.id;
    } else {
      _contactId = null;
    }
    if (_type == LedgerEntryType.customerSale &&
        controller.importers.isNotEmpty) {
      _linkedImporterId ??= controller.importers.first.id;
    }
  }

  @override
  void dispose() {
    _itemCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isDue}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isDue ? _dueDate : _issueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      if (isDue) {
        _dueDate = picked;
      } else {
        _issueDate = picked;
        if (_dueDate.isBefore(_issueDate)) {
          _dueDate = _issueDate;
        }
      }
    });
  }

  Future<void> _submit() async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    if (!_formKey.currentState!.validate()) return;
    if (_contactId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_type == LedgerEntryType.customerSale
              ? s.addCustomerFirst
              : s.addImporterFirst),
        ),
      );
      return;
    }

    final amount =
        double.parse(_amountCtrl.text.replaceAll(',', '').trim());
    setState(() => _saving = true);
    await controller.addLedgerEntry(
      type: _type,
      contactId: _contactId!,
      linkedImporterId:
          _type == LedgerEntryType.customerSale ? _linkedImporterId : null,
      itemSummary: _itemCtrl.text,
      amount: amount,
      issueDate: _issueDate,
      dueDate: _dueDate,
      note: _noteCtrl.text,
    );

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.debtSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final contacts = _type == LedgerEntryType.customerSale
        ? controller.customers
        : controller.importers;
    final importers = controller.importers;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.recordCreditTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              SegmentedButton<LedgerEntryType>(
                segments: [
                  ButtonSegment(
                    value: LedgerEntryType.customerSale,
                    icon: const Icon(Icons.sell_outlined, size: 17),
                    label: Text(s.creditSaleTab),
                  ),
                  ButtonSegment(
                    value: LedgerEntryType.importerIntake,
                    icon: const Icon(Icons.inventory_2_outlined, size: 17),
                    label: Text(s.importerIntakeTab),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (val) {
                  setState(() {
                    _type = val.first;
                    _syncDefaultContact(controller);
                  });
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: contacts.any((c) => c.id == _contactId)
                    ? _contactId
                    : null,
                decoration: InputDecoration(
                  labelText: _type == LedgerEntryType.customerSale
                      ? s.fieldCustomer
                      : s.fieldImporter,
                  prefixIcon: Icon(
                    _type == LedgerEntryType.customerSale
                        ? Icons.person_outline_rounded
                        : Icons.local_shipping_outlined,
                  ),
                ),
                items: contacts
                    .map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => _contactId = val),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _itemCtrl,
                decoration: InputDecoration(
                  labelText: s.fieldItem,
                  hintText: 'e.g. Dangote Cement (100 bags)',
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? s.requiredField : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: AppTextStyles.money.copyWith(fontSize: 16),
                decoration: InputDecoration(
                  labelText: s.fieldAmount,
                  hintText: '0',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: (v) {
                  final val =
                      double.tryParse((v ?? '').replaceAll(',', '').trim());
                  if (val == null || val <= 0) return s.invalidAmount;
                  return null;
                },
              ),
              if (_type == LedgerEntryType.customerSale &&
                  importers.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: importers.any((c) => c.id == _linkedImporterId)
                      ? _linkedImporterId
                      : null,
                  decoration: InputDecoration(
                    labelText: s.fieldLinkedImporter,
                    prefixIcon: const Icon(Icons.link_rounded),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('—'),
                    ),
                    ...importers.map((imp) => DropdownMenuItem<String?>(
                          value: imp.id,
                          child: Text(imp.name, overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (val) => setState(() => _linkedImporterId = val),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isDue: false),
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: s.fieldDate,
                          suffixIcon: const Icon(Icons.calendar_today_rounded,
                              size: 16),
                        ),
                        child: Text(
                          AppFormatters.dayMonth(_issueDate),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isDue: true),
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: s.fieldDueDate,
                          suffixIcon: const Icon(Icons.event_outlined,
                              size: 16),
                        ),
                        child: Text(
                          AppFormatters.dayMonth(_dueDate),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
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
      ),
    );
  }
}
