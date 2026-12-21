import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';
import 'admin_orders.dart';
import 'admin_shell.dart';

/// Orders that count toward revenue.
bool countsAsSale(Order o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.refunded;

class AdminDashboard extends StatelessWidget {
  final ValueChanged<AdminSection> onGo;
  const AdminDashboard({super.key, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final ordersCtl = context.watch<OrdersController>();
    final auth = context.watch<AuthController>();
    final customers = auth.customers.length;
    final pointsOutstanding = auth.customers.fold(0, (s, u) => s + u.points);
    final catalog = context.read<CatalogController>();
    final orders = ordersCtl.orders;
    final sales = orders.where(countsAsSale).toList();
    final revenue = sales.fold(0, (s, o) => s + o.total);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final ordersToday = orders.where((o) => !o.placedAt.isBefore(today)).length;
    final active = orders.where((o) => o.status.isActive).length;
    final refunds = ordersCtl.transactions
        .where((t) => t.type == TxnType.refund && t.status == TxnStatus.success)
        .fold(0, (s, t) => s + t.amount);

    // 14-day revenue, oldest first.
    final days = [for (var i = 13; i >= 0; i--) today.subtract(Duration(days: i))];
    final perDay = [
      for (final d in days)
        sales.where((o) => !o.placedAt.isBefore(d) && o.placedAt.isBefore(d.add(const Duration(days: 1)))).fold(0, (s, o) => s + o.total),
    ];

    final byStatus = <OrderStatus, int>{};
    for (final o in orders) {
      byStatus[o.status] = (byStatus[o.status] ?? 0) + 1;
    }

    final units = <String, (String, int)>{};
    for (final o in sales) {
      for (final i in o.items) {
        final cur = units[i.productId];
        units[i.productId] = (i.title, (cur?.$2 ?? 0) + i.qty);
      }
    }
    final top = units.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    final pointsRedeemed = sales.fold(0, (s, o) => s + o.pointsUsed);

    // Gross item revenue per category (before order-level discounts).
    final byCategory = <String, int>{};
    for (final o in sales) {
      for (final i in o.items) {
        final c = catalog.byId(i.productId)?.categoryId ?? 'other';
        byCategory[c] = (byCategory[c] ?? 0) + i.total;
      }
    }
    final catRows = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final byMethod = <PaymentMethod, int>{};
    for (final o in sales) {
      byMethod[o.payment] = (byMethod[o.payment] ?? 0) + 1;
    }

    final cols = MediaQuery.sizeOf(context).width >= 600 ? 3 : 2;

    return RefreshIndicator(
      onRefresh: () async => ordersCtl.tick(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: Gap.xxl),
        children: [
          if (ordersCtl.config.paused)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 0),
              child: Panel(
                margin: EdgeInsets.zero,
                color: context.colors.warning.withValues(alpha: .08),
                onTap: () => onGo(AdminSection.delivery),
                child: Row(children: [
                  Icon(LucideIcons.pause, size: 18, color: context.colors.warning),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text('Delivery automation is paused', style: TextStyle(color: context.colors.warning, fontWeight: FontWeight.w600))),
                  Icon(LucideIcons.chevronRight, size: 16, color: context.colors.warning),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
            child: GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // Height from text scale, not aspect ratio, so large system text never clips.
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: Gap.md,
                crossAxisSpacing: Gap.md,
                mainAxisExtent: 40 + 46 * MediaQuery.textScalerOf(context).scale(1),
              ),
              children: [
                StatTile(label: 'Revenue', value: money(revenue), icon: LucideIcons.banknote, color: context.colors.success),
                StatTile(label: 'Orders today', value: '$ordersToday', icon: LucideIcons.receipt),
                StatTile(label: 'Avg. order value', value: money(sales.isEmpty ? 0 : revenue / sales.length), icon: LucideIcons.chartColumn),
                StatTile(label: 'Active deliveries', value: '$active', icon: LucideIcons.truck, color: context.colors.info),
                StatTile(label: 'Customers', value: '$customers', icon: LucideIcons.users),
                StatTile(label: 'Refunded', value: money(refunds), icon: LucideIcons.rotateCcw, color: context.colors.warning),
                StatTile(label: 'Points outstanding', value: '$pointsOutstanding', icon: LucideIcons.award, color: context.colors.warning),
                StatTile(label: 'Points redeemed', value: '$pointsRedeemed', icon: LucideIcons.ticketPercent),
              ],
            ),
          ),
          const SectionHeader('Revenue', subtitle: 'Last 14 days · excludes cancelled & refunded'),
          Panel(child: RevenueBars(days: days, values: perDay)),
          SectionHeader('Orders by status', subtitle: '${orders.length} orders total', actionLabel: 'Orders', onAction: () => onGo(AdminSection.orders)),
          Panel(
            child: byStatus.isEmpty
                ? const Text('No orders yet')
                : Column(children: [
                    for (final s in OrderStatus.values)
                      if (byStatus[s] != null)
                        HBar(label: s.label, value: byStatus[s]!, max: byStatus.values.reduce((a, b) => a > b ? a : b), color: statusColor(context, s)),
                  ]),
          ),
          const SectionHeader('Revenue by category', subtitle: 'Item value, before order discounts'),
          Panel(
            child: catRows.isEmpty
                ? const Text('No sales yet')
                : Column(children: [
                    for (final e in catRows.take(6))
                      HBar(
                        label: catalog.categoryById(e.key)?.name ?? 'Other',
                        value: e.value,
                        max: catRows.first.value,
                        color: context.scheme.primary,
                        valueLabel: money(e.value),
                      ),
                  ]),
          ),
          const SectionHeader('Top products', subtitle: 'By units sold'),
          Panel(
            child: top.isEmpty
                ? const Text('No sales yet')
                : Column(children: [
                    for (final (i, t) in top.take(5).indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          SizedBox(width: 22, child: Text('${i + 1}', style: context.text.bodySmall)),
                          Expanded(child: Text(t.$1, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: Gap.sm),
                          Text('${t.$2} units', style: context.text.titleSmall),
                        ]),
                      ),
                  ]),
          ),
          const SectionHeader('Payment methods', subtitle: 'Share of completed & active orders'),
          Panel(
            child: byMethod.isEmpty
                ? const Text('No payments yet')
                : Column(children: [
                    for (final m in PaymentMethod.values)
                      HBar(
                        label: m.label,
                        value: byMethod[m] ?? 0,
                        max: sales.length,
                        color: context.scheme.primary,
                        suffix: ' · ${sales.isEmpty ? 0 : ((byMethod[m] ?? 0) * 100 / sales.length).round()}%',
                      ),
                  ]),
          ),
          SectionHeader('Recent orders', actionLabel: 'See all', onAction: () => onGo(AdminSection.orders)),
          for (final o in orders.take(5)) AdminOrderTile(o),
        ],
      ),
    );
  }
}

/// Vertical bar chart: one bar per day, value on hover/long-press.
class RevenueBars extends StatelessWidget {
  final List<DateTime> days;
  final List<int> values;
  const RevenueBars({super.key, required this.days, required this.values});

  @override
  Widget build(BuildContext context) {
    final max = values.fold(0, (m, v) => v > m ? v : m);
    final total = values.fold(0, (s, v) => s + v);
    final fmt = DateFormat('d MMM');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(money(total), style: context.text.titleLarge),
        Text('Peak ${money(max)} / day', style: context.text.bodySmall),
        const SizedBox(height: Gap.lg),
        SizedBox(
          height: 120,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Tooltip(
                    message: '${fmt.format(days[i])}: ${money(values[i])}',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: max == 0 ? .02 : (values[i] / max).clamp(.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: i == values.length - 1 ? context.colors.sale : context.scheme.primary,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text(fmt.format(days.first), style: context.text.bodySmall),
          const Spacer(),
          Text('Today', style: context.text.bodySmall),
        ]),
      ],
    );
  }
}

/// Labeled horizontal bar.
class HBar extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final Color color;
  final String suffix;
  final String? valueLabel; // overrides "$value$suffix", e.g. money
  const HBar({super.key, required this.label, required this.value, required this.max, required this.color, this.suffix = '', this.valueLabel});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(label, style: context.text.bodyMedium, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: Gap.sm),
              Text(valueLabel ?? '$value$suffix', style: context.text.titleSmall),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : value / max,
                minHeight: 6,
                color: color,
                backgroundColor: context.colors.subtle,
              ),
            ),
          ],
        ),
      );
}
