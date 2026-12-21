import 'package:flutter_test/flutter_test.dart';
import 'package:simora/data/models.dart';
import 'package:simora/state/delivery_engine.dart';

Order _order(DateTime t) => Order(
      id: 'SM1',
      trackingId: 'SMX1',
      userId: 'u',
      customerName: 'A',
      items: [OrderItem(productId: 'p', title: 't', image: '', variant: '', unitPrice: 100, qty: 1)],
      address: Address(id: 'a', label: 'Home', name: 'A', phone: '0', line: 'l', area: 'x', city: 'Dhaka'),
      delivery: DeliveryMethod.standard,
      payment: PaymentMethod.cod,
      paymentStatus: PaymentStatus.pending,
      subtotal: 100,
      discount: 0,
      shipping: 60,
      placedAt: t,
      courier: const Courier(company: 'c', rider: 'r', phone: '0', hub: 'h'),
      deliveryOtp: '1234',
      status: OrderStatus.placed,
      history: [StatusEvent(OrderStatus.placed, t)],
      stepStartedAt: t,
    );

void main() {
  final t0 = DateTime(2026, 1, 1, 10);
  final cfg = DeliveryConfig(intervals: DeliveryConfig.preset('fast'), failChance: 0);

  test('catches up all due steps with back-dated timestamps', () {
    final o = _order(t0);
    final ev = advanceOrder(o, cfg, t0.add(const Duration(seconds: 35)));
    expect(ev.map((e) => e.status), [OrderStatus.confirmed, OrderStatus.processing, OrderStatus.packed]);
    expect(ev.last.at, t0.add(const Duration(seconds: 30)));
    advanceOrder(o, cfg, t0.add(const Duration(hours: 1)));
    expect(o.status, OrderStatus.delivered);
    expect(o.history.length, 8);
    expect(estimatedDelivery(o, cfg), t0.add(const Duration(seconds: 70)));
  });

  test('paused orders do not move', () {
    final o = _order(t0)..paused = true;
    expect(advanceOrder(o, cfg, t0.add(const Duration(hours: 1))), isEmpty);
  });

  test('projection matches real progression', () {
    final c = DeliveryConfig(intervals: DeliveryConfig.preset('fast'), failChance: 50);
    final o = _order(t0);
    final projected = projectEvents(o, c);
    expect(o.history.length, 1); // untouched
    advanceOrder(o, c, DateTime(9999));
    expect(projected.map((e) => (e.status, e.at)), o.history.skip(1).map((e) => (e.status, e.at)));
  });

  test('two failed attempts return to seller', () {
    final o = _order(t0)..status = OrderStatus.outForDelivery;
    final c = DeliveryConfig(intervals: DeliveryConfig.preset('fast'), failChance: 100);
    advanceOrder(o, c, t0.add(const Duration(hours: 1)));
    expect(o.status, OrderStatus.cancelled);
    expect(o.failedAttempts, 2);
  });
}
