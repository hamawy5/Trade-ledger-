import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/approval_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';

class TeamSettingsScreen extends StatefulWidget {
  const TeamSettingsScreen({super.key});

  @override
  State<TeamSettingsScreen> createState() => _TeamSettingsScreenState();
}

class _TeamSettingsScreenState extends State<TeamSettingsScreen> {
  final _defaultLimitCtrl = TextEditingController();
  bool _synced = false;

  @override
  void dispose() {
    _defaultLimitCtrl.dispose();
    super.dispose();
  }

  Future<void> _showMemberDialog({TeamMember? existing}) async {
    final controller = context.read<LedgerController>();
    final s = controller.strings;
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final tgCtrl = TextEditingController(
      text: existing?.telegramUserId?.toString() ?? '',
    );
    final limitCtrl = TextEditingController(
      text: existing?.approvalLimitEtb?.toStringAsFixed(0) ?? '',
    );
    var role = existing?.role ?? UserRole.employee;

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
                  existing == null ? s.addTeamMember : existing.fullName,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                SegmentedButton<UserRole>(
                  segments: [
                    ButtonSegment(
                      value: UserRole.admin,
                      icon: const Icon(Icons.shield_outlined, size: 17),
                      label: Text(s.roleAdmin),
                    ),
                    ButtonSegment(
                      value: UserRole.employee,
                      icon: const Icon(Icons.person_outline_rounded, size: 17),
                      label: Text(s.roleEmployee),
                    ),
                  ],
                  selected: {role},
                  onSelectionChanged: (v) =>
                      setSheetState(() => role = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: s.fieldName),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tgCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: s.telegramIdLabel,
                    hintText: 'e.g. 100450339',
                    prefixIcon: const Icon(Icons.telegram_rounded),
                  ),
                ),
                if (role == UserRole.employee) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: s.customLimitLabel,
                      hintText: controller.settings.defaultEmployeeApprovalLimit
                          .toStringAsFixed(0),
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final rawTg =
                          tgCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
                      final tgId = rawTg.isEmpty ? null : int.tryParse(rawTg);
                      final customLimit =
                          double.tryParse(limitCtrl.text.replaceAll(',', '').trim());

                      String? err;
                      if (existing == null) {
                        await controller.addTeamMember(
                          fullName: name,
                          role: role,
                          approvalLimitEtb: customLimit,
                          telegramUserId: tgId,
                        );
                      } else {
                        err = await controller.updateTeamMember(
                          existing.copyWith(
                            fullName: name,
                            role: role,
                            approvalLimitEtb: customLimit,
                            clearCustomLimit:
                                role == UserRole.admin || customLimit == null,
                            telegramUserId: tgId,
                            clearTelegramId: tgId == null,
                          ),
                        );
                      }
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
                      if (!mounted) return;
                      final msg = controller.isCloudSignedIn
                          ? s.memberSaved
                          : '${s.memberSaved} (Local / Demo only — not synced to Supabase)';
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(msg)),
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
    final defaultLimit = controller.settings.defaultEmployeeApprovalLimit;
    if (!_synced) {
      _defaultLimitCtrl.text = defaultLimit.toStringAsFixed(0);
      _synced = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.teamTitle),
        actions: [
          if (!controller.isCloudSignedIn)
            IconButton(
              tooltip: s.addTeamMember,
              onPressed: () => _showMemberDialog(),
              icon: const Icon(Icons.person_add_alt_1_rounded),
            ),
          const LanguageToggleButton(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // Live Supabase Sync Status Banner
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: controller.isCloudSignedIn
                  ? AppColors.emeraldSoft
                  : AppColors.amberSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (controller.isCloudSignedIn
                        ? AppColors.emerald
                        : AppColors.amber)
                    .withAlpha(90),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  controller.isCloudSignedIn
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  size: 18,
                  color: controller.isCloudSignedIn
                      ? AppColors.emerald
                      : AppColors.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    controller.isCloudSignedIn
                        ? s.cloudConnected
                        : (controller.lastCloudError != null
                            ? 'Cloud error: ${controller.lastCloudError}'
                            : s.cloudDemoMode),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: controller.isCloudSignedIn
                          ? AppColors.emerald
                          : AppColors.amber,
                    ),
                  ),
                ),
                if (!controller.isCloudSignedIn)
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      controller.leaveDemoToAuth();
                    },
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(s.authSignIn),
                  ),
              ],
            ),
          ),
          // Invite Admins & Employees Card (Cloud Join Code)
          if (controller.isCloudSignedIn) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.navy.withAlpha(65)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.navySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.group_add_outlined,
                          size: 18,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.inviteTeamTitle,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              s.inviteTeamDesc,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (controller.settings.inviteCode.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.amberSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        s.inviteMigrationNeeded,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.amber,
                        ),
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.joinCodeLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                SelectableText(
                                  controller.settings.inviteCode,
                                  style: AppTextStyles.money.copyWith(
                                    fontSize: 22,
                                    color: AppColors.navy,
                                    letterSpacing: 3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text: controller.settings.inviteCode,
                                ),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.copied)),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.navy,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: Text(s.copy),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${s.inviteStep1}\n${s.inviteStep2}\n${s.inviteStep3}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSecondary,
                        height: 1.45,
                      ),
                    ),
                    if (controller.activeMember.isAdmin) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            final res = await controller.regenerateInviteCode();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor:
                                    res.error != null ? AppColors.crimson : null,
                                content: Text(res.error ?? s.codeRegenerated),
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(s.regenerateCode),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
          // Default Employee Approval Limit Card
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
                  s.defaultLimitLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _defaultLimitCtrl,
                        keyboardType: TextInputType.number,
                        style: AppTextStyles.money.copyWith(fontSize: 16),
                        decoration: const InputDecoration(
                          suffixText: 'ETB',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () async {
                        final val = double.tryParse(
                              _defaultLimitCtrl.text.replaceAll(',', '').trim(),
                            ) ??
                            defaultLimit;
                        final err =
                            await controller.updateDefaultEmployeeLimit(val);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor:
                                err != null ? AppColors.crimson : null,
                            content: Text(err ?? s.settingsSaved),
                          ),
                        );
                      },
                      child: Text(s.save),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: s.teamTitle,
            trailingLabel:
                controller.isCloudSignedIn ? null : s.addTeamMember,
            onTrailingTap:
                controller.isCloudSignedIn ? null : () => _showMemberDialog(),
          ),
          const SizedBox(height: 8),
          ...controller.teamMembers.map((member) {
            final isActive = member.id == controller.activeMember.id;
            final limitText = member.isAdmin
                ? s.unlimitedApproval
                : s.limitLabel(
                    AppFormatters.etb(member.effectiveLimit(defaultLimit)),
                  );

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive ? AppColors.navy : AppColors.border,
                    width: isActive ? 1.4 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InitialsAvatar(
                          name: member.fullName,
                          isImporter: member.isAdmin,
                          radius: 19,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member.fullName,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${member.isAdmin ? s.roleAdmin : s.roleEmployee} · $limitText',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: member.isAdmin
                                      ? AppColors.navy
                                      : AppColors.amber,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: s.edit,
                          onPressed: () => _showMemberDialog(existing: member),
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.telegram_rounded,
                            size: 15, color: AppColors.inkMuted),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            member.telegramUserId != null
                                ? 'ID: ${member.telegramUserId}'
                                : '—',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        if (isActive)
                          StatusBadge(
                            label: s.activeUserBanner,
                            color: AppColors.emerald,
                            background: AppColors.emeraldSoft,
                            icon: Icons.check_circle_outline_rounded,
                          )
                        else
                          TextButton(
                            onPressed: () =>
                                controller.setActiveMember(member.id),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(s.activeUserBanner),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
