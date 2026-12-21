import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../data/local_store.dart';
import '../data/models.dart';

enum SortBy {
  relevance('Relevance'),
  popular('Best selling'),
  newest('Newest'),
  priceLow('Price: Low to High'),
  priceHigh('Price: High to Low'),
  rating('Top rated');

  final String label;
  const SortBy(this.label);
}

class ProductFilter {
  final Set<String> categoryIds;
  final Set<String> brands;
  final int? minPrice;
  final int? maxPrice;
  final double minRating;
  final bool inStockOnly;
  final bool onSaleOnly;

  const ProductFilter({
    this.categoryIds = const {},
    this.brands = const {},
    this.minPrice,
    this.maxPrice,
    this.minRating = 0,
    this.inStockOnly = false,
    this.onSaleOnly = false,
  });

  int get activeCount =>
      (categoryIds.isNotEmpty ? 1 : 0) +
      (brands.isNotEmpty ? 1 : 0) +
      (minPrice != null || maxPrice != null ? 1 : 0) +
      (minRating > 0 ? 1 : 0) +
      (inStockOnly ? 1 : 0) +
      (onSaleOnly ? 1 : 0);

  ProductFilter copyWith({
    Set<String>? categoryIds,
    Set<String>? brands,
    int? Function()? minPrice,
    int? Function()? maxPrice,
    double? minRating,
    bool? inStockOnly,
    bool? onSaleOnly,
  }) =>
      ProductFilter(
        categoryIds: categoryIds ?? this.categoryIds,
        brands: brands ?? this.brands,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        minRating: minRating ?? this.minRating,
        inStockOnly: inStockOnly ?? this.inStockOnly,
        onSaleOnly: onSaleOnly ?? this.onSaleOnly,
      );
}

/// Products, categories and coupons. Admin mutations persist the full catalog.
class CatalogController extends ChangeNotifier {
  final LocalStore _store;
  List<ProductCategory> categories = [];
  List<Product> _products = [];
  List<Coupon> coupons = [];
  bool loaded = false;

  /// Wired to AuthController in main.dart; admin-only mutations check it.
  bool Function() isAdmin = () => false;

  CatalogController(this._store);

  void _requireAdmin() {
    if (!isAdmin()) throw StateError('Admin permission required');
  }

  Future<void> load() async {
    final stored = _store.read('catalog') as Map<String, dynamic>?;
    if (stored != null) {
      _apply(stored);
    } else {
      _apply(jsonDecode(await rootBundle.loadString('assets/data/catalog.json')));
      _decorateSeed();
      _save(notify: false);
    }
    loaded = true;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> j) {
    categories = [for (final c in j['categories']) ProductCategory.fromJson(c)];
    _products = [for (final p in j['products']) Product.fromJson(p)];
    coupons = [for (final c in j['coupons'] ?? const []) Coupon.fromJson(c)];
  }

  /// First-run merchandising: featured picks, flash sale, coupons.
  void _decorateSeed() {
    final byRating = [..._products]..sort((a, b) => b.rating.compareTo(a.rating));
    for (final p in byRating.take(12)) {
      p.featured = true;
    }
    const flash = [10, 15, 20, 25, 30];
    var i = 0;
    for (final p in _products.where((p) => p.price > 500 && p.stock > 5).toList()..sort((a, b) => b.sold.compareTo(a.sold))) {
      if (i >= 10) break;
      p.flashPercent = flash[i % flash.length];
      i++;
    }
    coupons = [
      Coupon(code: 'WELCOME10', type: CouponType.percent, value: 10, maxDiscount: 500, description: '10% off your order, up to ৳500'),
      Coupon(code: 'SAVE200', type: CouponType.flat, value: 200, minSpend: 2000, description: '৳200 off on orders over ৳2,000'),
      Coupon(code: 'FREESHIP', type: CouponType.freeShipping, value: 0, minSpend: 999, description: 'Free delivery on orders over ৳999'),
      Coupon(code: 'MEGA25', type: CouponType.percent, value: 25, minSpend: 10000, maxDiscount: 5000, description: '25% off over ৳10,000, up to ৳5,000'),
    ];
  }

  void _save({bool notify = true}) {
    _store.write('catalog', {
      'categories': [for (final c in categories) c.toJson()],
      'products': [for (final p in _products) p.toJson()],
      'coupons': [for (final c in coupons) c.toJson()],
    });
    if (notify) notifyListeners();
  }

  // -------------------------------------------------------------- queries

  /// Products visible to customers.
  List<Product> get products => _products.where((p) => p.active).toList();

  /// Every product including unpublished ones (admin).
  List<Product> get allProducts => _products;

  Product? byId(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  ProductCategory? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Product> byCategory(String id) => products.where((p) => p.categoryId == id).toList();
  List<Product> get featured => products.where((p) => p.featured).toList();
  List<Product> get flashSale => products.where((p) => p.flashPercent > 0).toList();
  List<Product> get trending => [...products]..sort((a, b) => b.sold.compareTo(a.sold));
  List<Product> get newArrivals => [...products]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<Product> get topRated => [...products]..sort((a, b) => b.rating.compareTo(a.rating));

  List<Product> related(Product p) =>
      products.where((x) => x.categoryId == p.categoryId && x.id != p.id).take(10).toList();

  /// Personal picks from browsing signals. [seedIds] are viewed / wished /
  /// purchased products (most relevant first); [exclude] are never returned.
  /// Scores category and brand affinity, then popularity; falls back to trending.
  List<Product> recommend(List<String> seedIds, {Set<String> exclude = const {}, int limit = 12}) {
    final cat = <String, double>{}, brand = <String, double>{};
    for (var i = 0; i < seedIds.length && i < 30; i++) {
      final p = byId(seedIds[i]);
      if (p == null) continue;
      final w = 1 / (1 + i * .15); // recent signals count more
      cat[p.categoryId] = (cat[p.categoryId] ?? 0) + w;
      brand[p.brand] = (brand[p.brand] ?? 0) + w;
    }
    final skip = {...exclude, ...seedIds};
    if (cat.isEmpty) return trending.where((p) => !skip.contains(p.id)).take(limit).toList();
    final maxSold = products.fold<int>(1, (m, p) => p.sold > m ? p.sold : m);
    final scored = [
      for (final p in products)
        if (!skip.contains(p.id) && p.inStock)
          (p, (cat[p.categoryId] ?? 0) * 3 + (brand[p.brand] ?? 0) * 2 + p.sold / maxSold + p.rating / 5),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final s in scored.take(limit)) s.$1];
  }

  List<String> brandsFor(Set<String> categoryIds) {
    final s = <String>{
      for (final p in products)
        if (categoryIds.isEmpty || categoryIds.contains(p.categoryId)) p.brand,
    };
    return s.toList()..sort();
  }

  /// Flash sale ends at the next 6-hour boundary (rolling demo window).
  DateTime get flashEndsAt {
    final n = DateTime.now();
    final h = (n.hour ~/ 6 + 1) * 6;
    return DateTime(n.year, n.month, n.day).add(Duration(hours: h));
  }

  List<Product> search({String query = '', ProductFilter filter = const ProductFilter(), SortBy sort = SortBy.relevance}) {
    final q = query.trim().toLowerCase();
    final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final scored = <(Product, int)>[];
    for (final p in products) {
      if (filter.categoryIds.isNotEmpty && !filter.categoryIds.contains(p.categoryId)) continue;
      if (filter.brands.isNotEmpty && !filter.brands.contains(p.brand)) continue;
      if (filter.minPrice != null && p.finalPrice < filter.minPrice!) continue;
      if (filter.maxPrice != null && p.finalPrice > filter.maxPrice!) continue;
      if (p.rating < filter.minRating) continue;
      if (filter.inStockOnly && !p.inStock) continue;
      if (filter.onSaleOnly && p.discountPercent == 0) continue;
      var score = 0;
      if (terms.isNotEmpty) {
        final title = p.title.toLowerCase();
        final hay = '$title ${p.brand.toLowerCase()} ${p.tags.join(' ')} ${categoryById(p.categoryId)?.name.toLowerCase() ?? ''}';
        if (!terms.every(hay.contains)) continue;
        score = terms.where(title.contains).length * 2 + (title.startsWith(terms.first) ? 3 : 0);
      }
      scored.add((p, score));
    }
    int cmp((Product, int) a, (Product, int) b) => switch (sort) {
          SortBy.relevance => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : b.$1.sold.compareTo(a.$1.sold),
          SortBy.popular => b.$1.sold.compareTo(a.$1.sold),
          SortBy.newest => b.$1.createdAt.compareTo(a.$1.createdAt),
          SortBy.priceLow => a.$1.finalPrice.compareTo(b.$1.finalPrice),
          SortBy.priceHigh => b.$1.finalPrice.compareTo(a.$1.finalPrice),
          SortBy.rating => b.$1.rating.compareTo(a.$1.rating),
        };
    scored.sort(cmp);
    return [for (final s in scored) s.$1];
  }

  /// Unit price for a product with a variant label like "256 GB · Blue".
  int unitPrice(Product p, String variant) {
    var price = p.finalPrice;
    if (variant.isEmpty) return price;
    final labels = variant.split(' · ').toSet();
    for (final g in p.variants) {
      for (final o in g.options) {
        if (labels.contains(o.label)) price += o.delta;
      }
    }
    return price;
  }

  // -------------------------------------------------------------- coupons

  /// Returns (coupon, error). Error is null when the coupon applies.
  (Coupon?, String?) validateCoupon(String code, int subtotal) {
    final c = coupons.where((c) => c.code == code.trim().toUpperCase()).firstOrNull;
    if (c == null || !c.active) return (null, 'Invalid promo code');
    if (c.expired) return (null, 'This promo code has expired');
    if (subtotal < c.minSpend) return (null, 'Add ${money(c.minSpend - subtotal)} more to use this code');
    return (c, null);
  }

  List<Coupon> get activeCoupons => coupons.where((c) => c.active && !c.expired).toList();

  void saveCoupon(Coupon c) {
    _requireAdmin();
    final i = coupons.indexWhere((x) => x.code == c.code);
    if (i >= 0) {
      coupons[i] = c;
    } else {
      coupons.add(c);
    }
    _save();
  }

  void deleteCoupon(String code) {
    _requireAdmin();
    coupons.removeWhere((c) => c.code == code);
    _save();
  }

  // -------------------------------------------------------------- mutations

  void saveProduct(Product p) {
    _requireAdmin();
    final i = _products.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      _products[i] = p;
    } else {
      _products.insert(0, p);
    }
    _save();
  }

  void deleteProduct(String id) {
    _requireAdmin();
    _products.removeWhere((p) => p.id == id);
    _save();
  }

  void setStock(String id, int stock) {
    _requireAdmin();
    byId(id)?.stock = stock < 0 ? 0 : stock;
    _save();
  }

  /// Decrements stock for placed items. Batched: one write.
  void consumeStock(List<OrderItem> items) {
    for (final i in items) {
      final p = byId(i.productId);
      if (p == null) continue;
      p.stock = (p.stock - i.qty).clamp(0, 1 << 30);
      p.sold += i.qty;
    }
    _save();
  }

  void restoreStock(List<OrderItem> items) {
    for (final i in items) {
      final p = byId(i.productId);
      if (p == null) continue;
      p.stock += i.qty;
      p.sold = (p.sold - i.qty).clamp(0, 1 << 30);
    }
    _save();
  }

  void addReview(String productId, Review r) {
    final p = byId(productId);
    if (p == null) return;
    p.reviews.insert(0, r);
    p.rating = double.parse((p.reviews.fold<int>(0, (s, x) => s + x.rating) / p.reviews.length).toStringAsFixed(1));
    _save();
  }

  void saveCategory(ProductCategory c) {
    _requireAdmin();
    final i = categories.indexWhere((x) => x.id == c.id);
    if (i >= 0) {
      categories[i] = c;
    } else {
      categories.add(c);
    }
    _save();
  }

  /// Fails (returns false) when products still use the category.
  bool deleteCategory(String id) {
    _requireAdmin();
    if (_products.any((p) => p.categoryId == id)) return false;
    categories.removeWhere((c) => c.id == id);
    _save();
    return true;
  }

  String newProductId() => newId('p');

  Future<void> reset() async {
    _store.write('catalog', null);
    loaded = false;
    await _resetFromAsset();
  }

  Future<void> _resetFromAsset() async {
    _apply(jsonDecode(await rootBundle.loadString('assets/data/catalog.json')));
    _decorateSeed();
    _save(notify: false);
    loaded = true;
    notifyListeners();
  }
}
