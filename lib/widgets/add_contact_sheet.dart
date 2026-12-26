import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';

Future<void> showAddContactSheet(
  BuildContext context, {
  Contact? existing,
  ContactRole initialRole = ContactRole.customer,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _AddContactSheet(
      existing: existing,
      initialRole: initialRole,
    ),
  );
}

class _AddContactSheet extends StatefulWidget {
  const _AddContactSheet({this.existing, required this.initialRole});

  final Contact? existing;
  final ContactRole initialRole;

  @override
  State<_AddContactSheet> createState() => _AddContactSheetState();
}

class _AddContactSheetState extends State<_AddContactSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _limitCtrl;
  late final TextEditingController _bankCtrl;
  late final TextEditingController _noteCtrl;
  late ContactRole _role;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _limitCtrl = TextEditingController(
      text: e != null && e.creditLimit > 0
          ? e.creditLimit.toStringAsFixed(0)
          : '',
    );
    _bankCtrl = TextEditingController(text: e?.bankInfo ?? '');
    _noteCtrl = TextEditingController(text: e?.notes ?? '');
    _role = e?.role ?? widget.initialRole;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _limitCtrl.dispose();
    _bankCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final limit =
        double.tryParse(_limitCtrl.text.replaceAll(',', '').trim()) ?? 0;

    setState(() => _saving = true);
    if (widget.existing == null) {
      await controller.addContact(
        name: _nameCtrl.text,
        role: _role,
        phone: _phoneCtrl.text,
        address: _addressCtrl.text,
        creditLimit: limit,
        bankInfo: _bankCtrl.text,
        notes: _noteCtrl.text,
      );
    } else {
      await controller.updateContact(
        widget.existing!.copyWith(
          name: _nameCtrl.text.trim(),
          role: _role,
          phone: _phoneCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
          creditLimit: limit,
          bankInfo: _bankCtrl.text.trim(),
          notes: _noteCtrl.text.trim(),
        ),
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.contactSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LedgerController>().strings;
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
                widget.existing == null ? s.addContact : s.editContact,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              SegmentedButton<ContactRole>(
                segments: [
                  ButtonSegment(
                    value: ContactRole.customer,
                    label: Text(s.roleLabel(ContactRole.customer)),
                  ),
                  ButtonSegment(
                    value: ContactRole.importer,
                    label: Text(s.roleLabel(ContactRole.importer)),
                  ),
                  ButtonSegment(
                    value: ContactRole.both,
                    label: Text(s.roleLabel(ContactRole.both)),
                  ),
                ],
                selected: {_role},
                onSelectionChanged: (v) => setState(() => _role = v.first),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: s.fieldName,
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? s.requiredField : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: s.fieldPhone,
                  hintText: '+251 9...',
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                decoration: InputDecoration(
                  labelText: s.fieldAddress,
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
              ),
              if (_role != ContactRole.customer) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bankCtrl,
                  decoration: InputDecoration(
                    labelText: s.fieldBankInfo,
                    hintText: 'CBE / Telebirr / Awash...',
                    prefixIcon: const Icon(Icons.account_balance_outlined),
                  ),
                ),
              ],
              if (_role != ContactRole.importer) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _limitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s.fieldCreditLimit,
                    hintText: '0',
                    prefixIcon: const Icon(Icons.speed_outlined),
                  ),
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
      ),
    );
  }
}
