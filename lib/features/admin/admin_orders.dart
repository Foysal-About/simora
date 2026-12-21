import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';

class AdminOrdersSection extends StatefulWidget {
  const AdminOrdersSection({super.key});

  @override
  State<AdminOrdersSection> createState() => _AdminOrdersSectionState();
}

class _AdminOrdersSectionState extends State<AdminOrdersSection> {
  String _q = '';
  String _filter = 'all';

  static final _filters = ['all', 'active', ...OrderStatus.values.map((s) => s.name)];

  String _label(String f) => switch (f) {
        'all' => 'All',
        'active' => 'Active',
        _ => OrderStatus.values.byName(f).label,
      };

  bool _match(Order o) {
    if (_filter == 'active' && !o.status.isActive) return false;
    if (_filter != 'all' && _filter != 'active' && o.status.name != _filter) return false;
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return o.id.toLowerCase().contains(q) || o.trackingId.toLowerCase().contains(q) || o.customerName.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersController>();
    final list = orders.orders.where(_match).toList();
    return Column(
      children: [
        AdminSearch(hint: 'Order no., tracking ID or customer', onChanged: (v) => setState(() => _q = v)),
        FilterChips<String>(values: _filters, selected: _filter, label: _label, onSelected: (f) => setState(() => _filter = f)),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xs),
          child: Align(alignment: Alignment.centerLeft, child: Text('${list.length} orders', style: context.text.bodySmall)),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(icon: LucideIcons.package, title: 'No orders', message: 'No orders match your search or filter.')
              : RefreshIndicator(
                  onRefresh: () async => orders.tick(),
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: Gap.xxl),
                    itemCount: list.length,
                    itemBuilder: (_, i) => AdminOrderTile(list[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

class AdminOrderTile extends StatelessWidget {
  final Order order;
  const AdminOrderTile(this.order, {super.key});

  @override
  Widget build(BuildContext context) {
    final o = order;
    return ListTile(
      onTap: () => push(context, AdminOrderDetailScreen(orderId: o.id)),
      leading: CircleAvatar(
        backgroundColor: statusColor(context, o.status).withValues(alpha: .12),
        child: Icon(statusIcon(o.status), size: 18, color: statusColor(context, o.status)),
      ),
      title: Row(children: [
        Flexible(child: Text(o.id, style: context.text.titleSmall, overflow: TextOverflow.ellipsis)),
        if (o.paused) ...[const SizedBox(width: 6), Icon(LucideIcons.pause, size: 14, color: context.colors.warning)],
      ]),
      subtitle: Text('${o.customerName} · ${o.itemCount} items · ${ago(o.placedAt)}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(money(o.total), style: context.text.titleSmall),
          const SizedBox(height: 4),
          StatusChip(o.status),
        ],
      ),
    );
  }
}

class AdminOrderDetailScreen extends StatelessWidget {
  final String orderId;
  const AdminOrderDetailScreen({super.key, required this.orderId});

  Future<void> _setStatus(BuildContext context, Order o) async {
    final s = await showAppSheet<OrderStatus>(
      context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              child: Text('Set status manually', style: c.text.titleMedium),
            ),
            for (final s in OrderStatus.values)
              ListTile(
                leading: Icon(statusIcon(s), size: 20, color: statusColor(c, s)),
                title: Text(s.label),
                trailing: s == o.status ? const Icon(LucideIcons.check, size: 18) : null,
                enabled: s != o.status,
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (s == null || !context.mounted) return;
    final note = await _askNote(context, 'Note for ${s.label}', 'Shown on the customer timeline (optional)');
    if (note == null || !context.mounted) return;
    adminRun(context, () => context.read<OrdersController>().setStatus(o.id, s, note: note), success: 'Status set to ${s.label}');
  }

  Future<String?> _askNote(BuildContext context, String title, String hint) {
    final ctl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctl, autofocus: true, decoration: InputDecoration(hintText: hint), maxLines: 2, minLines: 1),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Apply')),
        ],
      ),
    );
  }

  Future<void> _cancel(BuildContext context, Order o) async {
    final r = await pickReason(context, 'Cancel order ${o.id}', [
      'Out of stock',
      'Suspected fraud',
      'Customer requested by phone',
      'Address not serviceable',
      'Pricing error',
    ]);
    if (r == null || !context.mounted) return;
    final err = context.read<OrdersController>().cancel(o.id, r, byAdmin: true);
    toast(context, err ?? 'Order cancelled${o.paymentStatus == PaymentStatus.refunded ? ' and refunded' : ''}');
  }

  Future<void> _refund(BuildContext context, Order o) async {
    final ok = await confirm(context,
        title: 'Refund ${money(o.total)}?',
        message: 'A simulated refund to ${o.payment.label} will be recorded and the customer notified.',
        confirmLabel: 'Refund');
    if (!ok || !context.mounted) return;
    String? err;
    if (adminRun(context, () => err = context.read<OrdersController>().refund(o.id))) {
      toast(context, err ?? 'Refund issued');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctl = context.watch<OrdersController>();
    final o = ctl.byId(orderId);
    if (o == null) {
      return const AdminPage(title: 'Order', body: EmptyState(icon: LucideIcons.package, title: 'Order not found', message: 'It may have been removed by a data reset.'));
    }
    final next = ctl.nextStepAt(o);
    final automatic = !o.status.isFinal || o.status == OrderStatus.returned;
    return AdminPage(
      title: o.id,
      body: ListView(
        padding: const EdgeInsets.only(bottom: Gap.xxl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 0),
            child: Wrap(spacing: Gap.sm, runSpacing: Gap.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusChip(o.status),
              Pill(o.paymentStatus.name.toUpperCase(),
                  color: switch (o.paymentStatus) {
                    PaymentStatus.paid => context.colors.success,
                    PaymentStatus.pending => context.colors.muted,
                    PaymentStatus.failed => context.scheme.error,
                    PaymentStatus.refunded => context.colors.warning,
                  }),
              if (o.paused) Pill('Automation paused', color: context.colors.warning, icon: LucideIcons.pause),
              Text('Placed ${dateTime(o.placedAt)}', style: context.text.bodySmall),
            ]),
          ),
          const AdminLabel('Automation'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(LucideIcons.timer, size: 18, color: context.colors.muted),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(
                    next != null
                        ? 'Next step ${next.isBefore(DateTime.now()) ? 'due now' : 'at ${timeOnly(next)} (${durationLabel(next.difference(DateTime.now()))})'}'
                        : o.paused
                            ? 'Paused for this order'
                            : ctl.config.paused && automatic
                                ? 'Paused globally'
                                : 'No further automatic steps',
                  ),
                ),
              ]),
              if (o.status.isActive) ...[
                const SizedBox(height: Gap.sm),
                Text('Estimated delivery ${dateTime(ctl.eta(o))}', style: context.text.bodySmall),
              ],
              const Divider(height: Gap.xl),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pause automation for this order'),
                subtitle: Text(o.paused ? 'Order is frozen at its current status' : 'Order advances on the configured schedule'),
                value: o.paused,
                onChanged: automatic ? (v) => adminRun(context, () => ctl.setOrderPaused(o.id, v)) : null,
              ),
            ]),
          ),
          const AdminLabel('Actions'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
              OutlinedButton.icon(onPressed: () => _setStatus(context, o), icon: const Icon(LucideIcons.squarePen, size: 18), label: const Text('Set status')),
              if (!o.status.isFinal)
                OutlinedButton.icon(
                  onPressed: () => _cancel(context, o),
                  style: OutlinedButton.styleFrom(foregroundColor: context.scheme.error),
                  icon: const Icon(LucideIcons.x, size: 18),
                  label: const Text('Cancel order'),
                ),
              if (o.paymentStatus == PaymentStatus.pending)
                OutlinedButton.icon(
                  onPressed: () => adminRun(context, () => ctl.markPaid(o.id), success: 'Marked as paid'),
                  icon: const Icon(LucideIcons.banknote, size: 18),
                  label: const Text('Mark paid'),
                ),
              if (o.paymentStatus == PaymentStatus.paid)
                OutlinedButton.icon(onPressed: () => _refund(context, o), icon: const Icon(LucideIcons.rotateCcw, size: 18), label: const Text('Refund')),
            ]),
          ),
          const AdminLabel('Customer & delivery'),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.address.name, style: context.text.titleSmall),
              const SizedBox(height: 2),
              Text('${o.address.phone}\n${o.address.full}', style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
              const Divider(height: Gap.xl),
              KV('Delivery', '${o.delivery.label} (${o.delivery.eta})'),
              KV('Tracking ID', o.trackingId),
              KV('Courier', o.courier.company),
              KV('Rider', '${o.courier.rider} · ${o.courier.phone}'),
              KV('Hub', o.courier.hub),
              KV('Delivery OTP', o.deliveryOtp),
              if (o.failedAttempts > 0) KV('Failed attempts', '${o.failedAttempts}'),
              if (o.cancelReason != null) KV('Cancel reason', o.cancelReason!),
              if (o.returnReason != null) KV('Return reason', o.returnReason!),
            ]),
          ),
          const AdminLabel('Items'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: Gap.sm),
            child: Column(children: [
              for (final i in o.items)
                ListTile(
                  leading: AppImage(i.image, width: 44, height: 44, radius: Gap.radiusSm),
                  title: Text(i.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${i.variant.isEmpty ? '' : '${i.variant} · '}${money(i.unitPrice)} × ${i.qty}'),
                  trailing: Text(money(i.total), style: context.text.titleSmall),
                ),
            ]),
          ),
          const AdminLabel('Payment'),
          Panel(
            child: Column(children: [
              KV('Method', o.payment.label),
              KV('Subtotal', money(o.subtotal)),
              if (o.discount > 0) KV('Discount${o.couponCode != null ? ' (${o.couponCode})' : ''}', '-${money(o.discount)}', valueColor: context.colors.success),
              if (o.pointsUsed > 0) KV('Points redeemed', '-${money(o.pointsUsed)}', valueColor: context.colors.success),
              KV('Shipping', o.shipping == 0 ? 'Free' : money(o.shipping)),
              const Divider(height: Gap.lg),
              KV('Total', money(o.total), bold: true),
              if (o.pointsEarned > 0) KV('Points earned', '+${o.pointsEarned} pts', valueColor: context.colors.success),
            ]),
          ),
          const AdminLabel('Timeline'),
          Panel(
            child: Column(children: [
              for (final e in o.history.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(statusIcon(e.status), size: 18, color: statusColor(context, e.status)),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.status.label, style: context.text.titleSmall),
                        if (e.note.isNotEmpty) Text(e.note, style: context.text.bodySmall),
                      ]),
                    ),
                    Text(dateTime(e.at), style: context.text.bodySmall),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: Gap.lg),
          const SimulatedNote('Courier, rider, OTP and payments are simulated. No real deliveries or money are involved.'),
        ],
      ),
    );
  }
}
