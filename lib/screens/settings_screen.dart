import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../models/ledger_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import 'approvals_screen.dart';
import 'my_accounts_screen.dart';
import 'team_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _daysCtrl = TextEditingController();
  final _cashCtrl = TextEditingController();
  bool _synced = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _daysCtrl.dispose();
    _cashCtrl.dispose();
    super.dispose();
  }

  void _syncFields(BusinessSettings settings) {
    _nameCtrl.text = settings.businessName;
    _daysCtrl.text = settings.defaultCreditDays.toString();
    _cashCtrl.text = settings.openingCash.toStringAsFixed(0);
    _synced = true;
  }

  Future<void> _saveProfile() async {
    final controller = context.read<LedgerController>();
    final days = int.tryParse(_daysCtrl.text.trim()) ?? 14;
    final cash =
        double.tryParse(_cashCtrl.text.replaceAll(',', '').trim()) ?? 0;
    await controller.updateSettings(
      businessName: _nameCtrl.text,
      defaultCreditDays: days,
      openingCash: cash,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(controller.strings.settingsSaved)));
  }

  Future<void> _confirmAction({
    required String title,
    required String body,
    required String confirmLabel,
    required Color color,
    required Future<void> Function() onConfirm,
  }) async {
    final s = context.read<LedgerController>().strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: color),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok == true) {
      await onConfirm();
      if (mounted) {
        _syncFields(context.read<LedgerController>().settings);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    if (!_synced) {
      _syncFields(controller.settings);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.navSettings),
        actions: const [LanguageToggleButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          // Language Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.languageLabel,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<AppLanguage>(
                  segments: const [
                    ButtonSegment(
                      value: AppLanguage.en,
                      label: Text('English'),
                    ),
                    ButtonSegment(
                      value: AppLanguage.am,
                      label: Text('አማርኛ'),
                    ),
                  ],
                  selected: {controller.language},
                  onSelectionChanged: (v) => controller.setLanguage(v.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: s.cloudStatusTitle),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    controller.isCloudSignedIn
                        ? Icons.cloud_done_outlined
                        : controller.lastCloudError != null
                            ? Icons.error_outline_rounded
                            : SupabaseConfig.isConfigured
                                ? Icons.login_rounded
                                : Icons.cloud_off_outlined,
                    color: controller.isCloudSignedIn
                        ? AppColors.emerald
                        : controller.lastCloudError != null
                            ? AppColors.crimson
                            : AppColors.amber,
                  ),
                  title: Text(
                    controller.isCloudSignedIn
                        ? '${s.authSignedInAs} · ${controller.activeMember.fullName}'
                        : s.cloudStatusTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    controller.isCloudSignedIn
                        ? s.cloudConnected
                        : controller.lastCloudError != null
                            ? 'Cloud error: ${controller.lastCloudError}'
                            : s.cloudDemoMode,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: SupabaseConfig.isConfigured &&
                          (controller.isCloudSignedIn ||
                              controller.lastCloudError != null)
                      ? IconButton(
                          tooltip: s.liveSyncNow,
                          icon: const Icon(Icons.sync_rounded,
                              color: AppColors.navy),
                          onPressed: () async {
                            await controller.refreshFromCloud();
                            if (!context.mounted) return;
                            final err = controller.lastCloudError;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor:
                                    err != null ? AppColors.crimson : null,
                                content: Text(err ?? s.syncedJustNow),
                              ),
                            );
                          },
                        )
                      : SupabaseConfig.isConfigured
                          ? TextButton(
                              onPressed: controller.leaveDemoToAuth,
                              child: Text(s.authSignIn),
                            )
                          : null,
                ),
                if (controller.isCloudSignedIn ||
                    controller.lastCloudError != null) ...[
                  const Divider(indent: 56),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded,
                        color: AppColors.crimson),
                    title: Text(
                      s.authSignOut,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.crimson,
                      ),
                    ),
                    onTap: controller.signOutToAuth,
                  ),
                ],
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.account_balance_outlined,
                      color: AppColors.navy),
                  title: Text(
                    s.myAccountsTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.accountsCountLabel(controller.settings.ownAccounts.length),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MyAccountsScreen(),
                    ),
                  ),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings_outlined,
                      color: AppColors.navy),
                  title: Text(
                    s.teamTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.teamSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TeamSettingsScreen(),
                    ),
                  ),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.telegram_rounded,
                      color: AppColors.navy),
                  title: Text(
                    s.approvalsTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.approvalsSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: controller.pendingReceipts.isNotEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.amber,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${controller.pendingReceipts.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : const Icon(Icons.chevron_right_rounded,
                          color: AppColors.inkMuted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ApprovalsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: s.settingsBusiness),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(labelText: s.businessName),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _daysCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            InputDecoration(labelText: s.defaultCreditDays),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _cashCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(labelText: s.openingCash),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveProfile,
                    child: Text(s.save),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: s.settingsData),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.download_rounded,
                      color: AppColors.navy),
                  title: Text(s.exportJson,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.exportJsonDesc,
                      style: const TextStyle(fontSize: 12)),
                  onTap: () async {
                    final json = controller.exportJsonBackup();
                    await Clipboard.setData(ClipboardData(text: json));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(s.backupCopied)));
                  },
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.science_outlined,
                      color: AppColors.amber),
                  title: Text(s.restoreDemo,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.restoreDemoDesc,
                      style: const TextStyle(fontSize: 12)),
                  onTap: () => _confirmAction(
                    title: s.confirmDemoTitle,
                    body: s.confirmDemoBody,
                    confirmLabel: s.restoreDemo,
                    color: AppColors.navy,
                    onConfirm: () async {
                      await controller.loadDemoData();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.demoLoaded)));
                    },
                  ),
                ),
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined,
                      color: AppColors.crimson),
                  title: Text(
                    s.clearAllData,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.crimson,
                    ),
                  ),
                  subtitle: Text(s.clearAllDesc,
                      style: const TextStyle(fontSize: 12)),
                  onTap: () => _confirmAction(
                    title: s.confirmClearTitle,
                    body: s.confirmClearBody,
                    confirmLabel: s.delete,
                    color: AppColors.crimson,
                    onConfirm: () async {
                      await controller.clearAllData();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.dataCleared)));
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: s.roadmapTitle),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RoadmapRow(
                  icon: Icons.check_circle_rounded,
                  color: AppColors.emerald,
                  text: s.phase1Done,
                  bold: true,
                ),
                const SizedBox(height: 10),
                _RoadmapRow(
                  icon: Icons.radio_button_checked_rounded,
                  color: AppColors.navy,
                  text: s.phase2Next,
                ),
                const SizedBox(height: 10),
                _RoadmapRow(
                  icon: Icons.radio_button_unchecked_rounded,
                  color: AppColors.inkMuted,
                  text: s.phase3Later,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoadmapRow extends StatelessWidget {
  const _RoadmapRow({
    required this.icon,
    required this.color,
    required this.text,
    this.bold = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: bold ? AppColors.ink : AppColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
