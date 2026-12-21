import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/loyalty.dart';
import '../../state/orders_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_logo.dart';
import '../product/product_screen.dart';
import 'delivery_map.dart';
import 'invoice_screen.dart';
import 'order_widgets.dart';

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersController>();
    final o = orders.byId(orderId);
    if (o == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order')),
        body: EmptyState(
          icon: LucideIcons.package,
          title: 'Order not found',
          message: 'This order may have been removed.',
          actionLabel: 'Go back',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    final txns = orders.transactions.where((t) => t.orderId == o.id).toList();
    final active = o.status.isActive;

    return Scaffold(
      appBar: AppBar(
        title: Text('Order ${o.id}'),
        actions: [
          IconButton(tooltip: 'Invoice', icon: const Icon(LucideIcons.fileText), onPressed: () => push(context, InvoiceScreen(orderId: o.id))),
          IconButton(tooltip: 'Help', icon: const Icon(LucideIcons.circleHelp), onPressed: () => _help(context, o)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => orders.tick(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: Gap.md, bottom: Gap.xxl),
          children: [
            _Header(o: o),
            if (o.status != OrderStatus.cancelled) ...[
              const SizedBox(height: Gap.md),
              Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.lg), child: DeliveryMap(order: o)),
            ],
            if (o.status == OrderStatus.outForDelivery) ...[const SizedBox(height: Gap.md), _OtpCard(o: o)],
            const SectionHeader('Tracking'),
            Panel(child: _Timeline(o: o, active: active)),
            const SizedBox(height: Gap.md),
            Panel(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text('Activity log (${o.history.length})', style: context.text.titleSmall),
                  childrenPadding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
                  children: [
                    for (final e in o.history.reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(width: 96, child: Text(dateTime(e.at), style: context.text.bodySmall)),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(e.status.label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                              if (e.note.isNotEmpty) Text(e.note, style: context.text.bodySmall),
                            ]),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
            ),
            const SectionHeader('Courier', subtitle: 'Simulated courier details'),
            _CourierCard(o: o),
            const SectionHeader('Shipping address'),
            Panel(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(LucideIcons.mapPin, size: 20),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${o.address.name} · ${o.address.label}', style: context.text.titleSmall),
                    Text(o.address.phone, style: context.text.bodySmall),
                    const SizedBox(height: 2),
                    Text(o.address.full),
                  ]),
                ),
              ]),
            ),
            SectionHeader('Items (${o.itemCount})'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Column(children: [for (final i in o.items) _ItemRow(o: o, item: i)]),
            ),
            const SectionHeader('Payment'),
            Panel(
              child: Column(children: [
                Row(children: [
                  PaymentLogo(o.payment, size: 32),
                  const SizedBox(width: Gap.md),
                  Expanded(child: Text(o.payment.label, style: context.text.titleSmall)),
                  _PaymentPill(o.paymentStatus),
                ]),
                if (txns.isNotEmpty) const Divider(height: Gap.xl),
                for (final t in txns)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.type == TxnType.refund ? 'Refund' : 'Payment', style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                          Text('${t.detail.isEmpty ? t.method.label : t.detail} · ${dateTime(t.at)}', style: context.text.bodySmall),
                          Text('Ref ${t.reference}', style: context.text.bodySmall),
                        ]),
                      ),
                      Text(
                        '${t.type == TxnType.refund ? '+' : ''}${money(t.amount)}',
                        style: context.text.titleSmall?.copyWith(color: t.type == TxnType.refund ? context.colors.success : null),
                      ),
                    ]),
                  ),
                const Divider(height: Gap.xl),
                KV('Subtotal', money(o.subtotal)),
                if (o.discount > 0) KV('Discount${o.couponCode == null ? '' : ' (${o.couponCode})'}', '-${money(o.discount)}', valueColor: context.colors.success),
                if (o.pointsUsed > 0) KV('Points redeemed (${o.pointsUsed})', '-${money(o.pointsUsed)}', valueColor: context.colors.success),
                KV('Delivery', o.shipping == 0 ? 'Free' : money(o.shipping)),
                const SizedBox(height: 4),
                KV('Total', money(o.total), bold: true),
                if (o.pointsEarned > 0)
                  KV('Points earned', '+${o.pointsEarned} pts', valueColor: context.colors.success)
                else if (active)
                  KV('Points on delivery', '~${_estimatedPoints(context, o)} pts'),
              ]),
            ),
            const SizedBox(height: Gap.md),
            const SimulatedNote('All delivery, courier and payment information on this page is simulated for demo purposes.'),
            const SizedBox(height: Gap.xl),
            _Actions(o: o),
          ],
        ),
      ),
    );
  }

  static void _help(BuildContext context, Order o) => showAppSheet<void>(
        context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Need help?', style: c.text.titleMedium),
              const SizedBox(height: Gap.md),
              const KV('Hotline', '09600-000000 (demo)'),
              const KV('Email', 'support@simora.app (demo)'),
              const KV('Hours', '9am – 10pm, every day'),
              CopyRow(label: 'Your order ID', value: o.id),
              const SizedBox(height: Gap.md),
              const SimulatedNote('Simora is a demo marketplace. These contacts are placeholders and no support team will respond.', margin: EdgeInsets.zero),
              const SizedBox(height: Gap.lg),
              FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Got it')),
            ]),
          ),
        ),
      );
}

int _estimatedPoints(BuildContext context, Order o) =>
    pointsToEarn(o.total, tierFor(context.read<AuthController>().userById(o.userId)?.lifetimePoints ?? 0));

// ---------------------------------------------------------------- courier

/// Courier is "assigned" once the order is packed (simulated dispatch).
class _CourierCard extends StatelessWidget {
  final Order o;
  const _CourierCard({required this.o});

  static const _assignedStates = {
    OrderStatus.packed,
    OrderStatus.shipped,
    OrderStatus.inTransit,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
    OrderStatus.deliveryFailed,
  };

  /// Stable 4.6–4.9 rating per order.
  double get _rating => 4.6 + o.id.codeUnits.fold(0, (s, u) => s + u) % 4 / 10;

  @override
  Widget build(BuildContext context) {
    final assigned = o.history.any((e) => _assignedStates.contains(e.status));
    final at = o.history.where((e) => _assignedStates.contains(e.status)).firstOrNull?.at;
    final c = o.courier;
    if (!assigned) {
      final cancelled = o.status == OrderStatus.cancelled;
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: context.colors.subtle, shape: BoxShape.circle),
              child: Icon(cancelled ? LucideIcons.userX : LucideIcons.userSearch, size: 20, color: context.colors.muted),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cancelled ? 'No courier assigned' : 'Assigning a courier…', style: context.text.titleSmall),
                Text(
                  cancelled ? 'This order was cancelled before dispatch.' : 'A rider is assigned once your order is packed.',
                  style: context.text.bodySmall,
                ),
              ]),
            ),
          ]),
          const Divider(height: Gap.xl),
          CopyRow(label: 'Tracking ID', value: o.trackingId),
          KV('Method', o.delivery.label),
        ]),
      );
    }
    final initials = c.rider.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0]).join();
    return Panel(
      child: Column(children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: context.colors.info.withValues(alpha: .12),
            child: Text(initials, style: TextStyle(fontWeight: FontWeight.w700, color: context.colors.info)),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.rider, style: context.text.titleSmall),
              Text('${c.company} · Motorbike', style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: Gap.sm),
          Pill('★ ${_rating.toStringAsFixed(1)}', color: context.colors.warning),
        ]),
        const Divider(height: Gap.xl),
        CopyRow(label: 'Rider phone', value: c.phone),
        KV('Hub', c.hub),
        CopyRow(label: 'Tracking ID', value: o.trackingId),
        KV('Method', o.delivery.label),
        if (at != null) KV('Assigned', dateTime(at)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- header

class _Header extends StatelessWidget {
  final Order o;
  const _Header({required this.o});

  @override
  Widget build(BuildContext context) {
    final orders = context.read<OrdersController>();
    final delivered = o.timeOf(OrderStatus.delivered);
    final color = statusColor(context, o.status);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: Gap.sm, runSpacing: Gap.xs, children: [
          StatusChip(o.status),
          Pill('Simulated delivery', color: context.colors.info, icon: LucideIcons.flaskConical),
        ]),
        const SizedBox(height: Gap.md),
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
            child: Icon(statusIcon(o.status), color: color, size: 22),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(switch (o.status) {
                OrderStatus.delivered => 'Delivered ${delivered == null ? '' : dateTime(delivered)}',
                OrderStatus.cancelled => 'Order cancelled',
                OrderStatus.refunded => 'Refund completed',
                OrderStatus.returnRequested || OrderStatus.returned => 'Return in progress',
                _ => 'Arriving by ${dateTime(orders.eta(o))}',
              }, style: context.text.titleMedium),
              Text('Placed ${dateTime(o.placedAt)}', style: context.text.bodySmall),
            ]),
          ),
        ]),
        SecondTicker(builder: (c) {
          final label = nextUpdateLabel(orders, o);
          if (label == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: Gap.md),
            child: Row(children: [
              Icon(LucideIcons.timer, size: 14, color: context.colors.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: context.text.bodySmall)),
            ]),
          );
        }),
        if (o.status == OrderStatus.cancelled && o.cancelReason != null) ...[
          const SizedBox(height: Gap.sm),
          Text('Reason: ${o.cancelReason}', style: context.text.bodySmall),
        ],
        if (o.returnReason != null && o.status.index >= OrderStatus.returnRequested.index) ...[
          const SizedBox(height: Gap.sm),
          Text('Return reason: ${o.returnReason}', style: context.text.bodySmall),
        ],
      ]),
    );
  }
}

class _OtpCard extends StatelessWidget {
  final Order o;
  const _OtpCard({required this.o});

  @override
  Widget build(BuildContext context) => Panel(
        color: context.colors.subtle,
        child: Row(children: [
          const Icon(LucideIcons.shieldCheck, size: 28),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Delivery OTP', style: context.text.titleSmall),
              Text('Share this OTP with the rider – simulated', style: context.text.bodySmall),
            ]),
          ),
          Text(o.deliveryOtp, style: context.text.titleLarge?.copyWith(fontSize: 26, letterSpacing: 6)),
        ]),
      );
}

class _PaymentPill extends StatelessWidget {
  final PaymentStatus s;
  const _PaymentPill(this.s);

  @override
  Widget build(BuildContext context) => switch (s) {
        PaymentStatus.paid => Pill('Paid', color: context.colors.success),
        PaymentStatus.pending => Pill('Pay on delivery', color: context.colors.warning),
        PaymentStatus.failed => Pill('Failed', color: context.scheme.error),
        PaymentStatus.refunded => Pill('Refunded', color: context.colors.info),
      };
}

// ---------------------------------------------------------------- timeline

class _Timeline extends StatelessWidget {
  final Order o;
  final bool active;
  const _Timeline({required this.o, required this.active});

  @override
  Widget build(BuildContext context) {
    // Done = every recorded event; future = remaining happy-path steps while the order is live.
    final done = o.history;
    final future = <OrderStatus>[];
    if (active) {
      final cur = o.status == OrderStatus.deliveryFailed ? OrderStatus.outForDelivery : o.status;
      final idx = OrderStatus.journey.indexOf(cur);
      if (idx >= 0) {
        future.addAll(OrderStatus.journey.skip(idx + (o.status == OrderStatus.deliveryFailed ? 0 : 1)));
      }
    }
    final rows = <Widget>[];
    for (var i = 0; i < done.length; i++) {
      final e = done[i];
      final isCurrent = i == done.length - 1 && !o.status.isFinal;
      rows.add(_Step(
        status: e.status,
        time: dateTime(e.at),
        note: e.note,
        state: isCurrent ? _StepState.current : _StepState.done,
        last: i == done.length - 1 && future.isEmpty,
      ));
    }
    for (var i = 0; i < future.length; i++) {
      rows.add(_Step(status: future[i], state: _StepState.upcoming, last: i == future.length - 1));
    }
    return Column(children: rows);
  }
}

enum _StepState { done, current, upcoming }

class _Step extends StatelessWidget {
  final OrderStatus status;
  final String? time;
  final String note;
  final _StepState state;
  final bool last;

  const _Step({required this.status, required this.state, required this.last, this.time, this.note = ''});

  @override
  Widget build(BuildContext context) {
    final upcoming = state == _StepState.upcoming;
    final color = upcoming ? context.colors.border : statusColor(context, status);
    final dot = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: upcoming ? context.scheme.surface : color.withValues(alpha: .14),
        shape: BoxShape.circle,
        border: Border.all(color: upcoming ? context.colors.border : color, width: 1.5),
      ),
      child: Icon(statusIcon(status), size: 15, color: upcoming ? context.colors.muted : color),
    );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 30,
          child: Column(children: [
            state == _StepState.current ? _Pulse(color: color, child: dot) : dot,
            if (!last)
              Expanded(
                child: Container(
                  width: 2,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  color: state == _StepState.done ? color : context.colors.border,
                ),
              ),
          ]),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 4, bottom: last ? 0 : Gap.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                status.label,
                style: context.text.bodyMedium?.copyWith(
                  fontWeight: state == _StepState.current ? FontWeight.w700 : FontWeight.w600,
                  color: upcoming ? context.colors.muted : null,
                ),
              ),
              if (time != null) Text(time!, style: context.text.bodySmall),
              if (note.isNotEmpty && !upcoming) Text(note, style: context.text.bodySmall),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Soft expanding ring behind the current step.
class _Pulse extends StatefulWidget {
  final Color color;
  final Widget child;
  const _Pulse({required this.color, required this.child});

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: widget.color.withValues(alpha: .35 * (1 - _c.value)), spreadRadius: 8 * _c.value),
            ],
          ),
          child: child,
        ),
        child: widget.child,
      );
}

// ---------------------------------------------------------------- items & review

class _ItemRow extends StatelessWidget {
  final Order o;
  final OrderItem item;
  const _ItemRow({required this.o, required this.item});

  @override
  Widget build(BuildContext context) {
    final exists = context.read<CatalogController>().byId(item.productId) != null;
    final canReview = o.status == OrderStatus.delivered && !item.reviewed && exists;
    return InkWell(
      onTap: exists ? () => push(context, ProductScreen(productId: item.productId)) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppImage(item.image, width: 60, height: 60, radius: Gap.radiusSm),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text('${item.variant.isEmpty ? '' : '${item.variant} · '}${money(item.unitPrice)} × ${item.qty}', style: context.text.bodySmall),
              if (canReview)
                TextButton.icon(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                  onPressed: () => _reviewSheet(context, o, item),
                  icon: const Icon(LucideIcons.star, size: 16),
                  label: const Text('Write a review'),
                ),
              if (item.reviewed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Reviewed ✓', style: TextStyle(fontSize: 12, color: context.colors.success)),
                ),
            ]),
          ),
          const SizedBox(width: Gap.sm),
          Text(money(item.total), style: context.text.titleSmall),
        ]),
      ),
    );
  }
}

void _reviewSheet(BuildContext context, Order o, OrderItem item) {
  var rating = 5;
  final comment = TextEditingController();
  String? error;
  showAppSheet<void>(
    context,
    builder: (c) => StatefulBuilder(
      builder: (c, setSheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Rate ${item.title}', style: c.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: Gap.md),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i star${i > 1 ? 's' : ''}',
                  onPressed: () {
                    haptic(c);
                    setSheet(() => rating = i);
                  },
                  icon: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 36, color: c.colors.star),
                ),
            ]),
            const SizedBox(height: Gap.md),
            TextField(
              controller: comment,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: 'What did you like or dislike?', errorText: error),
            ),
            const SizedBox(height: Gap.md),
            FilledButton(
              onPressed: () {
                if (comment.text.trim().length < 3) {
                  setSheet(() => error = 'Please write a few words');
                  return;
                }
                final user = c.read<AuthController>().current;
                c.read<CatalogController>().addReview(
                      item.productId,
                      Review(rating: rating, comment: comment.text.trim(), name: user?.name ?? 'Simora shopper', date: DateTime.now()),
                    );
                c.read<OrdersController>().markItemReviewed(o.id, item.productId);
                Navigator.pop(c);
                toast(context, 'Thanks for your review!');
              },
              child: const Text('Submit review'),
            ),
          ]),
        ),
      ),
    ),
  ).whenComplete(comment.dispose);
}

// ---------------------------------------------------------------- actions

class _Actions extends StatelessWidget {
  final Order o;
  const _Actions({required this.o});

  Future<void> _cancel(BuildContext context) async {
    final reason = await pickReason(context, 'Why are you cancelling?', const [
      'Changed my mind',
      'Found a better price',
      'Ordered by mistake',
      'Delivery takes too long',
      'Other',
    ]);
    if (reason == null || !context.mounted) return;
    final ok = await confirm(
      context,
      title: 'Cancel order?',
      message: o.paymentStatus == PaymentStatus.paid ? 'A simulated refund of ${money(o.total)} will be issued.' : null,
      confirmLabel: 'Cancel order',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final err = context.read<OrdersController>().cancel(o.id, reason);
    toast(context, err ?? 'Order cancelled');
  }

  Future<void> _return(BuildContext context) async {
    final reason = await pickReason(context, 'Why are you returning?', const [
      'Damaged item',
      'Wrong item received',
      'Not as described',
      'Size or fit issue',
      'No longer needed',
    ]);
    if (reason == null || !context.mounted) return;
    final err = context.read<OrdersController>().requestReturn(o.id, reason);
    toast(context, err ?? 'Return requested. A pickup has been scheduled (simulated).');
  }

  void _reorder(BuildContext context) {
    final catalog = context.read<CatalogController>();
    final shop = context.read<ShoppingController>();
    final tab = context.read<ShellTab>();
    var added = 0, skipped = 0;
    for (final i in o.items) {
      final p = catalog.byId(i.productId);
      if (p == null || !p.active || !p.inStock) {
        skipped++;
        continue;
      }
      final have = shop.quantityOf(p.id);
      final qty = (p.stock - have).clamp(0, i.qty);
      if (qty == 0 || shop.addToCart(p, variant: i.variant, qty: qty) != null) {
        skipped++;
      } else {
        added++;
      }
    }
    if (added == 0) {
      toast(context, 'None of these items are available right now');
      return;
    }
    haptic(context);
    final messenger = ScaffoldMessenger.of(context); // grab before this route is popped
    Navigator.of(context).popUntil((r) => r.isFirst);
    tab.go(ShellTab.cart);
    messenger.showSnackBar(SnackBar(
      content: Text(skipped == 0 ? 'Added $added item${added > 1 ? 's' : ''} to cart' : 'Added $added, $skipped unavailable'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.read<OrdersController>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (o.status.cancellable)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: context.scheme.error),
            onPressed: () => _cancel(context),
            icon: const Icon(LucideIcons.circleX, size: 18),
            label: const Text('Cancel order'),
          ),
        if (orders.canReturn(o)) ...[
          OutlinedButton.icon(
            onPressed: () => _return(context),
            icon: const Icon(LucideIcons.undo2, size: 18),
            label: Text('Request return (${orders.config.returnWindowDays}-day window)'),
          ),
        ],
        const SizedBox(height: Gap.sm),
        FilledButton.icon(
          onPressed: () => _reorder(context),
          icon: const Icon(LucideIcons.rotateCcw, size: 18),
          label: const Text('Reorder'),
        ),
        const SizedBox(height: Gap.sm),
        OutlinedButton.icon(
          onPressed: () => push(context, InvoiceScreen(orderId: o.id)),
          icon: const Icon(LucideIcons.fileText, size: 18),
          label: const Text('View invoice'),
        ),
        const SizedBox(height: Gap.sm),
        TextButton.icon(
          onPressed: () => OrderDetailScreen._help(context, o),
          icon: const Icon(LucideIcons.headset, size: 18),
          label: const Text('Need help?'),
        ),
      ]),
    );
  }
}
