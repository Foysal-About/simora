import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import 'admin_common.dart';
import 'admin_orders.dart';

class AdminPaymentsSection extends StatefulWidget {
  const AdminPaymentsSection({super.key});

  @override
  State<AdminPaymentsSection> createState() => _AdminPaymentsSectionState();
}

class _AdminPaymentsSectionState extends State<AdminPaymentsSection> {
  String _filter = 'all';

  bool _match(Transaction t) => switch (_filter) {
        'payments' => t.type == TxnType.payment && t.status == TxnStatus.success,
        'refunds' => t.type == TxnType.refund,
        'failed' => t.status == TxnStatus.failed,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final ctl = context.watch<OrdersController>();
    final all = ctl.transactions;
    final collected = all.where((t) => t.type == TxnType.payment && t.status == TxnStatus.success).fold(0, (s, t) => s + t.amount);
    final refunded = all.where((t) => t.type == TxnType.refund && t.status == TxnStatus.success).fold(0, (s, t) => s + t.amount);
    final failed = all.where((t) => t.status == TxnStatus.failed).length;
    final pendingCod = ctl.orders.where((o) => o.paymentStatus == PaymentStatus.pending && o.status.isActive).fold(0, (s, o) => s + o.total);
    final list = all.where(_match).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.sm),
        child: Row(children: [
          Expanded(child: StatTile(label: 'Collected', value: money(collected), icon: LucideIcons.banknote, color: context.colors.success)),
          const SizedBox(width: Gap.sm),
          Expanded(child: StatTile(label: 'Refunded', value: money(refunded), icon: LucideIcons.rotateCcw, color: context.colors.warning)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
        child: Row(children: [
          Expanded(child: StatTile(label: 'COD pending', value: money(pendingCod), icon: LucideIcons.truck)),
          const SizedBox(width: Gap.sm),
          Expanded(child: StatTile(label: 'Failed attempts', value: '$failed', icon: LucideIcons.circleAlert, color: context.scheme.error)),
        ]),
      ),
      FilterChips<String>(
        values: const ['all', 'payments', 'refunds', 'failed'],
        selected: _filter,
        label: (v) => '${v[0].toUpperCase()}${v.substring(1)}',
        onSelected: (v) => setState(() => _filter = v),
      ),
      Expanded(
        child: list.isEmpty
            ? const EmptyState(icon: LucideIcons.wallet, title: 'No transactions', message: 'Simulated payments and refunds will appear here.')
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: Gap.xxl),
                itemCount: list.length,
                itemBuilder: (_, i) => _TxnTile(list[i]),
              ),
      ),
    ]);
  }
}

class _TxnTile extends StatelessWidget {
  final Transaction t;
  const _TxnTile(this.t);

  @override
  Widget build(BuildContext context) {
    final refund = t.type == TxnType.refund;
    final failed = t.status == TxnStatus.failed;
    final color = failed ? context.scheme.error : (refund ? context.colors.warning : context.colors.success);
    return ListTile(
      onTap: () => showAppSheet(context, builder: (_) => _TxnDetail(t)),
      leading: CircleAvatar(backgroundColor: color.withValues(alpha: .12), child: Icon(paymentIcon(t.method), size: 18, color: color)),
      title: Text('${refund ? 'Refund' : 'Payment'} · ${t.method.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${t.orderId ?? 'No order'} · ${dateTime(t.at)}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('${refund ? '-' : ''}${money(t.amount)}',
              style: context.text.titleSmall?.copyWith(color: failed ? context.colors.muted : null, decoration: failed ? TextDecoration.lineThrough : null)),
          if (failed) Text('Failed', style: TextStyle(fontSize: 11, color: color)),
        ],
      ),
    );
  }
}

class _TxnDetail extends StatelessWidget {
  final Transaction t;
  const _TxnDetail(this.t);

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthController>().userById(t.userId);
    final orders = context.watch<OrdersController>();
    final order = t.orderId == null ? null : orders.byId(t.orderId!);
    return AdminGuard(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.type == TxnType.refund ? 'Refund' : 'Payment', style: context.text.titleMedium),
            const SizedBox(height: Gap.md),
            KV('Amount', money(t.amount), bold: true),
            KV('Status', t.status.name),
            KV('Method', t.method.label),
            if (t.detail.isNotEmpty) KV('Detail', t.detail),
            KV('Reference', t.reference),
            KV('Date', dateTime(t.at)),
            KV('Customer', user?.name ?? 'Unknown'),
            KV('Order', t.orderId ?? '—'),
            const SizedBox(height: Gap.lg),
            if (order != null) ...[
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  push(context, AdminOrderDetailScreen(orderId: order.id));
                },
                child: const Text('Open order'),
              ),
              if (order.paymentStatus == PaymentStatus.paid) ...[
                const SizedBox(height: Gap.sm),
                FilledButton(
                  onPressed: () async {
                    final ok = await confirm(context, title: 'Refund ${money(order.total)}?', message: 'Records a simulated refund for ${order.id}.', confirmLabel: 'Refund');
                    if (!ok || !context.mounted) return;
                    String? err;
                    if (adminRun(context, () => err = orders.refund(order.id))) {
                      toast(context, err ?? 'Refund issued');
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Refund order'),
                ),
              ],
            ],
            const SizedBox(height: Gap.md),
            const SimulatedNote('Simulated transaction. No real money moved.', margin: EdgeInsets.zero),
          ]),
        ),
      ),
    );
  }
}
