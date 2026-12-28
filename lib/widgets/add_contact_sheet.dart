import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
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
  late List<BusinessAccount> _extraAccounts;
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
    _extraAccounts = List<BusinessAccount>.from(e?.extraAccounts ?? const []);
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

  Future<void> _showExtraAccountEditor({BusinessAccount? existing}) async {
    final s = context.read<LedgerController>().strings;
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final numberCtrl =
        TextEditingController(text: existing?.accountNumber ?? '');
    final holderCtrl = TextEditingController(text: existing?.holderName ?? '');
    var channel = existing?.channel ?? PaymentChannel.cbe;

    final result = await showModalBottomSheet<BusinessAccount>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final inset = MediaQuery.of(ctx).viewInsets.bottom;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? s.addExtraAccount : s.editExtraAccount,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: PaymentChannel.values
                      .where((c) => c != PaymentChannel.cash)
                      .map((ch) {
                    final selected = channel == ch;
                    return ChoiceChip(
                      label: Text(s.channelLabel(ch)),
                      selected: selected,
                      onSelected: (_) => setSheetState(() => channel = ch),
                      selectedColor: AppColors.navySoft,
                      showCheckmark: false,
                      side: BorderSide(
                        color: selected ? AppColors.navy : AppColors.border,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: holderCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: s.accountHolderField,
                    hintText: 'Name shown on bank receipt',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: numberCtrl,
                  decoration: InputDecoration(
                    labelText: s.accountNumberField,
                    hintText: 'e.g. 1000... or 09...',
                    prefixIcon: const Icon(Icons.numbers_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: labelCtrl,
                  decoration: InputDecoration(
                    labelText: s.aliasLabelField,
                    prefixIcon: const Icon(Icons.label_outline_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final holder = holderCtrl.text.trim();
                      final number = numberCtrl.text.trim();
                      if (holder.isEmpty && number.isEmpty) return;
                      final label = labelCtrl.text.trim().isEmpty
                          ? (holder.isNotEmpty
                              ? holder
                              : s.channelLabel(channel))
                          : labelCtrl.text.trim();
                      Navigator.of(ctx).pop(
                        BusinessAccount(
                          id: existing?.id ??
                              'alt_${DateTime.now().microsecondsSinceEpoch}',
                          label: label,
                          channel: channel,
                          accountNumber: number,
                          holderName: holder,
                        ),
                      );
                    },
                    child: Text(s.save),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (result == null) return;
    setState(() {
      if (existing == null) {
        _extraAccounts = [..._extraAccounts, result];
      } else {
        _extraAccounts = _extraAccounts
            .map((a) => a.id == existing.id ? result : a)
            .toList();
      }
    });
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
        extraAccounts: _extraAccounts,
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
          extraAccounts: _extraAccounts,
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
              const SizedBox(height: 14),
              // Extra Bank Accounts & Friend Payer Aliases (for ALL contact roles)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.extraAccountsTitle,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _showExtraAccountEditor(),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: Text(s.add),
                        ),
                      ],
                    ),
                    Text(
                      s.extraAccountsDesc,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkMuted,
                        height: 1.3,
                      ),
                    ),
                    if (_extraAccounts.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ..._extraAccounts.map(
                        (acc) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        acc.holderName.isNotEmpty
                                            ? acc.holderName
                                            : acc.label,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      Text(
                                        '${s.channelLabel(acc.channel)}'
                                        '${acc.accountNumber.isNotEmpty ? " · ${acc.accountNumber}" : ""}'
                                        '${acc.label.isNotEmpty && acc.label != acc.holderName ? " · ${acc.label}" : ""}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.edit_outlined, size: 16),
                                  onPressed: () =>
                                      _showExtraAccountEditor(existing: acc),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  color: AppColors.crimson,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                  ),
                                  onPressed: () => setState(() {
                                    _extraAccounts = _extraAccounts
                                        .where((a) => a.id != acc.id)
                                        .toList();
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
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
