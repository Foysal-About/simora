import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';

enum _Filter { all, payments, refunds, failed }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  _Filter _filter = _Filter.all;

  bool _matches(Transaction t) => switch (_filter) {
        _Filter.all => true,
        _Filter.payments => t.type == TxnType.payment && t.status != TxnStatus.failed,
        _Filter.refunds => t.type == TxnType.refund,
        _Filter.failed => t.status == TxnStatus.failed,
      };

  @override
  Widget build(BuildContext context) {
    final userId = context.select<AuthController, String?>((a) => a.current?.id);
    final all = context.watch<OrdersController>().transactionsFor(userId);
    final list = all.where(_matches).toList();
    final paid = all.where((t) => t.type == TxnType.payment && t.status == TxnStatus.success).fold(0, (s, t) => s + t.amount);
    final refunded = all.where((t) => t.type == TxnType.refund && t.status == TxnStatus.success).fold(0, (s, t) => s + t.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Payment history')),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: Gap.sm),
              child: SimulatedNote('All payments and refunds are simulated. No real money was charged.'),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
              child: Row(
                children: [
                  Expanded(child: _Stat(label: 'Total paid', value: money(paid))),
                  const SizedBox(width: Gap.md),
                  Expanded(child: _Stat(label: 'Refunded', value: money(refunded), color: context.colors.success)),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
                children: [
                  for (final f in _Filter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: Gap.sm),
                      child: ChoiceChip(
                        label: Text(switch (f) {
                          _Filter.all => 'All',
                          _Filter.payments => 'Payments',
                          _Filter.refunds => 'Refunds',
                          _Filter.failed => 'Failed',
                        }),
                        selected: _filter == f,
                        showCheckmark: false,
                        onSelected: (_) {
                          haptic(context);
                          setState(() => _filter = f);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: LucideIcons.receipt,
                title: all.isEmpty ? 'No transactions yet' : 'Nothing here',
                message: all.isEmpty ? 'Payments and refunds for your orders will show up here.' : 'No transactions match this filter.',
              ),
            )
          else
            SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(indent: 72),
              itemBuilder: (c, i) => _TxnTile(list[i]),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: Gap.xxl)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color? color;
  const _Stat({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) => Panel(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: context.text.bodySmall),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: context.text.titleLarge?.copyWith(color: color)),
            ),
          ],
        ),
      );
}

String _txnTitle(Transaction t) => t.type == TxnType.refund ? 'Refund · ${t.method.label}' : t.method.label;

Color _txnStatusColor(BuildContext context, TxnStatus s) => switch (s) {
      TxnStatus.success => context.colors.success,
      TxnStatus.failed => context.scheme.error,
      TxnStatus.pending => context.colors.warning,
    };

String _txnStatusLabel(TxnStatus s) => switch (s) {
      TxnStatus.success => 'Success',
      TxnStatus.failed => 'Failed',
      TxnStatus.pending => 'Pending',
    };

class _TxnTile extends StatelessWidget {
  final Transaction t;
  const _TxnTile(this.t);

  @override
  Widget build(BuildContext context) {
    final failed = t.status == TxnStatus.failed;
    final refund = t.type == TxnType.refund;
    final amountColor = failed ? context.colors.muted : (refund ? context.colors.success : context.scheme.onSurface);
    return ListTile(
      onTap: () => _showReceipt(context, t),
      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.xs),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: walletColor(t.method).withValues(alpha: .1), borderRadius: BorderRadius.circular(Gap.radiusSm)),
        child: Icon(paymentIcon(t.method), size: 18, color: t.method == PaymentMethod.cod || t.method == PaymentMethod.card ? context.scheme.onSurface : walletColor(t.method)),
      ),
      title: Text(_txnTitle(t), style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
      subtitle: Text('${t.orderId ?? 'No order'} · ${dateTime(t.at)}', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${refund ? '+' : ''}${money(t.amount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: amountColor,
              decoration: failed ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 4),
          Pill(_txnStatusLabel(t.status), color: _txnStatusColor(context, t.status)),
        ],
      ),
    );
  }
}

void _showReceipt(BuildContext context, Transaction t) => showAppSheet(
      context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Icon(
                  t.status == TxnStatus.failed ? LucideIcons.circleX : LucideIcons.circleCheck,
                  size: 40,
                  color: _txnStatusColor(c, t.status),
                ),
              ),
              const SizedBox(height: Gap.sm),
              Center(child: Text(money(t.amount), style: c.text.headlineSmall?.copyWith(fontWeight: FontWeight.w700))),
              Center(child: Text(_txnTitle(t), style: c.text.bodySmall)),
              const SizedBox(height: Gap.lg),
              const Divider(),
              const SizedBox(height: Gap.sm),
              KV('Type', t.type == TxnType.refund ? 'Refund' : 'Payment'),
              KV('Status', _txnStatusLabel(t.status), valueColor: _txnStatusColor(c, t.status)),
              KV('Method', t.method.label),
              if (t.detail.isNotEmpty) KV('Details', t.detail),
              KV('Reference', t.reference),
              KV('Transaction ID', t.id),
              if (t.orderId != null) KV('Order', t.orderId!),
              KV('Date', dateTime(t.at)),
              const SizedBox(height: Gap.md),
              const SimulatedNote('This is a simulated receipt for a demo transaction.', margin: EdgeInsets.zero),
              if (t.orderId != null) ...[
                const SizedBox(height: Gap.lg),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(c);
                    push(context, OrderDetailScreen(orderId: t.orderId!));
                  },
                  child: const Text('View order'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
