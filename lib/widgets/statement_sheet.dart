import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';

Future<void> showStatementSheet(
  BuildContext context, {
  required Contact contact,
  required bool isImporterView,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _StatementSheet(
      contact: contact,
      isImporterView: isImporterView,
    ),
  );
}

class _StatementSheet extends StatelessWidget {
  const _StatementSheet({
    required this.contact,
    required this.isImporterView,
  });

  final Contact contact;
  final bool isImporterView;

  Future<void> _copy(BuildContext context, String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final statement =
        controller.buildStatementText(contact, isImporterView: isImporterView);
    final reminder =
        isImporterView ? null : controller.buildReminderText(contact);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.statementTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: SelectableText(
                statement,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: AppColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _copy(context, statement, s.copied),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(s.copyStatement),
              ),
            ),
            if (reminder != null) ...[
              const SizedBox(height: 18),
              Text(
                s.reminderMessage,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.navySoft.withAlpha(140),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: SelectableText(
                  reminder,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _copy(context, reminder, s.copied),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: Text(s.copyReminder),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
