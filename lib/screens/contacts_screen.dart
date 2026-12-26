import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/add_contact_sheet.dart';
import '../widgets/common_widgets.dart';
import 'contact_detail_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _roleFilter = 'all';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;

    final list = controller.contacts.where((c) {
      if (_roleFilter == 'customers' && !c.isCustomer) return false;
      if (_roleFilter == 'importers' && !c.isImporter) return false;
      if (_query.isNotEmpty) {
        return c.name.toLowerCase().contains(_query) ||
            c.phone.toLowerCase().contains(_query) ||
            c.address.toLowerCase().contains(_query);
      }
      return true;
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        title: Text(s.navContacts),
        actions: [
          IconButton(
            tooltip: s.addContact,
            onPressed: () => showAddContactSheet(context),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
          const LanguageToggleButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: s.searchHint,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => _searchCtrl.clear(),
                    )
                  : null,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ('all', s.filterAll),
              ('customers', s.tabCustomers),
              ('importers', s.tabImporters),
            ].map((chip) {
              final selected = _roleFilter == chip.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(chip.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _roleFilter = chip.$1),
                  selectedColor: AppColors.navySoft,
                  checkmarkColor: AppColors.navy,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.navy : AppColors.inkSecondary,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.navy : AppColors.border,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            EmptyStateCard(
              icon: Icons.people_outline_rounded,
              message: s.noContactsMatch,
              actionLabel: s.addContact,
              onAction: () => showAddContactSheet(context),
            )
          else
            ...list.map((contact) {
              final isImpOnly = contact.role == ContactRole.importer;
              final custBal = controller.customerBalanceFor(contact);
              final impBal = controller.importerBalanceFor(contact);
              final primaryBal = isImpOnly ? impBal : custBal;
              final usage = contact.creditLimit > 0 && contact.isCustomer
                  ? (custBal.balance / contact.creditLimit).clamp(0.0, 1.0)
                  : null;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ContactDetailScreen(
                        contactId: contact.id,
                        initialImporterView: isImpOnly,
                      ),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InitialsAvatar(
                              name: contact.name,
                              isImporter: isImpOnly,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    contact.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${s.roleLabel(contact.role)}'
                                    '${contact.phone.isNotEmpty ? " · ${contact.phone}" : ""}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppFormatters.etbCompact(primaryBal.balance),
                                  style: AppTextStyles.money.copyWith(
                                    fontSize: 14.5,
                                    color: primaryBal.isOverdue
                                        ? AppColors.crimson
                                        : AppColors.ink,
                                  ),
                                ),
                                Text(
                                  isImpOnly
                                      ? s.payablesShort
                                      : s.receivablesShort,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (contact.bankInfo.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.account_balance_outlined,
                                  size: 13.5, color: AppColors.navy),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  contact.bankInfo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (usage != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: usage,
                                    minHeight: 5,
                                    backgroundColor: AppColors.surfaceMuted,
                                    valueColor: AlwaysStoppedAnimation(
                                      usage >= 0.85
                                          ? AppColors.crimson
                                          : usage >= 0.6
                                              ? AppColors.amber
                                              : AppColors.emerald,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${(usage * 100).round()}% / ${AppFormatters.etbCompact(contact.creditLimit)}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.inkMuted,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
