import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';

/// Hero bottom sheet implementing the 3 real-world payment paths:
/// 1) Direct to Importer (Customer -> Importer pass-through; Cash unchanged)
/// 2) Paid to Me (Customer -> Trader; Cash increases)
/// 3) I Pay Importer (Trader -> Importer; Cash decreases)
Future<void> showRecordPaymentSheet(
  BuildContext context, {
  PaymentType initialType = PaymentType.directToImporter,
  String? preselectedCustomerId,
  String? preselectedImporterId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _RecordPaymentSheet(
      initialType: initialType,
      preselectedCustomerId: preselectedCustomerId,
      preselectedImporterId: preselectedImporterId,
    ),
  );
}

class _RecordPaymentSheet extends StatefulWidget {
  const _RecordPaymentSheet({
    required this.initialType,
    this.preselectedCustomerId,
    this.preselectedImporterId,
  });

  final PaymentType initialType;
  final String? preselectedCustomerId;
  final String? preselectedImporterId;

  @override
  State<_RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<_RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late PaymentType _type;
  PaymentChannel _channel = PaymentChannel.cbe;
  String? _customerId;
  String? _importerId;
  DateTime _date = DateTime.now();
  bool _alreadyConfirmed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final controller = context.read<LedgerController>();
    final customers = controller.customers;
    final importers = controller.importers;

    _customerId = widget.preselectedCustomerId ??
        (customers.isNotEmpty ? customers.first.id : null);

    if (widget.preselectedImporterId != null) {
      _importerId = widget.preselectedImporterId;
    } else if (_customerId != null) {
      _importerId = controller.suggestedImporterForCustomer(_customerId!);
    } else if (importers.isNotEmpty) {
      _importerId = importers.first.id;
    }

    _amountCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _parsedAmount {
    final cleaned = _amountCtrl.text.replaceAll(',', '').trim();
    return double.tryParse(cleaned) ?? 0;
  }

  bool get _needsCustomer => _type != PaymentType.traderToImporter;
  bool get _needsImporter => _type != PaymentType.customerToTrader;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    if (!_formKey.currentState!.validate()) return;

    if (_needsCustomer && _customerId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.addCustomerFirst)));
      return;
    }
    if (_needsImporter && _importerId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.addImporterFirst)));
      return;
    }

    setState(() => _saving = true);
    await controller.addPayment(
      type: _type,
      amount: _parsedAmount,
      customerId: _customerId,
      importerId: _importerId,
      channel: _channel,
      referenceNo: _refCtrl.text,
      verificationStatus: _type == PaymentType.directToImporter
          ? (_alreadyConfirmed
              ? VerificationStatus.confirmed
              : VerificationStatus.pending)
          : VerificationStatus.confirmed,
      date: _date,
      note: _noteCtrl.text,
    );

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.paymentSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final customers = controller.customers;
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
                s.actionRecordPayment,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              // 3-Party Payment Path Selector
              _PaymentModeSelector(
                selected: _type,
                onChanged: (next) {
                  setState(() {
                    _type = next;
                    if (next == PaymentType.directToImporter &&
                        _channel == PaymentChannel.cash) {
                      _channel = PaymentChannel.cbe;
                    }
                  });
                },
              ),
              const SizedBox(height: 16),
              if (_needsCustomer) ...[
                DropdownButtonFormField<String>(
                  initialValue: customers.any((c) => c.id == _customerId)
                      ? _customerId
                      : null,
                  decoration: InputDecoration(
                    labelText: s.fieldCustomer,
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                  items: customers
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _customerId = val;
                      if (val != null && widget.preselectedImporterId == null) {
                        _importerId =
                            controller.suggestedImporterForCustomer(val) ??
                                _importerId;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (_needsImporter) ...[
                DropdownButtonFormField<String>(
                  initialValue: importers.any((c) => c.id == _importerId)
                      ? _importerId
                      : null,
                  decoration: InputDecoration(
                    labelText: s.fieldImporter,
                    prefixIcon: const Icon(Icons.local_shipping_outlined),
                  ),
                  items: importers
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (val) => setState(() => _importerId = val),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: AppTextStyles.money.copyWith(fontSize: 16),
                      decoration: InputDecoration(
                        labelText: s.fieldAmount,
                        hintText: '0',
                      ),
                      validator: (v) {
                        final val =
                            double.tryParse((v ?? '').replaceAll(',', '').trim());
                        if (val == null || val <= 0) return s.invalidAmount;
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: s.fieldDate,
                          suffixIcon: const Icon(Icons.calendar_today_rounded,
                              size: 16),
                        ),
                        child: Text(
                          AppFormatters.dayMonth(_date),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                s.fieldChannel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PaymentChannel.values.map((ch) {
                  final selected = _channel == ch;
                  return ChoiceChip(
                    label: Text(s.channelLabel(ch)),
                    selected: selected,
                    onSelected: (_) => setState(() => _channel = ch),
                    selectedColor: AppColors.navySoft,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected ? AppColors.navy : AppColors.inkSecondary,
                    ),
                    side: BorderSide(
                      color: selected ? AppColors.navy : AppColors.border,
                    ),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _refCtrl,
                decoration: InputDecoration(
                  labelText: s.fieldReference,
                  hintText: 'e.g. FT26356CBE01',
                  prefixIcon: const Icon(Icons.receipt_long_outlined),
                ),
              ),
              if (_type == PaymentType.directToImporter) ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    s.markAlreadyConfirmed,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _alreadyConfirmed ? s.statusConfirmed : s.statusPending,
                    style: TextStyle(
                      fontSize: 12,
                      color: _alreadyConfirmed
                          ? AppColors.emerald
                          : AppColors.amber,
                    ),
                  ),
                  value: _alreadyConfirmed,
                  activeTrackColor: AppColors.emerald,
                  onChanged: (v) => setState(() => _alreadyConfirmed = v),
                ),
              ],
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: s.fieldNote,
                ),
              ),
              if (_parsedAmount > 0) ...[
                const SizedBox(height: 14),
                _BalanceImpactCard(
                  type: _type,
                  amount: _parsedAmount,
                  alreadyConfirmed: _alreadyConfirmed,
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
      ),
    );
  }
}

class _PaymentModeSelector extends StatelessWidget {
  const _PaymentModeSelector({
    required this.selected,
    required this.onChanged,
  });

  final PaymentType selected;
  final ValueChanged<PaymentType> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;

    final options = [
      (
        PaymentType.directToImporter,
        s.payDirectToImporter,
        s.payDirectDesc,
        Icons.swap_horiz_rounded,
      ),
      (
        PaymentType.customerToTrader,
        s.payCustomerToMe,
        s.payCustomerToMeDesc,
        Icons.south_west_rounded,
      ),
      (
        PaymentType.traderToImporter,
        s.payMeToImporter,
        s.payMeToImporterDesc,
        Icons.north_east_rounded,
      ),
    ];

    return Column(
      children: options.map((opt) {
        final (type, title, desc, icon) = opt;
        final isSelected = selected == type;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () => onChanged(type),
            borderRadius: BorderRadius.circular(12),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.navySoft : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? AppColors.navy : AppColors.border,
                  width: isSelected ? 1.4 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: isSelected ? AppColors.navy : AppColors.inkMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? AppColors.navy : AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          desc,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 20,
                    color: isSelected ? AppColors.navy : AppColors.borderStrong,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _BalanceImpactCard extends StatelessWidget {
  const _BalanceImpactCard({
    required this.type,
    required this.amount,
    required this.alreadyConfirmed,
  });

  final PaymentType type;
  final double amount;
  final bool alreadyConfirmed;

  @override
  Widget build(BuildContext context) {
    final s = context.read<LedgerController>().strings;
    final formatted = AppFormatters.etb(amount);

    final isPendingPassThrough =
        type == PaymentType.directToImporter && !alreadyConfirmed;

    final lines = <String>[];
    if (type == PaymentType.directToImporter) {
      lines.add('${s.receivablesShort}: -$formatted');
      lines.add('${s.payablesShort}: -$formatted');
      lines.add(s.noChangeToCash);
    } else if (type == PaymentType.customerToTrader) {
      lines.add('${s.receivablesShort}: -$formatted');
      lines.add('${s.cashOnHand}: +$formatted');
    } else {
      lines.add('${s.payablesShort}: -$formatted');
      lines.add('${s.cashOnHand}: -$formatted');
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPendingPassThrough
            ? AppColors.amberSoft
            : AppColors.emeraldSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (isPendingPassThrough ? AppColors.amber : AppColors.emerald)
              .withAlpha(80),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPendingPassThrough
                    ? Icons.schedule_rounded
                    : Icons.check_circle_outline_rounded,
                size: 16,
                color:
                    isPendingPassThrough ? AppColors.amber : AppColors.emerald,
              ),
              const SizedBox(width: 6),
              Text(
                isPendingPassThrough
                    ? '${s.balanceImpactPreview} (${s.expectedAfterConfirm})'
                    : s.balanceImpactPreview,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isPendingPassThrough
                      ? AppColors.amber
                      : AppColors.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...lines.map(
            (line) => Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '• $line',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
