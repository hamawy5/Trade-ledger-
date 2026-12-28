import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';

class MyAccountsScreen extends StatelessWidget {
  const MyAccountsScreen({super.key});

  Future<void> _showAccountSheet(
    BuildContext context, {
    BusinessAccount? existing,
  }) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final numberCtrl =
        TextEditingController(text: existing?.accountNumber ?? '');
    final holderCtrl = TextEditingController(
      text: existing?.holderName ?? controller.settings.businessName,
    );
    var channel = existing?.channel ?? PaymentChannel.cbe;

    await showModalBottomSheet<void>(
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
                  existing == null ? s.addMyAccount : s.editMyAccount,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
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
                  children: PaymentChannel.values
                      .where((c) => c != PaymentChannel.cash)
                      .map((ch) {
                    final selected = channel == ch;
                    return ChoiceChip(
                      label: Text(s.channelLabel(ch)),
                      selected: selected,
                      onSelected: (_) => setSheetState(() => channel = ch),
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
                TextField(
                  controller: labelCtrl,
                  decoration: InputDecoration(
                    labelText: s.accountLabelField,
                    hintText: 'e.g. Shop CBE',
                    prefixIcon: const Icon(Icons.label_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: numberCtrl,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: s.accountNumberField,
                    hintText: 'e.g. 1000238491023 or 0911...',
                    prefixIcon: const Icon(Icons.numbers_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: holderCtrl,
                  decoration: InputDecoration(
                    labelText: s.accountHolderField,
                    hintText: 'Name shown on receipt',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final number = numberCtrl.text.trim();
                      final holder = holderCtrl.text.trim();
                      final label = labelCtrl.text.trim().isEmpty
                          ? s.channelLabel(channel)
                          : labelCtrl.text.trim();
                      if (number.isEmpty && holder.isEmpty) return;

                      final err = existing == null
                          ? await controller.addOwnAccount(
                              label: label,
                              channel: channel,
                              accountNumber: number,
                              holderName: holder,
                            )
                          : await controller.updateOwnAccount(
                              existing.copyWith(
                                label: label,
                                channel: channel,
                                accountNumber: number,
                                holderName: holder,
                              ),
                            );
                      if (!ctx.mounted) return;
                      if (err != null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.crimson,
                            content: Text(err),
                          ),
                        );
                        return;
                      }
                      Navigator.of(ctx).pop();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.accountSaved)),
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
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final accounts = controller.settings.ownAccounts;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.myAccountsTitle),
        actions: [
          IconButton(
            tooltip: s.addMyAccount,
            onPressed: () => _showAccountSheet(context),
            icon: const Icon(Icons.add_rounded),
          ),
          const LanguageToggleButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.navySoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderStrong.withAlpha(120)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome_outlined,
                    size: 19, color: AppColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.myAccountsSubtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (accounts.isEmpty)
            EmptyStateCard(
              icon: Icons.account_balance_outlined,
              message: s.noOwnAccountsYet,
              actionLabel: s.addMyAccount,
              onAction: () => _showAccountSheet(context),
            )
          else
            ...accounts.map(
              (acc) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.navySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.account_balance_rounded,
                          color: AppColors.navy,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              acc.label.isNotEmpty
                                  ? acc.label
                                  : s.channelLabel(acc.channel),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.channelLabel(acc.channel)}'
                              '${acc.accountNumber.isNotEmpty ? " · ${acc.accountNumber}" : ""}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.inkSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (acc.holderName.isNotEmpty)
                              Text(
                                acc.holderName,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: s.edit,
                        onPressed: () =>
                            _showAccountSheet(context, existing: acc),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: s.delete,
                        color: AppColors.crimson,
                        onPressed: () async {
                          final err = await controller.deleteOwnAccount(acc.id);
                          if (!context.mounted || err == null) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.crimson,
                              content: Text(err),
                            ),
                          );
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAccountSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.addMyAccount),
      ),
    );
  }
}
