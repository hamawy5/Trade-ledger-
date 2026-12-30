import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/store_models.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/store_material_sheet.dart';
import '../widgets/store_voucher_detail_sheet.dart';
import '../widgets/store_voucher_sheet.dart';

class StoreOverviewScreen extends StatelessWidget {
  const StoreOverviewScreen({
    super.key,
    required this.onSwitchToLedger,
    required this.onOpenMaterialsTab,
    required this.onOpenMovementsTab,
  });

  final VoidCallback onSwitchToLedger;
  final ValueChanged<String> onOpenMaterialsTab;
  final VoidCallback onOpenMovementsTab;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;

    final materials = controller.storeMaterials;
    final inStock = controller.inStockMaterials.length;
    final lowStock = controller.lowStockMaterials;
    final finished = controller.finishedMaterials;
    final attention = [...finished, ...lowStock];
    final topMoved = controller.topMovedMaterials;
    final recentVouchers = controller.storeVouchers.take(4).toList();

    return Scaffold(
      backgroundColor: StoreColors.canvas,
      appBar: AppBar(
        backgroundColor: StoreColors.canvas,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.storeAppName,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: StoreColors.tealDark,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              s.storeSubtitle,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: StoreColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton.icon(
              onPressed: onSwitchToLedger,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.navy,
                backgroundColor: AppColors.navySoft,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 15),
              label: Text(
                s.ledgerSwitchLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const LanguageToggleButton(),
        ],
      ),
      body: RefreshIndicator(
        color: StoreColors.teal,
        onRefresh: () async {
          if (controller.isCloudSignedIn) {
            await controller.refreshFromCloud();
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            // Hero Warehouse Summary Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: StoreColors.teal,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: StoreColors.teal.withAlpha(46),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.warehouse_outlined,
                        color: Colors.white70,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.storeTotalItems,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withAlpha(205),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${materials.length}',
                    style: AppTextStyles.money.copyWith(
                      fontSize: 32,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(height: 1, color: Colors.white.withAlpha(36)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StoreHeroStat(
                          label: s.storeInStock,
                          value: '$inStock',
                          color: const Color(0xFF86EFAC),
                          onTap: () => onOpenMaterialsTab('in_stock'),
                        ),
                      ),
                      Expanded(
                        child: _StoreHeroStat(
                          label: s.storeLowStock,
                          value: '${lowStock.length}',
                          color: const Color(0xFFFCD34D),
                          onTap: () => onOpenMaterialsTab('low'),
                        ),
                      ),
                      Expanded(
                        child: _StoreHeroStat(
                          label: s.storeFinished,
                          value: '${finished.length}',
                          color: const Color(0xFFFCA5A5),
                          onTap: () => onOpenMaterialsTab('finished'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Primary IN / OUT Action Cards
            Row(
              children: [
                Expanded(
                  child: _StoreActionCard(
                    icon: Icons.south_west_rounded,
                    title: s.storeActionIn,
                    subtitle: s.storeNewMaterial,
                    accent: StoreColors.teal,
                    bg: StoreColors.tealSoft,
                    onTap: () => showStoreVoucherSheet(
                      context,
                      initialType: StoreMovementType.stockIn,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StoreActionCard(
                    icon: Icons.north_east_rounded,
                    title: s.storeActionOut,
                    subtitle: s.storeDefaultToShop,
                    accent: StoreColors.ochre,
                    bg: StoreColors.ochreSoft,
                    onTap: () => showStoreVoucherSheet(
                      context,
                      initialType: StoreMovementType.stockOut,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showStoreMaterialSheet(context),
                    icon: const Icon(Icons.add_box_outlined, size: 18),
                    label: Text(s.storeNewMaterial),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showStoreVoucherSheet(
                      context,
                      initialType: StoreMovementType.adjustment,
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: Text(s.storeActionAdjust),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Needs Attention (Finished & Low Stock — per-variant for grouped items!)
            Builder(builder: (_) {
              final alertItems = <({
                StoreMaterial mat,
                StoreVariant? variant,
                bool isFinished,
                double qty,
              })>[];
              for (final m in attention) {
                if (m.hasVariants) {
                  for (final v in m.variants) {
                    if (v.isFinished || v.isLowStock) {
                      alertItems.add((
                        mat: m,
                        variant: v,
                        isFinished: v.isFinished,
                        qty: v.currentQty,
                      ));
                    }
                  }
                } else {
                  alertItems.add((
                    mat: m,
                    variant: null,
                    isFinished: m.isFinished,
                    qty: m.currentQty,
                  ));
                }
              }
              alertItems.sort(
                (a, b) => a.isFinished == b.isFinished
                    ? 0
                    : (a.isFinished ? -1 : 1),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StoreSectionTitle(
                    title: s.storeNeedsAttention,
                    trailing: alertItems.isNotEmpty ? s.seeAll : null,
                    onTrailing: () => onOpenMaterialsTab('low'),
                  ),
                  const SizedBox(height: 8),
                  if (alertItems.isEmpty)
                    _StoreEmptyCard(
                      icon: Icons.check_circle_outline_rounded,
                      message: s.storeAllStockHealthy,
                    )
                  else
                    ...alertItems.take(5).map((alert) {
                      final mat = alert.mat;
                      final v = alert.variant;
                      final accentColor = alert.isFinished
                          ? StoreColors.terracotta
                          : StoreColors.ochre;
                      final softColor = alert.isFinished
                          ? StoreColors.terracottaSoft
                          : StoreColors.ochreSoft;
                      final title =
                          v != null ? '${mat.name} · ${v.label}' : mat.name;
                      final conv =
                          mat.formatConversionLine(alert.qty, variant: v);
                      final subtitle = conv.isNotEmpty
                          ? '${mat.formatStock(alert.qty, variant: v)} ($conv) · ${alert.isFinished ? s.storeFinished : s.storeLowStock}'
                          : '${mat.formatStock(alert.qty, variant: v)} ${s.storeLeftSuffix} · ${alert.isFinished ? s.storeFinished : s.storeLowStock}';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: StoreColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: accentColor.withAlpha(80)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: softColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                alert.isFinished
                                    ? Icons.remove_shopping_cart_outlined
                                    : Icons.warning_amber_rounded,
                                size: 19,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: StoreColors.ink,
                                    ),
                                  ),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: accentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => showStoreVoucherSheet(
                                context,
                                initialType: StoreMovementType.stockIn,
                                preselectedMaterialId: mat.id,
                                preselectedVariantId: v?.id,
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: StoreColors.teal,
                                minimumSize: const Size(0, 34),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(s.storeRestock),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              );
            }),
            if (topMoved.isNotEmpty) ...[
              const SizedBox(height: 16),
              _StoreSectionTitle(title: s.storeMostMoved),
              const SizedBox(height: 8),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: topMoved.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    final stat = topMoved[idx];
                    return Container(
                      width: 162,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: StoreColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: StoreColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            stat.material.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: StoreColors.ink,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '+${formatQty(stat.totalIn)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: StoreColors.teal,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '−${formatQty(stat.totalOut)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: StoreColors.ochre,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                stat.material.unit,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: StoreColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            stat.material.hasVariants
                                ? s.storeVariantCount(
                                    stat.material.variants.length,
                                  )
                                : '${stat.material.formatStock(stat.material.effectiveQty)} ${s.storeLeftSuffix}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: StoreColors.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 18),
            // Recent Vouchers
            _StoreSectionTitle(
              title: s.storeRecentVouchers,
              trailing: recentVouchers.isNotEmpty ? s.seeAll : null,
              onTrailing: onOpenMovementsTab,
            ),
            const SizedBox(height: 8),
            if (recentVouchers.isEmpty)
              _StoreEmptyCard(
                icon: Icons.receipt_long_outlined,
                message: s.storeNoVouchers,
              )
            else
              ...recentVouchers.map((v) {
                final isIn = v.type == StoreMovementType.stockIn;
                final isOut = v.type == StoreMovementType.stockOut;
                final color = isIn
                    ? StoreColors.teal
                    : isOut
                        ? StoreColors.ochre
                        : StoreColors.inkSecondary;
                final bg = isIn
                    ? StoreColors.tealSoft
                    : isOut
                        ? StoreColors.ochreSoft
                        : StoreColors.surfaceMuted;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: StoreColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => showStoreVoucherDetailSheet(context, v),
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StoreColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isIn
                                    ? Icons.south_west_rounded
                                    : isOut
                                        ? Icons.north_east_rounded
                                        : Icons.tune_rounded,
                                color: color,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${v.voucherNo} · ${s.storeItemsCount(v.itemCount)}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: StoreColors.ink,
                                    ),
                                  ),
                                  Text(
                                    [
                                      if (v.partyLabel.isNotEmpty)
                                        s.displayStorePartyLabel(v.partyLabel),
                                      AppFormatters.dayMonth(v.date),
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: StoreColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${isIn ? '+' : isOut ? '−' : ''}${formatQty(v.totalAbsQty)}',
                              style: AppTextStyles.money.copyWith(
                                fontSize: 15,
                                color: color,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: StoreColors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _StoreHeroStat extends StatelessWidget {
  const _StoreHeroStat({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.white.withAlpha(190),
              ),
            ),
            Text(
              value,
              style: AppTextStyles.money.copyWith(
                fontSize: 18,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreActionCard extends StatelessWidget {
  const _StoreActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: StoreColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withAlpha(90)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: StoreColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: StoreColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreSectionTitle extends StatelessWidget {
  const _StoreSectionTitle({
    required this.title,
    this.trailing,
    this.onTrailing,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: StoreColors.ink,
            ),
          ),
        ),
        if (trailing != null && onTrailing != null)
          TextButton(
            onPressed: onTrailing,
            style: TextButton.styleFrom(
              foregroundColor: StoreColors.teal,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              trailing!,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

class _StoreEmptyCard extends StatelessWidget {
  const _StoreEmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: StoreColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StoreColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: StoreColors.inkMuted, size: 26),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: StoreColors.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
