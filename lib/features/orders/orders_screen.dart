import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/orders_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import 'order_detail_screen.dart';
import 'order_widgets.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  static bool _isActive(Order o) =>
      OrderStatus.journey.contains(o.status) && o.status != OrderStatus.delivered || o.status == OrderStatus.deliveryFailed;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().current;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Orders')),
        body: EmptyState(
          icon: LucideIcons.package,
          title: 'Sign in to see your orders',
          message: 'Track deliveries, download invoices and reorder in one tap.',
          actionLabel: 'Sign in',
          onAction: () => ensureSignedIn(context),
        ),
      );
    }
    final all = context.watch<OrdersController>().forUser(user.id);
    final active = all.where(_isActive).toList();
    final delivered = all.where((o) => o.status == OrderStatus.delivered).toList();
    final closed = all.where((o) => !_isActive(o) && o.status != OrderStatus.delivered).toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Orders'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: context.colors.border,
            indicatorColor: context.scheme.primary,
            labelColor: context.scheme.onSurface,
            unselectedLabelColor: context.colors.muted,
            labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            tabs: [
              Tab(text: 'Active (${active.length})'),
              Tab(text: 'Delivered (${delivered.length})'),
              const Tab(text: 'Cancelled & Returns'),
            ],
          ),
        ),
        body: TabBarView(children: [
          _OrderList(
            orders: active,
            empty: const ('No active orders', 'Orders on their way will show up here.'),
          ),
          _OrderList(
            orders: delivered,
            empty: const ('No delivered orders yet', 'Completed orders will appear here.'),
          ),
          _OrderList(
            orders: closed,
            empty: const ('Nothing here', 'Cancelled, returned and refunded orders appear here.'),
          ),
        ]),
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  final List<Order> orders;
  final (String, String) empty;
  const _OrderList({required this.orders, required this.empty});

  Future<void> _refresh(BuildContext context) async {
    context.read<OrdersController>().tick();
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: orders.isEmpty
          ? LayoutBuilder(
              builder: (c, box) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: box.maxHeight,
                    child: EmptyState(
                      icon: LucideIcons.package,
                      title: empty.$1,
                      message: empty.$2,
                      actionLabel: 'Start shopping',
                      onAction: () => context.read<ShellTab>().go(ShellTab.home),
                    ),
                  ),
                ],
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(0, Gap.lg, 0, Gap.lg + MediaQuery.paddingOf(context).bottom),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
              itemBuilder: (c, i) => _OrderCard(orders[i]),
            ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Order o;
  const _OrderCard(this.o);

  @override
  Widget build(BuildContext context) {
    final orders = context.read<OrdersController>();
    final active = OrdersScreen._isActive(o);
    final thumbs = o.items.take(3).toList();
    return Panel(
      onTap: () => push(context, OrderDetailScreen(orderId: o.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.id, style: context.text.titleSmall),
                Text(dateTime(o.placedAt), style: context.text.bodySmall),
              ]),
            ),
            StatusChip(o.status),
          ]),
          const SizedBox(height: Gap.md),
          Row(children: [
            for (final i in thumbs)
              Padding(padding: const EdgeInsets.only(right: Gap.sm), child: AppImage(i.image, width: 52, height: 52, radius: Gap.radiusSm)),
            if (o.items.length > 3)
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: context.colors.subtle, borderRadius: BorderRadius.circular(Gap.radiusSm)),
                child: Text('+${o.items.length - 3}', style: context.text.titleSmall),
              ),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(o.total), style: context.text.titleSmall),
              Text('${o.itemCount} item${o.itemCount > 1 ? 's' : ''}', style: context.text.bodySmall),
            ]),
          ]),
          if (active) ...[
            const SizedBox(height: Gap.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: journeyProgress(o),
                minHeight: 5,
                backgroundColor: context.colors.subtle,
                color: statusColor(context, o.status),
              ),
            ),
            const SizedBox(height: Gap.sm),
            SecondTicker(
              builder: (c) => Row(children: [
                Icon(LucideIcons.clock, size: 13, color: context.colors.muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    [nextUpdateLabel(orders, o), 'ETA ${dateTime(orders.eta(o))}'].whereType<String>().join(' · '),
                    style: context.text.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ),
          ],
          if (o.status == OrderStatus.delivered) ...[
            const SizedBox(height: Gap.sm),
            Text('Delivered ${dateTime(o.timeOf(OrderStatus.delivered)!)}', style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}
