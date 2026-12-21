import 'package:flutter/foundation.dart';

import '../data/local_store.dart';
import '../data/models.dart';
import 'catalog_controller.dart';

/// Cart, saved-for-later, wishlist and recently viewed. Stored per device.
class ShoppingController extends ChangeNotifier {
  final LocalStore _store;
  final CatalogController catalog;

  List<CartItem> _items = [];
  List<String> wishlist = [];
  List<String> recentlyViewed = [];
  List<String> compare = []; // up to [maxCompare] product ids
  Coupon? coupon;

  static const maxCompare = 3;

  ShoppingController(this._store, this.catalog) {
    final j = _store.read('shopping') as Map<String, dynamic>?;
    if (j != null) {
      _items = [for (final i in j['cart'] ?? const []) CartItem.fromJson(i)];
      wishlist = List<String>.from(j['wishlist'] ?? const []);
      recentlyViewed = List<String>.from(j['recent'] ?? const []);
      compare = List<String>.from(j['compare'] ?? const []);
      final code = j['coupon'] as String?;
      if (code != null) coupon = catalog.coupons.where((c) => c.code == code).firstOrNull;
    }
    catalog.addListener(_dropMissing);
  }

  void _save() {
    _store.write('shopping', {
      'cart': [for (final i in _items) i.toJson()],
      'wishlist': wishlist,
      'recent': recentlyViewed,
      'compare': compare,
      'coupon': coupon?.code,
    });
    notifyListeners();
  }

  /// Drop references to products the admin deleted.
  void _dropMissing() {
    if (!catalog.loaded) return;
    final before = _items.length + wishlist.length + recentlyViewed.length + compare.length;
    _items.removeWhere((i) => catalog.byId(i.productId) == null);
    wishlist = wishlist.where((id) => catalog.byId(id) != null).toList();
    recentlyViewed = recentlyViewed.where((id) => catalog.byId(id) != null).toList();
    compare = compare.where((id) => catalog.byId(id) != null).toList();
    if (before != _items.length + wishlist.length + recentlyViewed.length + compare.length) _save();
  }

  // -------------------------------------------------------------- cart

  /// Items in the cart (not saved for later), with live prices.
  List<CartItem> get cartItems => _items.where((i) => !i.savedForLater).map(_live).toList();
  List<CartItem> get savedItems => _items.where((i) => i.savedForLater).map(_live).toList();

  CartItem _live(CartItem i) {
    final p = catalog.byId(i.productId);
    return CartItem(
      productId: i.productId,
      variant: i.variant,
      unitPrice: p == null ? i.unitPrice : catalog.unitPrice(p, i.variant),
      qty: i.qty,
      savedForLater: i.savedForLater,
    );
  }

  int get cartCount => cartItems.fold(0, (s, i) => s + i.qty);
  int get subtotal => cartItems.fold(0, (s, i) => s + i.unitPrice * i.qty);

  /// Problems that block checkout (out of stock, unpublished).
  List<String> get cartIssues {
    final out = <String>[];
    for (final i in cartItems) {
      final p = catalog.byId(i.productId);
      if (p == null || !p.active) {
        out.add('${p?.title ?? 'An item'} is no longer available');
      } else if (p.stock < i.qty) {
        out.add(p.stock == 0 ? '${p.title} is out of stock' : 'Only ${p.stock} left of ${p.title}');
      }
    }
    return out;
  }

  int quantityOf(String productId) => cartItems.where((i) => i.productId == productId).fold(0, (s, i) => s + i.qty);

  /// Adds or increments. Returns an error message if stock is insufficient.
  String? addToCart(Product p, {String variant = '', int qty = 1}) {
    final existing = _items.where((i) => i.productId == p.id && i.variant == variant).firstOrNull;
    final want = (existing?.qty ?? 0) + qty;
    if (!p.inStock) return 'Out of stock';
    if (want > p.stock) return 'Only ${p.stock} in stock';
    if (existing != null) {
      existing
        ..qty = want
        ..savedForLater = false;
    } else {
      _items.add(CartItem(productId: p.id, variant: variant, unitPrice: catalog.unitPrice(p, variant), qty: qty));
    }
    _revalidateCoupon();
    _save();
    return null;
  }

  CartItem? _find(String key) => _items.where((i) => i.key == key).firstOrNull;

  String? setQty(String key, int qty) {
    final i = _find(key);
    if (i == null) return null;
    final p = catalog.byId(i.productId);
    if (qty < 1) return null;
    if (p != null && qty > p.stock) return 'Only ${p.stock} in stock';
    if (qty > 20) return 'Max 20 per item';
    i.qty = qty;
    _revalidateCoupon();
    _save();
    return null;
  }

  void remove(String key) {
    _items.removeWhere((i) => i.key == key);
    _revalidateCoupon();
    _save();
  }

  void toggleSaveForLater(String key) {
    final i = _find(key);
    if (i == null) return;
    i.savedForLater = !i.savedForLater;
    _revalidateCoupon();
    _save();
  }

  /// Removes items that were just ordered (cart checkout).
  void clearCart() {
    _items.removeWhere((i) => !i.savedForLater);
    coupon = null;
    _save();
  }

  // -------------------------------------------------------------- coupon

  String? applyCoupon(String code) {
    final (c, err) = catalog.validateCoupon(code, subtotal);
    if (err != null) return err;
    coupon = c;
    _save();
    return null;
  }

  void removeCoupon() {
    coupon = null;
    _save();
  }

  void _revalidateCoupon() {
    if (coupon == null) return;
    if (catalog.validateCoupon(coupon!.code, subtotal).$2 != null) coupon = null;
  }

  // -------------------------------------------------------------- wishlist / recent

  bool isWished(String id) => wishlist.contains(id);

  void toggleWish(String id) {
    // New list instances so context.select() sees a change.
    wishlist = wishlist.contains(id) ? wishlist.where((x) => x != id).toList() : [id, ...wishlist];
    _save();
  }

  void markViewed(String id) {
    recentlyViewed = [id, ...recentlyViewed.where((x) => x != id)].take(20).toList();
    _save();
  }

  // -------------------------------------------------------------- compare

  bool isCompared(String id) => compare.contains(id);

  /// Toggles a product in the comparison. Returns an error when the list is full.
  String? toggleCompare(String id) {
    if (compare.contains(id)) {
      compare = compare.where((x) => x != id).toList();
    } else {
      if (compare.length >= maxCompare) return 'You can compare up to $maxCompare products';
      compare = [...compare, id];
    }
    _save();
    return null;
  }

  void clearCompare() {
    compare = [];
    _save();
  }

  void clearRecent() {
    recentlyViewed = [];
    _save();
  }

  void reset() {
    _items = [];
    wishlist = [];
    recentlyViewed = [];
    compare = [];
    coupon = null;
    notifyListeners();
  }
}
