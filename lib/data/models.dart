// Plain data models with JSON (de)serialization. No Flutter imports here.

class ProductCategory {
  final String id;
  String name;
  String icon; // lucide icon key, resolved in widgets/category_icon.dart

  ProductCategory({required this.id, required this.name, required this.icon});

  factory ProductCategory.fromJson(Map<String, dynamic> j) => ProductCategory(id: j['id'], name: j['name'], icon: j['icon']);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'icon': icon};
}

class VariantOption {
  final String label;
  final int delta; // price difference in BDT

  const VariantOption(this.label, this.delta);
  factory VariantOption.fromJson(Map<String, dynamic> j) => VariantOption(j['label'], (j['delta'] as num).toInt());
  Map<String, dynamic> toJson() => {'label': label, 'delta': delta};
}

class VariantGroup {
  final String name;
  final List<VariantOption> options;

  const VariantGroup(this.name, this.options);
  factory VariantGroup.fromJson(Map<String, dynamic> j) =>
      VariantGroup(j['name'], [for (final o in j['options']) VariantOption.fromJson(o)]);
  Map<String, dynamic> toJson() => {'name': name, 'options': [for (final o in options) o.toJson()]};
}

class Review {
  final int rating;
  final String comment;
  final String name;
  final DateTime date;

  const Review({required this.rating, required this.comment, required this.name, required this.date});
  factory Review.fromJson(Map<String, dynamic> j) =>
      Review(rating: j['rating'], comment: j['comment'], name: j['name'], date: DateTime.parse(j['date']));
  Map<String, dynamic> toJson() => {'rating': rating, 'comment': comment, 'name': name, 'date': date.toIso8601String()};
}

class Product {
  final String id;
  String title;
  String description;
  String categoryId;
  String brand;
  int price; // selling price, BDT
  int mrp; // list price before discount
  double rating;
  int stock;
  List<String> tags;
  String thumbnail;
  List<String> images;
  List<VariantGroup> variants;
  Map<String, String> specs;
  List<Review> reviews;
  int sold;
  bool active; // admin can unpublish
  bool featured;
  int flashPercent; // >0 means part of flash sale; extra % off on price
  DateTime createdAt;

  Product({
    required this.id,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.brand,
    required this.price,
    required this.mrp,
    required this.rating,
    required this.stock,
    required this.tags,
    required this.thumbnail,
    required this.images,
    required this.variants,
    required this.specs,
    required this.reviews,
    required this.sold,
    required this.createdAt,
    this.active = true,
    this.featured = false,
    this.flashPercent = 0,
  });

  /// Price the customer pays for the base variant, after flash sale.
  int get finalPrice => flashPercent > 0 ? (price * (100 - flashPercent) / 100).round() : price;
  int get discountPercent => mrp > finalPrice ? ((mrp - finalPrice) * 100 / mrp).round() : 0;
  bool get inStock => stock > 0;
  int get reviewCount => reviews.length;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'],
        title: j['title'],
        description: j['description'],
        categoryId: j['categoryId'],
        brand: j['brand'],
        price: (j['price'] as num).toInt(),
        mrp: (j['mrp'] as num).toInt(),
        rating: (j['rating'] as num).toDouble(),
        stock: (j['stock'] as num).toInt(),
        tags: List<String>.from(j['tags'] ?? const []),
        thumbnail: j['thumbnail'],
        images: List<String>.from(j['images'] ?? const []),
        variants: [for (final v in j['variants'] ?? const []) VariantGroup.fromJson(v)],
        specs: Map<String, String>.from(j['specs'] ?? const {}),
        reviews: [for (final r in j['reviews'] ?? const []) Review.fromJson(r)],
        sold: (j['sold'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(j['createdAt']),
        active: j['active'] ?? true,
        featured: j['featured'] ?? false,
        flashPercent: (j['flashPercent'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'categoryId': categoryId,
        'brand': brand,
        'price': price,
        'mrp': mrp,
        'rating': rating,
        'stock': stock,
        'tags': tags,
        'thumbnail': thumbnail,
        'images': images,
        'variants': [for (final v in variants) v.toJson()],
        'specs': specs,
        'reviews': [for (final r in reviews) r.toJson()],
        'sold': sold,
        'createdAt': createdAt.toIso8601String(),
        'active': active,
        'featured': featured,
        'flashPercent': flashPercent,
      };
}

class Address {
  final String id;
  String label; // Home, Office
  String name;
  String phone;
  String line; // house, road
  String area;
  String city;
  bool isDefault;

  Address({
    required this.id,
    required this.label,
    required this.name,
    required this.phone,
    required this.line,
    required this.area,
    required this.city,
    this.isDefault = false,
  });

  String get full => '$line, $area, $city';

  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'],
        label: j['label'],
        name: j['name'],
        phone: j['phone'],
        line: j['line'],
        area: j['area'],
        city: j['city'],
        isDefault: j['isDefault'] ?? false,
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'name': name,
        'phone': phone,
        'line': line,
        'area': area,
        'city': city,
        'isDefault': isDefault,
      };
}

enum PointsKind { earn, redeem, refund, reversal, bonus, adjust }

class PointsEntry {
  final int delta; // + earned/returned, - spent/reversed
  final PointsKind kind;
  final String reason;
  final DateTime at;
  final String? orderId;

  const PointsEntry({required this.delta, required this.kind, required this.reason, required this.at, this.orderId});

  factory PointsEntry.fromJson(Map<String, dynamic> j) => PointsEntry(
        delta: j['delta'],
        kind: PointsKind.values.byName(j['kind']),
        reason: j['reason'],
        at: DateTime.parse(j['at']),
        orderId: j['orderId'],
      );
  Map<String, dynamic> toJson() => {'delta': delta, 'kind': kind.name, 'reason': reason, 'at': at.toIso8601String(), 'orderId': orderId};
}

enum Role { customer, admin }

class AppUser {
  final String id;
  String name;
  String email;
  String phone;
  String passwordHash;
  final String salt;
  Role role;
  bool blocked;
  List<Address> addresses;
  final DateTime createdAt;
  int points; // current loyalty balance
  List<PointsEntry> pointsLog; // newest first

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.passwordHash,
    required this.salt,
    required this.createdAt,
    this.role = Role.customer,
    this.blocked = false,
    this.points = 0,
    List<Address>? addresses,
    List<PointsEntry>? pointsLog,
  })  : addresses = addresses ?? [],
        pointsLog = pointsLog ?? [];

  /// Total points ever earned (drives tier); redemptions don't lower it.
  int get lifetimePoints => pointsLog.where((e) => e.kind == PointsKind.earn || e.kind == PointsKind.bonus).fold(0, (s, e) => s + e.delta);

  bool get isAdmin => role == Role.admin;
  Address? get defaultAddress =>
      addresses.isEmpty ? null : addresses.firstWhere((a) => a.isDefault, orElse: () => addresses.first);
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'],
        name: j['name'],
        email: j['email'],
        phone: j['phone'] ?? '',
        passwordHash: j['passwordHash'],
        salt: j['salt'],
        createdAt: DateTime.parse(j['createdAt']),
        role: Role.values.byName(j['role'] ?? 'customer'),
        blocked: j['blocked'] ?? false,
        points: j['points'] ?? 0,
        pointsLog: [for (final e in j['pointsLog'] ?? const []) PointsEntry.fromJson(e)],
        addresses: [for (final a in j['addresses'] ?? const []) Address.fromJson(a)],
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'passwordHash': passwordHash,
        'salt': salt,
        'createdAt': createdAt.toIso8601String(),
        'role': role.name,
        'blocked': blocked,
        'points': points,
        'pointsLog': [for (final e in pointsLog) e.toJson()],
        'addresses': [for (final a in addresses) a.toJson()],
      };
}

class CartItem {
  final String productId;
  final String variant; // e.g. "256 GB · Blue"; empty when no variants
  final int unitPrice; // base finalPrice + variant deltas, recomputed on read
  int qty;
  bool savedForLater;

  CartItem({required this.productId, required this.variant, required this.unitPrice, this.qty = 1, this.savedForLater = false});

  String get key => '$productId|$variant';

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        productId: j['productId'],
        variant: j['variant'] ?? '',
        unitPrice: (j['unitPrice'] as num).toInt(),
        qty: j['qty'],
        savedForLater: j['savedForLater'] ?? false,
      );
  Map<String, dynamic> toJson() =>
      {'productId': productId, 'variant': variant, 'unitPrice': unitPrice, 'qty': qty, 'savedForLater': savedForLater};
}

enum CouponType { percent, flat, freeShipping }

class Coupon {
  final String code;
  CouponType type;
  int value; // percent or BDT
  int minSpend;
  int maxDiscount; // 0 = no cap
  String description;
  bool active;
  DateTime? expiresAt;

  Coupon({
    required this.code,
    required this.type,
    required this.value,
    required this.description,
    this.minSpend = 0,
    this.maxDiscount = 0,
    this.active = true,
    this.expiresAt,
  });

  bool get expired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  /// Discount on [subtotal]; shipping discount is handled by caller for freeShipping.
  int discountFor(int subtotal) {
    switch (type) {
      case CouponType.percent:
        final d = (subtotal * value / 100).round();
        return maxDiscount > 0 && d > maxDiscount ? maxDiscount : d;
      case CouponType.flat:
        return value > subtotal ? subtotal : value;
      case CouponType.freeShipping:
        return 0;
    }
  }

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        code: j['code'],
        type: CouponType.values.byName(j['type']),
        value: j['value'],
        description: j['description'],
        minSpend: j['minSpend'] ?? 0,
        maxDiscount: j['maxDiscount'] ?? 0,
        active: j['active'] ?? true,
        expiresAt: j['expiresAt'] == null ? null : DateTime.parse(j['expiresAt']),
      );
  Map<String, dynamic> toJson() => {
        'code': code,
        'type': type.name,
        'value': value,
        'description': description,
        'minSpend': minSpend,
        'maxDiscount': maxDiscount,
        'active': active,
        'expiresAt': expiresAt?.toIso8601String(),
      };
}

// ---------------------------------------------------------------- Orders

enum OrderStatus {
  placed('Order Placed'),
  confirmed('Confirmed'),
  processing('Processing'),
  packed('Packed'),
  shipped('Shipped'),
  inTransit('In Transit'),
  outForDelivery('Out for Delivery'),
  delivered('Delivered'),
  deliveryFailed('Delivery Failed'),
  cancelled('Cancelled'),
  returnRequested('Return Requested'),
  returned('Returned'),
  refunded('Refunded');

  final String label;
  const OrderStatus(this.label);

  /// The happy-path journey, in order.
  static const journey = [placed, confirmed, processing, packed, shipped, inTransit, outForDelivery, delivered];

  bool get isFinal => this == delivered || this == cancelled || this == refunded || this == returned;
  bool get isActive => !isFinal && this != returnRequested;
  bool get cancellable => index <= packed.index;
}

enum DeliveryMethod {
  standard('Standard Delivery', '3–5 days', 60),
  express('Express Delivery', 'Next day', 150),
  pickup('Pickup Point', 'Collect in 2 days', 0);

  final String label;
  final String eta;
  final int fee;
  const DeliveryMethod(this.label, this.eta, this.fee);
}

enum PaymentMethod {
  cod('Cash on Delivery'),
  card('Credit / Debit Card'),
  bkash('bKash'),
  nagad('Nagad');

  final String label;
  const PaymentMethod(this.label);
}

enum PaymentStatus { pending, paid, failed, refunded }

class OrderItem {
  final String productId;
  final String title;
  final String image;
  final String variant;
  final int unitPrice;
  final int qty;
  bool reviewed;

  OrderItem({
    required this.productId,
    required this.title,
    required this.image,
    required this.variant,
    required this.unitPrice,
    required this.qty,
    this.reviewed = false,
  });

  int get total => unitPrice * qty;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        productId: j['productId'],
        title: j['title'],
        image: j['image'],
        variant: j['variant'] ?? '',
        unitPrice: j['unitPrice'],
        qty: j['qty'],
        reviewed: j['reviewed'] ?? false,
      );
  Map<String, dynamic> toJson() => {
        'productId': productId,
        'title': title,
        'image': image,
        'variant': variant,
        'unitPrice': unitPrice,
        'qty': qty,
        'reviewed': reviewed,
      };
}

class StatusEvent {
  final OrderStatus status;
  final DateTime at;
  final String note;

  const StatusEvent(this.status, this.at, [this.note = '']);
  factory StatusEvent.fromJson(Map<String, dynamic> j) =>
      StatusEvent(OrderStatus.values.byName(j['status']), DateTime.parse(j['at']), j['note'] ?? '');
  Map<String, dynamic> toJson() => {'status': status.name, 'at': at.toIso8601String(), 'note': note};
}

class Courier {
  final String company;
  final String rider;
  final String phone;
  final String hub;

  const Courier({required this.company, required this.rider, required this.phone, required this.hub});
  factory Courier.fromJson(Map<String, dynamic> j) =>
      Courier(company: j['company'], rider: j['rider'], phone: j['phone'], hub: j['hub']);
  Map<String, dynamic> toJson() => {'company': company, 'rider': rider, 'phone': phone, 'hub': hub};
}

class Order {
  final String id; // human-readable order number
  final String trackingId;
  final String userId;
  final String customerName;
  final List<OrderItem> items;
  final Address address;
  final DeliveryMethod delivery;
  final PaymentMethod payment;
  PaymentStatus paymentStatus;
  final int subtotal;
  final int discount;
  final int shipping;
  final String? couponCode;
  final DateTime placedAt;
  final Courier courier;
  final String deliveryOtp;
  OrderStatus status;
  List<StatusEvent> history;

  /// When the clock for the current status started. Next automatic step fires at
  /// stepStartedAt + interval(status). Shifted forward on resume after a pause.
  DateTime stepStartedAt;
  bool paused; // per-order automation pause
  DateTime? pausedAt;
  int failedAttempts;
  String? cancelReason;
  String? returnReason;
  final int pointsUsed; // loyalty points redeemed (1 pt = ৳1)
  int pointsEarned; // awarded on delivery, reversed on refund

  Order({
    required this.id,
    required this.trackingId,
    required this.userId,
    required this.customerName,
    required this.items,
    required this.address,
    required this.delivery,
    required this.payment,
    required this.paymentStatus,
    required this.subtotal,
    required this.discount,
    required this.shipping,
    required this.placedAt,
    required this.courier,
    required this.deliveryOtp,
    required this.status,
    required this.history,
    required this.stepStartedAt,
    this.couponCode,
    this.paused = false,
    this.pausedAt,
    this.failedAttempts = 0,
    this.cancelReason,
    this.returnReason,
    this.pointsUsed = 0,
    this.pointsEarned = 0,
  });

  int get total => subtotal - discount - pointsUsed + shipping;
  int get itemCount => items.fold(0, (s, i) => s + i.qty);
  DateTime? timeOf(OrderStatus s) {
    for (final e in history.reversed) {
      if (e.status == s) return e.at;
    }
    return null;
  }

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'],
        trackingId: j['trackingId'],
        userId: j['userId'],
        customerName: j['customerName'] ?? '',
        items: [for (final i in j['items']) OrderItem.fromJson(i)],
        address: Address.fromJson(j['address']),
        delivery: DeliveryMethod.values.byName(j['delivery']),
        payment: PaymentMethod.values.byName(j['payment']),
        paymentStatus: PaymentStatus.values.byName(j['paymentStatus']),
        subtotal: j['subtotal'],
        discount: j['discount'],
        shipping: j['shipping'],
        couponCode: j['couponCode'],
        placedAt: DateTime.parse(j['placedAt']),
        courier: Courier.fromJson(j['courier']),
        deliveryOtp: j['deliveryOtp'],
        status: OrderStatus.values.byName(j['status']),
        history: [for (final e in j['history']) StatusEvent.fromJson(e)],
        stepStartedAt: DateTime.parse(j['stepStartedAt']),
        paused: j['paused'] ?? false,
        pausedAt: j['pausedAt'] == null ? null : DateTime.parse(j['pausedAt']),
        failedAttempts: j['failedAttempts'] ?? 0,
        cancelReason: j['cancelReason'],
        returnReason: j['returnReason'],
        pointsUsed: j['pointsUsed'] ?? 0,
        pointsEarned: j['pointsEarned'] ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackingId': trackingId,
        'userId': userId,
        'customerName': customerName,
        'items': [for (final i in items) i.toJson()],
        'address': address.toJson(),
        'delivery': delivery.name,
        'payment': payment.name,
        'paymentStatus': paymentStatus.name,
        'subtotal': subtotal,
        'discount': discount,
        'shipping': shipping,
        'couponCode': couponCode,
        'placedAt': placedAt.toIso8601String(),
        'courier': courier.toJson(),
        'deliveryOtp': deliveryOtp,
        'status': status.name,
        'history': [for (final e in history) e.toJson()],
        'stepStartedAt': stepStartedAt.toIso8601String(),
        'paused': paused,
        'pausedAt': pausedAt?.toIso8601String(),
        'failedAttempts': failedAttempts,
        'cancelReason': cancelReason,
        'returnReason': returnReason,
        'pointsUsed': pointsUsed,
        'pointsEarned': pointsEarned,
      };
}

enum TxnType { payment, refund }

enum TxnStatus { success, failed, pending }

class Transaction {
  final String id;
  final String userId;
  final String? orderId;
  final PaymentMethod method;
  final int amount;
  final TxnType type;
  TxnStatus status;
  final DateTime at;
  final String reference; // dummy gateway reference
  final String detail; // e.g. "Visa •••• 4242", "bKash 01XXX-XXX789"

  Transaction({
    required this.id,
    required this.userId,
    required this.method,
    required this.amount,
    required this.type,
    required this.status,
    required this.at,
    required this.reference,
    required this.detail,
    this.orderId,
  });

  factory Transaction.fromJson(Map<String, dynamic> j) => Transaction(
        id: j['id'],
        userId: j['userId'],
        orderId: j['orderId'],
        method: PaymentMethod.values.byName(j['method']),
        amount: j['amount'],
        type: TxnType.values.byName(j['type']),
        status: TxnStatus.values.byName(j['status']),
        at: DateTime.parse(j['at']),
        reference: j['reference'],
        detail: j['detail'] ?? '',
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'orderId': orderId,
        'method': method.name,
        'amount': amount,
        'type': type.name,
        'status': status.name,
        'at': at.toIso8601String(),
        'reference': reference,
        'detail': detail,
      };
}

enum NoticeKind { order, promo, payment, system }

class AppNotification {
  final String id;
  final String? userId; // null = broadcast to everyone
  final String title;
  final String body;
  final NoticeKind kind;
  final DateTime at;
  final String? orderId;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.kind,
    required this.at,
    this.userId,
    this.orderId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'],
        userId: j['userId'],
        title: j['title'],
        body: j['body'],
        kind: NoticeKind.values.byName(j['kind']),
        at: DateTime.parse(j['at']),
        orderId: j['orderId'],
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'title': title,
        'body': body,
        'kind': kind.name,
        'at': at.toIso8601String(),
        'orderId': orderId,
      };
}

/// Automatic delivery configuration (admin editable).
class DeliveryConfig {
  /// Seconds to wait in each status before auto-advancing. Keyed by status name.
  Map<OrderStatus, int> intervals;
  bool paused; // global automation pause
  DateTime? pausedAt;
  int failChance; // % chance an Out-for-Delivery attempt fails
  int returnWindowDays;

  DeliveryConfig({required this.intervals, this.paused = false, this.pausedAt, this.failChance = 10, this.returnWindowDays = 7});

  static Map<OrderStatus, int> preset(String name) {
    final s = switch (name) {
      'fast' => [10, 10, 10, 10, 10, 10, 10],
      'realistic' => [600, 3600, 7200, 14400, 28800, 14400, 7200],
      _ => [30, 60, 90, 120, 180, 120, 90], // demo: ~12 min end to end
    };
    return {
      OrderStatus.placed: s[0],
      OrderStatus.confirmed: s[1],
      OrderStatus.processing: s[2],
      OrderStatus.packed: s[3],
      OrderStatus.shipped: s[4],
      OrderStatus.inTransit: s[5],
      OrderStatus.outForDelivery: s[6],
      // non-journey automatic steps
      OrderStatus.deliveryFailed: s[6],
      OrderStatus.returnRequested: s[2],
      OrderStatus.returned: s[1],
    };
  }

  factory DeliveryConfig.defaults() => DeliveryConfig(intervals: preset('demo'));

  Duration intervalFor(OrderStatus s) => Duration(seconds: intervals[s] ?? 60);

  factory DeliveryConfig.fromJson(Map<String, dynamic> j) => DeliveryConfig(
        intervals: {
          ...preset('demo'),
          for (final e in (j['intervals'] as Map).entries) OrderStatus.values.byName(e.key): (e.value as num).toInt(),
        },
        paused: j['paused'] ?? false,
        pausedAt: j['pausedAt'] == null ? null : DateTime.parse(j['pausedAt']),
        failChance: j['failChance'] ?? 10,
        returnWindowDays: j['returnWindowDays'] ?? 7,
      );
  Map<String, dynamic> toJson() => {
        'intervals': {for (final e in intervals.entries) e.key.name: e.value},
        'paused': paused,
        'pausedAt': pausedAt?.toIso8601String(),
        'failChance': failChance,
        'returnWindowDays': returnWindowDays,
      };
}
