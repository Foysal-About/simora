import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../core/format.dart';
import '../data/local_store.dart';
import '../data/models.dart';
import 'auth_controller.dart';
import 'catalog_controller.dart';
import 'delivery_engine.dart';
import 'loyalty.dart';
import 'notifications_controller.dart';

/// Orders, simulated payments/refunds and the delivery automation clock.
class OrdersController extends ChangeNotifier {
  final LocalStore _store;
  final CatalogController catalog;
  final NotificationsController notifications;
  final AuthController auth;
  final Random _rng = Random();

  List<Order> orders = []; // newest first
  List<Transaction> transactions = []; // newest first
  DeliveryConfig config = DeliveryConfig.defaults();
  Timer? _timer;

  OrdersController(this._store, this.catalog, this.notifications, this.auth) {
    orders = [for (final o in (_store.read('orders') as List?) ?? const []) Order.fromJson(o)];
    transactions = [for (final t in (_store.read('transactions') as List?) ?? const []) Transaction.fromJson(t)];
    final c = _store.read('delivery_config') as Map<String, dynamic>?;
    if (c != null) config = DeliveryConfig.fromJson(c);
  }

  bool _pointsDirty = false;

  void _save() {
    if (_pointsDirty) {
      auth.flush();
      _pointsDirty = false;
    }
    _store.write('orders', [for (final o in orders) o.toJson()]);
    _store.write('transactions', [for (final t in transactions) t.toJson()]);
    _store.write('delivery_config', config.toJson());
    notifyListeners();
  }

  // -------------------------------------------------------------- clock

  /// Starts the foreground clock. Catch-up for time spent closed happens on the first tick.
  void start() {
    tick();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Applies every due automatic transition. Cheap when nothing is due.
  void tick() {
    final now = DateTime.now();
    var changed = false;
    for (final o in orders) {
      final events = advanceOrder(o, config, now);
      for (final e in events) {
        _onEvent(o, e);
      }
      changed |= events.isNotEmpty;
    }
    if (changed) {
      notifications.flush();
      _save();
    }
  }

  void _onEvent(Order o, StatusEvent e) {
    switch (e.status) {
      case OrderStatus.delivered:
        if (o.paymentStatus == PaymentStatus.pending) {
          o.paymentStatus = PaymentStatus.paid;
          _addTxn(o.userId, o.id, o.payment, o.total, TxnType.payment, 'Cash collected by ${o.courier.rider}', at: e.at);
        }
        _awardPoints(o, e.at);
      case OrderStatus.cancelled:
        catalog.restoreStock(o.items);
        _refundIfPaid(o, at: e.at);
        _returnPoints(o, e.at);
      case OrderStatus.returned:
        catalog.restoreStock(o.items);
      case OrderStatus.refunded:
        _refundIfPaid(o, at: e.at);
        _returnPoints(o, e.at);
      default:
        break;
    }
    notifications.push(
      userId: o.userId,
      title: noticeTitle(e.status, o),
      body: e.note.isEmpty ? 'Order ${o.id}' : '${e.note} · ${o.id}',
      kind: NoticeKind.order,
      orderId: o.id,
      at: e.at,
      save: false,
    );
  }

  // -------------------------------------------------------------- loyalty

  void _awardPoints(Order o, DateTime at) {
    final u = auth.userById(o.userId);
    if (u == null || o.pointsEarned > 0) return;
    final pts = pointsToEarn(o.total, tierFor(u.lifetimePoints));
    if (pts == 0) return;
    o.pointsEarned = pts;
    auth.applyPoints(u.id, pts, PointsKind.earn, 'Order ${o.id} delivered', orderId: o.id, at: at, save: false);
    _pointsDirty = true;
  }

  /// Gives back redeemed points and takes back earned ones (cancel / refund). Idempotent.
  void _returnPoints(Order o, DateTime at) {
    final u = auth.userById(o.userId);
    if (u == null) return;
    final alreadyReturned = u.pointsLog.any((e) => e.orderId == o.id && e.kind == PointsKind.refund);
    if (o.pointsUsed > 0 && !alreadyReturned) {
      auth.applyPoints(u.id, o.pointsUsed, PointsKind.refund, 'Points returned for ${o.id}', orderId: o.id, at: at, save: false);
      _pointsDirty = true;
    }
    if (o.pointsEarned > 0) {
      auth.applyPoints(u.id, -o.pointsEarned, PointsKind.reversal, 'Points reversed for ${o.id}', orderId: o.id, at: at, save: false);
      o.pointsEarned = 0;
      _pointsDirty = true;
    }
  }

  /// Future automatic events for the user's orders, soonest first. Used to
  /// schedule OS notifications that fire even when the app is closed.
  List<(Order, StatusEvent)> upcomingEvents(String? userId) {
    if (userId == null || config.paused) return const [];
    final out = <(Order, StatusEvent)>[
      for (final o in forUser(userId))
        if (!o.paused)
          for (final e in projectEvents(o, config)) (o, e),
    ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
    return out;
  }

  String noticeTitle(OrderStatus s, Order o) => switch (s) {
        OrderStatus.placed => 'Order placed',
        OrderStatus.outForDelivery => 'Out for delivery · OTP ${o.deliveryOtp}',
        OrderStatus.delivered => 'Delivered! Enjoy your order',
        OrderStatus.deliveryFailed => 'Delivery attempt failed',
        OrderStatus.refunded => 'Refund of ${money(o.total)} issued',
        _ => 'Order ${s.label.toLowerCase()}',
      };

  // -------------------------------------------------------------- queries

  List<Order> forUser(String? userId) => userId == null ? const [] : orders.where((o) => o.userId == userId).toList();

  Order? byId(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  List<Transaction> transactionsFor(String? userId) =>
      userId == null ? const [] : transactions.where((t) => t.userId == userId).toList();

  DateTime eta(Order o) => estimatedDelivery(o, config);

  /// When the next automatic step will happen, or null if none is scheduled.
  DateTime? nextStepAt(Order o) {
    if (o.status.isFinal && o.status != OrderStatus.returned) return null;
    if (o.status == OrderStatus.delivered || o.paused || config.paused) return null;
    return o.stepStartedAt.add(config.intervalFor(o.status));
  }

  bool canReturn(Order o) {
    if (o.status != OrderStatus.delivered) return false;
    final at = o.timeOf(OrderStatus.delivered);
    return at != null && DateTime.now().difference(at).inDays < config.returnWindowDays;
  }

  // -------------------------------------------------------------- placing orders

  String _orderNumber() {
    String id;
    do {
      id = 'SM${DateFormat('yyMMdd').format(DateTime.now())}${randomDigits(4)}';
    } while (byId(id) != null);
    return id;
  }

  static const _couriers = ['SwiftDrop Logistics', 'Parcelo Express', 'Nimbus Courier'];
  static const _riders = ['Rakib Hossain', 'Jamal Uddin', 'Sumon Mia', 'Arif Chowdhury', 'Babul Sheikh', 'Imran Kabir'];

  Courier _courier(Address a) => Courier(
        company: _couriers[_rng.nextInt(_couriers.length)],
        rider: _riders[_rng.nextInt(_riders.length)],
        phone: '01${3 + _rng.nextInt(7)}${randomDigits(8)}',
        hub: '${a.city} ${['Central', 'North', 'South'][_rng.nextInt(3)]} Hub',
      );

  /// Creates the order. For online methods call only after a successful simulated payment.
  Order placeOrder({
    required AppUser user,
    required List<OrderItem> items,
    required Address address,
    required DeliveryMethod delivery,
    required PaymentMethod payment,
    required int discount,
    required int shipping,
    String? couponCode,
    String paymentDetail = '',
    String? paymentRef,
    int pointsUsed = 0,
  }) {
    final now = DateTime.now();
    final subtotal = items.fold(0, (s, i) => s + i.total);
    pointsUsed = pointsUsed.clamp(0, maxRedeemable(user.points, subtotal));
    final online = payment != PaymentMethod.cod;
    final o = Order(
      id: _orderNumber(),
      trackingId: 'SMX${randomDigits(9)}',
      userId: user.id,
      customerName: user.name,
      items: items,
      address: Address.fromJson(address.toJson()),
      delivery: delivery,
      payment: payment,
      paymentStatus: online ? PaymentStatus.paid : PaymentStatus.pending,
      subtotal: subtotal,
      discount: discount,
      shipping: shipping,
      couponCode: couponCode,
      pointsUsed: pointsUsed,
      placedAt: now,
      courier: _courier(address),
      deliveryOtp: randomDigits(4),
      status: OrderStatus.placed,
      history: [StatusEvent(OrderStatus.placed, now, 'We received your order')],
      stepStartedAt: now,
    );
    orders.insert(0, o);
    if (pointsUsed > 0) {
      auth.applyPoints(user.id, -pointsUsed, PointsKind.redeem, 'Redeemed on ${o.id}', orderId: o.id, at: now, save: false);
      _pointsDirty = true;
    }
    if (online) {
      _addTxn(user.id, o.id, payment, o.total, TxnType.payment, paymentDetail, ref: paymentRef, at: now);
    }
    catalog.consumeStock(items);
    notifications.push(
      userId: user.id,
      title: 'Order placed',
      body: '${o.itemCount} item${o.itemCount > 1 ? 's' : ''} · ${money(o.total)} · ${o.id}',
      kind: NoticeKind.order,
      orderId: o.id,
    );
    _save();
    return o;
  }

  /// Logs a failed simulated payment attempt (no order is created).
  void recordFailedPayment({required String userId, required PaymentMethod method, required int amount, required String detail}) {
    _addTxn(userId, null, method, amount, TxnType.payment, detail, status: TxnStatus.failed);
    notifications.push(userId: userId, title: 'Payment failed', body: '${method.label} payment of ${money(amount)} was declined (simulated)', kind: NoticeKind.payment);
    _save();
  }

  void _addTxn(String userId, String? orderId, PaymentMethod m, int amount, TxnType type, String detail,
      {TxnStatus status = TxnStatus.success, String? ref, DateTime? at}) {
    transactions.insert(
      0,
      Transaction(
        id: newId('t'),
        userId: userId,
        orderId: orderId,
        method: m,
        amount: amount,
        type: type,
        status: status,
        at: at ?? DateTime.now(),
        reference: ref ?? '${m.name.toUpperCase()}-${randomCode(10)}',
        detail: detail,
      ),
    );
  }

  void _refundIfPaid(Order o, {DateTime? at}) {
    if (o.paymentStatus != PaymentStatus.paid) return;
    o.paymentStatus = PaymentStatus.refunded;
    _addTxn(o.userId, o.id, o.payment, o.total, TxnType.refund, 'Refund to ${o.payment.label} (simulated)', at: at);
  }

  // -------------------------------------------------------------- customer actions

  /// Returns an error, or null on success.
  String? cancel(String orderId, String reason, {bool byAdmin = false}) {
    final o = byId(orderId);
    if (o == null) return 'Order not found';
    if (!byAdmin && !o.status.cancellable) return 'This order has already shipped and can no longer be cancelled';
    if (o.status.isFinal) return 'Order is already ${o.status.label.toLowerCase()}';
    o.cancelReason = reason;
    final e = StatusEvent(OrderStatus.cancelled, DateTime.now(), byAdmin ? 'Cancelled by Simora: $reason' : 'Cancelled by you: $reason');
    o
      ..status = OrderStatus.cancelled
      ..stepStartedAt = e.at
      ..history.add(e);
    _onEvent(o, e);
    notifications.flush();
    _save();
    return null;
  }

  String? requestReturn(String orderId, String reason) {
    final o = byId(orderId);
    if (o == null) return 'Order not found';
    if (!canReturn(o)) return 'This order is not eligible for return';
    o.returnReason = reason;
    final e = StatusEvent(OrderStatus.returnRequested, DateTime.now(), 'Return requested: $reason. Pickup scheduled.');
    o
      ..status = OrderStatus.returnRequested
      ..stepStartedAt = e.at
      ..history.add(e);
    _onEvent(o, e);
    notifications.flush();
    _save();
    return null;
  }

  void markItemReviewed(String orderId, String productId) {
    final o = byId(orderId);
    if (o == null) return;
    for (final i in o.items) {
      if (i.productId == productId) i.reviewed = true;
    }
    _save();
  }

  // -------------------------------------------------------------- admin actions

  void _requireAdmin() {
    if (!auth.isAdmin) throw StateError('Admin permission required');
  }

  /// Manually move an order to [status]. Automation continues from there.
  void setStatus(String orderId, OrderStatus status, {String note = ''}) {
    _requireAdmin();
    final o = byId(orderId);
    if (o == null || o.status == status) return;
    if (status == OrderStatus.cancelled) {
      cancel(orderId, note.isEmpty ? 'Cancelled by admin' : note, byAdmin: true);
      return;
    }
    final e = StatusEvent(status, DateTime.now(), note.isEmpty ? 'Updated by Simora support' : note);
    o
      ..status = status
      ..stepStartedAt = e.at
      ..history.add(e);
    _onEvent(o, e);
    notifications.flush();
    _save();
  }

  void setOrderPaused(String orderId, bool paused) {
    _requireAdmin();
    final o = byId(orderId);
    if (o == null || o.paused == paused) return;
    final now = DateTime.now();
    if (paused) {
      o.pausedAt = now;
    } else if (o.pausedAt != null) {
      o.stepStartedAt = o.stepStartedAt.add(now.difference(o.pausedAt!)); // don't count paused time
      o.pausedAt = null;
    }
    o.paused = paused;
    _save();
  }

  void setGlobalPaused(bool paused) {
    _requireAdmin();
    if (config.paused == paused) return;
    final now = DateTime.now();
    if (paused) {
      tick(); // settle anything already due before freezing
      config.pausedAt = now;
    } else if (config.pausedAt != null) {
      final gap = now.difference(config.pausedAt!);
      for (final o in orders) {
        if (!o.paused) o.stepStartedAt = o.stepStartedAt.add(gap);
      }
      config.pausedAt = null;
    }
    config.paused = paused;
    _save();
  }

  void updateConfig({Map<OrderStatus, int>? intervals, int? failChance, int? returnWindowDays}) {
    _requireAdmin();
    if (intervals != null) config.intervals = {...config.intervals, ...intervals};
    if (failChance != null) config.failChance = failChance.clamp(0, 100);
    if (returnWindowDays != null) config.returnWindowDays = returnWindowDays;
    _save();
  }

  /// Manual refund for paid orders (e.g. goodwill). Marks payment refunded.
  String? refund(String orderId) {
    _requireAdmin();
    final o = byId(orderId);
    if (o == null) return 'Order not found';
    if (o.paymentStatus != PaymentStatus.paid) return 'Only paid orders can be refunded';
    _refundIfPaid(o);
    notifications.push(userId: o.userId, title: 'Refund of ${money(o.total)} issued', body: 'Refund for ${o.id} sent to ${o.payment.label} (simulated)', kind: NoticeKind.payment, orderId: o.id);
    _save();
    return null;
  }

  void markPaid(String orderId) {
    _requireAdmin();
    final o = byId(orderId);
    if (o == null || o.paymentStatus != PaymentStatus.pending) return;
    o.paymentStatus = PaymentStatus.paid;
    _addTxn(o.userId, o.id, o.payment, o.total, TxnType.payment, 'Marked paid by admin');
    _save();
  }

  // -------------------------------------------------------------- demo data

  /// Backfills two weeks of history so analytics and order lists are not empty.
  void seedDemo() {
    if (orders.isNotEmpty || catalog.products.isEmpty) return;
    final customers = auth.customers;
    if (customers.isEmpty) return;
    final products = catalog.products.where((p) => p.price < 60000).toList();
    final demo = customers.firstWhere((u) => u.email == demoCustomerEmail, orElse: () => customers.first);
    final now = DateTime.now();

    Order make(AppUser u, DateTime placed, OrderStatus target, {PaymentMethod? pay, Duration gap = const Duration(hours: 5)}) {
      final items = <OrderItem>[];
      for (var k = 0, n = 1 + _rng.nextInt(3); k < n; k++) {
        final p = products[_rng.nextInt(products.length)];
        if (items.any((i) => i.productId == p.id)) continue;
        items.add(OrderItem(productId: p.id, title: p.title, image: p.thumbnail, variant: '', unitPrice: p.finalPrice, qty: 1 + _rng.nextInt(2)));
      }
      final method = pay ?? PaymentMethod.values[_rng.nextInt(PaymentMethod.values.length)];
      final addr = u.defaultAddress!;
      final subtotal = items.fold(0, (s, i) => s + i.total);
      final o = Order(
        id: 'SM${DateFormat('yyMMdd').format(placed)}${randomDigits(4)}',
        trackingId: 'SMX${randomDigits(9)}',
        userId: u.id,
        customerName: u.name,
        items: items,
        address: addr,
        delivery: DeliveryMethod.standard,
        payment: method,
        paymentStatus: method == PaymentMethod.cod ? PaymentStatus.pending : PaymentStatus.paid,
        subtotal: subtotal,
        discount: 0,
        shipping: subtotal > 999 ? 0 : 60,
        placedAt: placed,
        courier: _courier(addr),
        deliveryOtp: randomDigits(4),
        status: OrderStatus.placed,
        history: [StatusEvent(OrderStatus.placed, placed, 'We received your order')],
        stepStartedAt: placed,
      );
      if (method != PaymentMethod.cod) {
        _addTxn(u.id, o.id, method, o.total, TxnType.payment, '${method.label} (simulated)', at: placed);
      }
      var t = placed;
      if (target == OrderStatus.cancelled) {
        t = t.add(const Duration(hours: 2));
        o
          ..status = OrderStatus.cancelled
          ..cancelReason = 'Changed my mind'
          ..history.add(StatusEvent(OrderStatus.cancelled, t, 'Cancelled by you: Changed my mind'));
        _refundIfPaid(o, at: t);
        _returnPoints(o, t);
      } else {
        final stop = OrderStatus.journey.indexOf(target == OrderStatus.refunded ? OrderStatus.delivered : target);
        for (var s = 1; s <= stop; s++) {
          t = t.add(gap);
          final st = OrderStatus.journey[s];
          o
            ..status = st
            ..history.add(StatusEvent(st, t, st == OrderStatus.delivered ? 'Delivered and verified with OTP' : journeyNote(st, o)));
        }
        if (o.status == OrderStatus.delivered && o.paymentStatus == PaymentStatus.pending) {
          o.paymentStatus = PaymentStatus.paid;
          _addTxn(u.id, o.id, method, o.total, TxnType.payment, 'Cash collected by ${o.courier.rider}', at: t);
        }
        if (o.status == OrderStatus.delivered) _awardPoints(o, t);
        if (target == OrderStatus.refunded) {
          o.returnReason = 'Item not as described';
          for (final st in [OrderStatus.returnRequested, OrderStatus.returned, OrderStatus.refunded]) {
            t = t.add(const Duration(hours: 20));
            o
              ..status = st
              ..history.add(StatusEvent(st, t, st == OrderStatus.refunded ? 'Refund issued to original payment method' : 'Return in progress'));
          }
          _refundIfPaid(o, at: t);
          _returnPoints(o, t);
        _returnPoints(o, t);
        }
      }
      o.stepStartedAt = t;
      return o;
    }

    final seeded = <Order>[];
    for (var d = 14; d >= 2; d--) {
      for (var k = 0, n = 1 + _rng.nextInt(3); k < n; k++) {
        final u = customers[_rng.nextInt(customers.length)];
        final roll = _rng.nextInt(100);
        final target = roll < 10 ? OrderStatus.cancelled : (roll < 14 ? OrderStatus.refunded : OrderStatus.delivered);
        seeded.add(make(u, now.subtract(Duration(days: d, hours: _rng.nextInt(10))), target));
      }
    }
    // Live orders for the demo account: these keep progressing in real time.
    seeded.add(make(demo, now.subtract(const Duration(days: 3)), OrderStatus.delivered, pay: PaymentMethod.bkash));
    seeded.add(make(demo, now.subtract(const Duration(minutes: 8)), OrderStatus.inTransit, pay: PaymentMethod.card, gap: const Duration(minutes: 1)));
    seeded.add(make(demo, now.subtract(const Duration(minutes: 2)), OrderStatus.confirmed, pay: PaymentMethod.cod, gap: const Duration(seconds: 50)));
    seeded.sort((a, b) => b.placedAt.compareTo(a.placedAt));
    orders = seeded;
    transactions.sort((a, b) => b.at.compareTo(a.at));
    notifications.push(title: 'Welcome to Simora', body: 'This is a demo marketplace. Payments and deliveries are simulated. Have fun!', kind: NoticeKind.system, at: now.subtract(const Duration(days: 1)), save: false);
    notifications.push(title: 'Flash Sale is live ⚡', body: 'Up to 30% off on top picks. Use code WELCOME10 for an extra 10%.', kind: NoticeKind.promo, at: now.subtract(const Duration(hours: 3)));
    _save();
  }

  void reset() {
    orders = [];
    transactions = [];
    config = DeliveryConfig.defaults();
    notifyListeners();
  }
}
