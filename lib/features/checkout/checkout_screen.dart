import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/loyalty.dart';
import '../../state/orders_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../account/address_screens.dart';
import '../cart/cart_screen.dart';
import 'order_success_screen.dart';
import 'payment_screens.dart';
import 'pricing.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, this.buyNow});

  /// When set, checkout these items directly instead of the cart.
  final List<CartItem>? buyNow;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Address? _address;
  DeliveryMethod _delivery = DeliveryMethod.standard;
  PaymentMethod _payment = PaymentMethod.cod;
  bool _itemsOpen = false;
  bool _placing = false;
  bool _usePoints = false;
  Coupon? _buyNowCoupon;
  String? _promoError;
  final _promo = TextEditingController();

  bool get _isBuyNow => widget.buyNow != null;

  @override
  void initState() {
    super.initState();
    _address = context.read<AuthController>().current?.defaultAddress;
  }

  @override
  void dispose() {
    _promo.dispose();
    super.dispose();
  }

  /// Items with live prices.
  List<CartItem> _items(ShoppingController shop, CatalogController catalog) {
    if (!_isBuyNow) return shop.cartItems;
    return [
      for (final i in widget.buyNow!)
        CartItem(
          productId: i.productId,
          variant: i.variant,
          qty: i.qty,
          unitPrice: catalog.byId(i.productId) == null ? i.unitPrice : catalog.unitPrice(catalog.byId(i.productId)!, i.variant),
        ),
    ];
  }

  /// Points applied to this order: within loyalty limits and never below a ৳0 item total.
  int _pointsFor(AppUser? user, int subtotal, int discount) {
    if (!_usePoints || user == null) return 0;
    return maxRedeemable(user.points, subtotal).clamp(0, (subtotal - discount).clamp(0, subtotal));
  }

  void _applyPromo(ShoppingController shop, int subtotal) {
    final code = _promo.text;
    if (code.trim().isEmpty) return;
    String? err;
    if (_isBuyNow) {
      final (c, e) = context.read<CatalogController>().validateCoupon(code, subtotal);
      err = e;
      if (c != null) _buyNowCoupon = c;
    } else {
      err = shop.applyCoupon(code);
    }
    setState(() => _promoError = err);
    if (err == null) {
      _promo.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _changeAddress() async {
    final user = context.read<AuthController>().current;
    final a = await push<Address>(
      context,
      user == null || user.addresses.isEmpty ? const AddressFormScreen() : const AddressListScreen(selectMode: true),
    );
    if (a != null && mounted) setState(() => _address = a);
  }

  Future<void> _place() async {
    if (!await ensureSignedIn(context) || !mounted) return;
    final auth = context.read<AuthController>();
    final catalog = context.read<CatalogController>();
    final shop = context.read<ShoppingController>();
    final orders = context.read<OrdersController>();
    final user = auth.current!;

    final address = user.addresses.where((a) => a.id == _address?.id).firstOrNull ?? user.defaultAddress;
    if (address == null) {
      toast(context, 'Add a delivery address to continue');
      return;
    }
    final items = _items(shop, catalog);
    if (items.isEmpty) {
      toast(context, 'Nothing to checkout');
      return;
    }

    // Re-check stock right before placing.
    final problems = <String>[];
    for (final i in items) {
      final p = catalog.byId(i.productId);
      if (p == null || !p.active) {
        problems.add('An item is no longer available');
      } else if (p.stock < i.qty) {
        problems.add(p.stock == 0 ? '${p.title} is out of stock' : 'Only ${p.stock} left of ${p.title}');
      }
    }
    if (problems.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Some items need attention'),
          content: Text(problems.join('\n')),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }

    final coupon = _isBuyNow ? _buyNowCoupon : shop.coupon;
    final subtotal = items.fold(0, (s, i) => s + i.unitPrice * i.qty);
    final discount = coupon?.discountFor(subtotal) ?? 0;
    final shipping = shippingFee(_delivery, subtotal, coupon);
    final points = _pointsFor(user, subtotal, discount);
    final total = subtotal - discount - points + shipping;

    setState(() => _placing = true);
    PaymentResult? result;
    if (_payment == PaymentMethod.card) {
      result = await showCardPaymentSheet(context, amount: total);
    } else if (_payment != PaymentMethod.cod) {
      result = await push<PaymentResult>(context, WalletPaymentScreen(method: _payment, amount: total));
    }
    if (!mounted) return;
    setState(() => _placing = false);

    if (_payment != PaymentMethod.cod) {
      if (result == null) return; // user cancelled
      if (!result.success) {
        orders.recordFailedPayment(userId: user.id, method: _payment, amount: total, detail: result.detail);
        final retry = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            icon: Icon(LucideIcons.circleX, color: c.scheme.error),
            title: const Text('Payment failed'),
            content: Text('${result!.message}\nNo order was placed.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Choose another method')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Retry')),
            ],
          ),
        );
        if (retry == true && mounted) _place();
        return;
      }
    }

    final order = orders.placeOrder(
      user: user,
      items: [
        for (final i in items)
          OrderItem(
            productId: i.productId,
            title: catalog.byId(i.productId)!.title,
            image: catalog.byId(i.productId)!.thumbnail,
            variant: i.variant,
            unitPrice: i.unitPrice,
            qty: i.qty,
          ),
      ],
      address: address,
      delivery: _delivery,
      payment: _payment,
      discount: discount,
      shipping: shipping,
      couponCode: coupon?.code,
      paymentDetail: result?.detail ?? '',
      paymentRef: result?.reference,
      pointsUsed: points,
    );
    if (!_isBuyNow) shop.clearCart();
    haptic(context, strong: true);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => OrderSuccessScreen(orderId: order.id)));
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingController>();
    final catalog = context.watch<CatalogController>();
    final user = context.watch<AuthController>().current;
    // Keep the chosen address in sync if it was edited/deleted.
    final address = user?.addresses.where((a) => a.id == _address?.id).firstOrNull ?? user?.defaultAddress;

    final items = _items(shop, catalog);
    final coupon = _isBuyNow ? _buyNowCoupon : shop.coupon;
    final subtotal = items.fold(0, (s, i) => s + i.unitPrice * i.qty);
    final discount = coupon?.discountFor(subtotal) ?? 0;
    final shipping = shippingFee(_delivery, subtotal, coupon);
    final points = _pointsFor(user, subtotal, discount);
    final total = subtotal - discount - points + shipping;
    final count = items.fold(0, (s, i) => s + i.qty);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: items.isEmpty
          ? EmptyState(
              icon: LucideIcons.shoppingCart,
              title: 'Nothing to checkout',
              message: 'Your cart is empty.',
              actionLabel: 'Go back',
              onAction: () => Navigator.pop(context),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: Gap.xl),
              children: [
                const SectionHeader('Delivery address'),
                Panel(
                  onTap: _changeAddress,
                  child: address == null
                      ? Row(children: [
                          const Icon(LucideIcons.mapPinPlus, size: 20),
                          const SizedBox(width: Gap.md),
                          Expanded(child: Text('Add a delivery address', style: context.text.titleSmall)),
                          const Icon(LucideIcons.chevronRight, size: 18),
                        ])
                      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(LucideIcons.mapPin, size: 20)),
                          const SizedBox(width: Gap.md),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Wrap(spacing: Gap.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
                                Text(address.name, style: context.text.titleSmall),
                                Pill(address.label, color: context.colors.muted),
                              ]),
                              const SizedBox(height: 2),
                              Text(address.phone, style: context.text.bodySmall),
                              const SizedBox(height: 2),
                              Text(address.full, style: context.text.bodyMedium),
                            ]),
                          ),
                          Text('Change', style: context.text.labelLarge?.copyWith(fontSize: 13)),
                        ]),
                ),
                const SectionHeader('Delivery method'),
                for (final m in DeliveryMethod.values)
                  _OptionCard(
                    selected: _delivery == m,
                    onTap: () => setState(() => _delivery = m),
                    icon: switch (m) {
                      DeliveryMethod.standard => LucideIcons.truck,
                      DeliveryMethod.express => LucideIcons.zap,
                      DeliveryMethod.pickup => LucideIcons.store,
                    },
                    title: m.label,
                    subtitle: m.eta,
                    trailing: Text(
                      shippingFee(m, subtotal, coupon) == 0 ? 'Free' : money(m.fee),
                      style: context.text.titleSmall?.copyWith(color: shippingFee(m, subtotal, coupon) == 0 ? context.colors.success : null),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, 0),
                  child: Text('Standard delivery is free on orders of ${money(freeShippingThreshold)} or more.', style: context.text.bodySmall),
                ),
                const SectionHeader('Payment method'),
                for (final m in PaymentMethod.values)
                  _OptionCard(
                    selected: _payment == m,
                    onTap: () => setState(() => _payment = m),
                    leading: m == PaymentMethod.bkash || m == PaymentMethod.nagad
                        ? Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: walletColor(m), borderRadius: BorderRadius.circular(6)),
                            child: Text(m.label[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          )
                        : null,
                    icon: paymentIcon(m),
                    title: m.label,
                    subtitle: switch (m) {
                      PaymentMethod.cod => 'Pay when your order arrives',
                      PaymentMethod.card => 'Test cards only · simulated',
                      _ => 'Simulated wallet gateway',
                    },
                  ),
                const SizedBox(height: Gap.md),
                const SimulatedNote('Demo checkout: no real money is charged and no real card or wallet details are collected.'),
                const SectionHeader('Promo code'),
                PromoField(
                  controller: _promo,
                  error: _promoError,
                  coupon: coupon,
                  onApply: () => _applyPromo(shop, subtotal),
                  onRemove: () => _isBuyNow ? setState(() => _buyNowCoupon = null) : shop.removeCoupon(),
                ),
                const SectionHeader('Simora Points'),
                if (user != null) _PointsPanel(user: user, subtotal: subtotal, total: total, use: _usePoints, onChanged: (v) => setState(() => _usePoints = v)),
                const SizedBox(height: Gap.lg),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    ListTile(
                      onTap: () => setState(() => _itemsOpen = !_itemsOpen),
                      title: Text('Items ($count)', style: context.text.titleSmall),
                      trailing: Icon(_itemsOpen ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topCenter,
                      child: !_itemsOpen
                          ? const SizedBox(width: double.infinity)
                          : Column(children: [
                              for (final i in items)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
                                  child: Row(children: [
                                    AppImage(catalog.byId(i.productId)?.thumbnail ?? '', width: 48, height: 48, radius: Gap.radiusSm),
                                    const SizedBox(width: Gap.md),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(catalog.byId(i.productId)?.title ?? 'Item', maxLines: 1, overflow: TextOverflow.ellipsis),
                                        Text('${i.variant.isEmpty ? '' : '${i.variant} · '}Qty ${i.qty}', style: context.text.bodySmall),
                                      ]),
                                    ),
                                    const SizedBox(width: Gap.sm),
                                    Text(money(i.unitPrice * i.qty), style: context.text.titleSmall),
                                  ]),
                                ),
                            ]),
                    ),
                  ]),
                ),
                const SizedBox(height: Gap.md),
                Panel(
                  child: Column(children: [
                    KV('Subtotal', money(subtotal)),
                    if (discount > 0) KV('Discount (${coupon!.code})', '-${money(discount)}', valueColor: context.colors.success),
                    if (points > 0) KV('Points ($points)', '-${money(points)}', valueColor: context.colors.success),
                    KV('Delivery (${_delivery.label})', shipping == 0 ? 'Free' : money(shipping)),
                    const Divider(height: Gap.xl),
                    KV('Total payable', money(total), bold: true),
                  ]),
                ),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : TotalBar(
              total: total,
              label: _placing ? 'Processing…' : (_payment == PaymentMethod.cod ? 'Place order' : 'Pay & place order'),
              onPressed: _placing ? null : _place,
            ),
    );
  }
}

class _PointsPanel extends StatelessWidget {
  final AppUser user;
  final int subtotal, total;
  final bool use;
  final ValueChanged<bool> onChanged;
  const _PointsPanel({required this.user, required this.subtotal, required this.total, required this.use, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tier = tierFor(user.lifetimePoints);
    final usable = maxRedeemable(user.points, subtotal);
    final earn = pointsToEarn(total, tier);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(LucideIcons.coins, size: 22, color: context.colors.warning),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${user.points} points', style: context.text.titleSmall),
              Text('${tier.label} member · 1 point = ৳1', style: context.text.bodySmall),
            ]),
          ),
          if (usable > 0)
            Switch(
              value: use,
              onChanged: (v) {
                haptic(context);
                onChanged(v);
              },
            ),
        ]),
        const SizedBox(height: Gap.sm),
        Text(
          usable > 0
              ? 'Use $usable points · −${money(usable)}'
              : user.points < minRedeem
                  ? 'Collect at least $minRedeem points to redeem. You have ${user.points}.'
                  : 'Points can cover up to ${(maxRedeemShare * 100).round()}% of the subtotal. This order is too small to redeem.',
          style: context.text.bodyMedium?.copyWith(color: usable > 0 ? null : context.colors.muted),
        ),
        const SizedBox(height: 4),
        Text("You'll earn ~$earn points on delivery", style: context.text.bodySmall?.copyWith(color: context.colors.success)),
      ]),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final IconData icon;
  final Widget? leading;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const _OptionCard({
    required this.selected,
    required this.onTap,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
        child: Material(
          color: context.scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gap.radius),
            side: BorderSide(color: selected ? context.scheme.primary : context.colors.border, width: selected ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              haptic(context);
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
              child: Row(children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 20, color: selected ? context.scheme.primary : context.colors.muted),
                const SizedBox(width: Gap.md),
                leading ?? Icon(icon, size: 22),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: context.text.titleSmall),
                    Text(subtitle, style: context.text.bodySmall),
                  ]),
                ),
                if (trailing != null) ...[const SizedBox(width: Gap.sm), trailing!],
              ]),
            ),
          ),
        ),
      );
}
