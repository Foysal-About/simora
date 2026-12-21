import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/orders_controller.dart';
import '../../widgets/common.dart';

class InvoiceScreen extends StatelessWidget {
  const InvoiceScreen({super.key, required this.orderId});
  final String orderId;

  static String _payLabel(PaymentStatus s) => switch (s) {
        PaymentStatus.paid => 'PAID',
        PaymentStatus.pending => 'DUE ON DELIVERY',
        PaymentStatus.failed => 'FAILED',
        PaymentStatus.refunded => 'REFUNDED',
      };

  String _asText(Order o) {
    final b = StringBuffer()
      ..writeln('SIMORA — INVOICE (DEMO)')
      ..writeln('Invoice: INV-${o.id}')
      ..writeln('Order: ${o.id}  |  Date: ${dateShort(o.placedAt)}')
      ..writeln('Bill to: ${o.address.name}, ${o.address.phone}')
      ..writeln('Ship to: ${o.address.full}')
      ..writeln('');
    for (final i in o.items) {
      b.writeln('${i.title}${i.variant.isEmpty ? '' : ' (${i.variant})'}  ${i.qty} × ${money(i.unitPrice)} = ${money(i.total)}');
    }
    b
      ..writeln('')
      ..writeln('Subtotal: ${money(o.subtotal)}');
    if (o.discount > 0) b.writeln('Discount: -${money(o.discount)}');
    if (o.pointsUsed > 0) b.writeln('Points redeemed: -${money(o.pointsUsed)}');
    b
      ..writeln('Delivery: ${money(o.shipping)}')
      ..writeln('Total: ${money(o.total)}')
      ..writeln('Payment: ${o.payment.label} — ${_payLabel(o.paymentStatus)}')
      ..writeln('')
      ..writeln('Demo invoice – not a tax document.');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final o = context.watch<OrdersController>().byId(orderId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice'),
        actions: [
          if (o != null)
            IconButton(
              tooltip: 'Copy as text',
              icon: const Icon(LucideIcons.copy),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _asText(o)));
                haptic(context);
                toast(context, 'Invoice copied to clipboard');
              },
            ),
        ],
      ),
      body: o == null
          ? const EmptyState(icon: LucideIcons.fileText, title: 'Invoice unavailable', message: 'This order no longer exists.')
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: Gap.lg),
              children: [
                Panel(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Simora', style: context.text.titleLarge?.copyWith(fontSize: 24, letterSpacing: -.5)),
                          Text('Demo Marketplace · Dhaka, Bangladesh', style: context.text.bodySmall),
                        ]),
                      ),
                      Text('INVOICE', style: context.text.titleSmall?.copyWith(letterSpacing: 2, color: context.colors.muted)),
                    ]),
                    const SizedBox(height: Gap.xl),
                    KV('Invoice no.', 'INV-${o.id}'),
                    KV('Order date', dateShort(o.placedAt)),
                    KV('Invoice date', dateShort(o.timeOf(OrderStatus.delivered) ?? o.placedAt)),
                    KV('Payment', '${o.payment.label} · ${_payLabel(o.paymentStatus)}'),
                    const Divider(height: Gap.xxl),
                    Text('BILL TO', style: context.text.bodySmall?.copyWith(letterSpacing: 1, fontWeight: FontWeight.w600)),
                    const SizedBox(height: Gap.xs),
                    Text(o.address.name, style: context.text.titleSmall),
                    Text(o.address.phone),
                    Text(o.address.full),
                    const Divider(height: Gap.xxl),
                    Row(children: [
                      Expanded(child: Text('ITEM', style: _head(context))),
                      SizedBox(width: 36, child: Text('QTY', textAlign: TextAlign.center, style: _head(context))),
                      SizedBox(width: 84, child: Text('AMOUNT', textAlign: TextAlign.right, style: _head(context))),
                    ]),
                    const SizedBox(height: Gap.sm),
                    for (final i in o.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(i.title, style: context.text.bodyMedium),
                              Text('${i.variant.isEmpty ? '' : '${i.variant} · '}${money(i.unitPrice)} each', style: context.text.bodySmall),
                            ]),
                          ),
                          SizedBox(width: 36, child: Text('${i.qty}', textAlign: TextAlign.center)),
                          SizedBox(width: 84, child: Text(money(i.total), textAlign: TextAlign.right)),
                        ]),
                      ),
                    const Divider(height: Gap.xl),
                    KV('Subtotal', money(o.subtotal)),
                    if (o.discount > 0) KV('Discount${o.couponCode == null ? '' : ' (${o.couponCode})'}', '-${money(o.discount)}'),
                    if (o.pointsUsed > 0) KV('Points redeemed (${o.pointsUsed})', '-${money(o.pointsUsed)}'),
                    KV('Delivery', o.shipping == 0 ? 'Free' : money(o.shipping)),
                    const SizedBox(height: Gap.xs),
                    KV('Total', money(o.total), bold: true),
                    const SizedBox(height: Gap.xl),
                    Center(
                      child: Text('Demo invoice – not a tax document', style: context.text.bodySmall, textAlign: TextAlign.center),
                    ),
                  ]),
                ),
              ],
            ),
    );
  }

  TextStyle? _head(BuildContext context) =>
      context.text.bodySmall?.copyWith(letterSpacing: 1, fontWeight: FontWeight.w600);
}
