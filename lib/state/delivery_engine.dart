import 'dart:math';

import '../data/models.dart';

/// Pure delivery simulation. Given an order and the current time, applies every
/// automatic transition that has come due, back-dating each event to the moment
/// it was scheduled. Because state is derived from timestamps, orders keep
/// "moving" while the app is closed: the next launch catches up exactly.
///
/// Returns the events applied, in order. Side effects (refunds, notifications,
/// stock) are the caller's job.
List<StatusEvent> advanceOrder(Order o, DeliveryConfig c, DateTime now, Random rng) {
  final applied = <StatusEvent>[];
  if (o.paused || c.paused) return applied;
  for (var guard = 0; guard < 20; guard++) {
    if (!_isAutomatic(o.status)) break;
    final due = o.stepStartedAt.add(c.intervalFor(o.status));
    if (due.isAfter(now)) break;
    final e = _next(o, c, due, rng);
    o
      ..status = e.status
      ..stepStartedAt = due
      ..history.add(e);
    applied.add(e);
  }
  return applied;
}

bool _isAutomatic(OrderStatus s) =>
    s.index < OrderStatus.delivered.index ||
    s == OrderStatus.deliveryFailed ||
    s == OrderStatus.returnRequested ||
    s == OrderStatus.returned;

StatusEvent _next(Order o, DeliveryConfig c, DateTime at, Random rng) {
  switch (o.status) {
    case OrderStatus.outForDelivery:
      if (rng.nextInt(100) < c.failChance) {
        o.failedAttempts++;
        return StatusEvent(OrderStatus.deliveryFailed, at, 'Customer unreachable. Attempt ${o.failedAttempts} failed.');
      }
      return StatusEvent(OrderStatus.delivered, at, 'Delivered and verified with OTP');
    case OrderStatus.deliveryFailed:
      if (o.failedAttempts >= 2) {
        return StatusEvent(OrderStatus.cancelled, at, 'Returned to seller after ${o.failedAttempts} failed attempts');
      }
      return StatusEvent(OrderStatus.outForDelivery, at, 'Re-attempting delivery');
    case OrderStatus.returnRequested:
      return StatusEvent(OrderStatus.returned, at, 'Item picked up and received at warehouse');
    case OrderStatus.returned:
      return StatusEvent(OrderStatus.refunded, at, 'Refund issued to original payment method');
    default:
      final next = OrderStatus.journey[OrderStatus.journey.indexOf(o.status) + 1];
      return StatusEvent(next, at, journeyNote(next, o));
  }
}

String journeyNote(OrderStatus s, Order o) => switch (s) {
      OrderStatus.confirmed => 'Seller confirmed your order',
      OrderStatus.processing => 'Your items are being prepared',
      OrderStatus.packed => 'Packed and ready for pickup',
      OrderStatus.shipped => 'Handed over to ${o.courier.company}',
      OrderStatus.inTransit => 'Arrived at ${o.courier.hub}',
      OrderStatus.outForDelivery => '${o.courier.rider} is on the way',
      _ => '',
    };

/// Projected time the order reaches Delivered on the happy path.
DateTime estimatedDelivery(Order o, DeliveryConfig c) {
  if (o.status == OrderStatus.delivered) return o.timeOf(OrderStatus.delivered)!;
  final idx = OrderStatus.journey.indexOf(o.status);
  if (idx < 0) return o.stepStartedAt;
  var t = o.stepStartedAt;
  for (var i = idx; i < OrderStatus.journey.length - 1; i++) {
    t = t.add(c.intervalFor(OrderStatus.journey[i]));
  }
  return t;
}
