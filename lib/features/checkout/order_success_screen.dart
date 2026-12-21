import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/loyalty.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';
import '../orders/order_detail_screen.dart';
import '../orders/order_widgets.dart';

class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.orderId});
  final String orderId;

  void _home(BuildContext context) {
    final tab = context.read<ShellTab>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    tab.go(ShellTab.home);
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersController>();
    final o = orders.byId(orderId);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).popUntil((r) => r.isFirst);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          actions: [IconButton(tooltip: 'Close', icon: const Icon(LucideIcons.x), onPressed: () => _home(context))],
        ),
        body: o == null
            ? const EmptyState(icon: LucideIcons.package, title: 'Order not found', message: 'This order no longer exists.')
            : ListView(
                padding: const EdgeInsets.only(bottom: Gap.xl),
                children: [
                  const SizedBox(height: Gap.lg),
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(color: context.colors.success, shape: BoxShape.circle),
                        child: const Icon(LucideIcons.check, color: Colors.white, size: 44),
                      ),
                    ),
                  ),
                  const SizedBox(height: Gap.xl),
                  Text('Order placed!', textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(fontSize: 24)),
                  const SizedBox(height: Gap.sm),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                    child: Text(
                      'Thanks, ${o.customerName.split(' ').first}. We\'ll keep you updated as your order moves.',
                      textAlign: TextAlign.center,
                      style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
                    ),
                  ),
                  const SizedBox(height: Gap.xl),
                  Panel(
                    child: Column(children: [
                      CopyRow(label: 'Order ID', value: o.id),
                      CopyRow(label: 'Tracking ID', value: o.trackingId),
                      KV('Estimated delivery', dateTime(orders.eta(o))),
                      KV('Items', '${o.itemCount}'),
                      KV('Payment', o.payment.label),
                      KV(
                        'Payment status',
                        o.paymentStatus == PaymentStatus.paid ? 'Paid' : 'Pay on delivery',
                        valueColor: o.paymentStatus == PaymentStatus.paid ? context.colors.success : null,
                      ),
                      if (o.pointsUsed > 0)
                        KV('Points redeemed', '${o.pointsUsed} pts · -${money(o.pointsUsed)}', valueColor: context.colors.success),
                      const Divider(height: Gap.xl),
                      KV('Total', money(o.total), bold: true),
                      KV(
                        'Points on delivery',
                        '~${pointsToEarn(o.total, tierFor(context.read<AuthController>().userById(o.userId)?.lifetimePoints ?? 0))} pts',
                        valueColor: context.colors.success,
                      ),
                    ]),
                  ),
                  const SizedBox(height: Gap.md),
                  const SimulatedNote('This is a demo order. Delivery progress is simulated and updates automatically, even when the app is closed.'),
                ],
              ),
        bottomNavigationBar: o == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.md),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context)
                          .pushReplacement(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: o.id))),
                      icon: const Icon(LucideIcons.truck, size: 18),
                      label: const Text('Track order'),
                    ),
                    const SizedBox(height: Gap.sm),
                    OutlinedButton(onPressed: () => _home(context), child: const Text('Continue shopping')),
                  ]),
                ),
              ),
      ),
    );
  }
}
