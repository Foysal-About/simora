import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../checkout/checkout_screen.dart';
import '../checkout/pricing.dart';
import '../product/product_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _promo = TextEditingController();
  String? _promoError;

  @override
  void dispose() {
    _promo.dispose();
    super.dispose();
  }

  void _apply(String code) {
    if (code.trim().isEmpty) return;
    final err = context.read<ShoppingController>().applyCoupon(code);
    setState(() => _promoError = err);
    if (err == null) {
      _promo.clear();
      FocusScope.of(context).unfocus();
      haptic(context);
      toast(context, 'Promo code applied');
    }
  }

  void _showCoupons() {
    final coupons = context.read<CatalogController>().activeCoupons;
    showAppSheet<void>(
      context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
          children: [
            Text('Available offers', style: c.text.titleMedium),
            const SizedBox(height: Gap.md),
            if (coupons.isEmpty) Text('No offers right now', style: c.text.bodySmall),
            for (final cp in coupons)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: Panel(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(Gap.md),
                  onTap: () {
                    Navigator.pop(c);
                    _apply(cp.code);
                  },
                  child: Row(
                    children: [
                      Icon(LucideIcons.ticketPercent, color: c.colors.sale),
                      const SizedBox(width: Gap.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cp.code, style: c.text.titleSmall?.copyWith(letterSpacing: .5)),
                            const SizedBox(height: 2),
                            Text(cp.description, style: c.text.bodySmall),
                          ],
                        ),
                      ),
                      Text('Apply', style: c.text.labelLarge?.copyWith(fontSize: 13)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkout(ShoppingController shop) async {
    final issues = shop.cartIssues;
    if (issues.isNotEmpty) {
      toast(context, issues.first);
      return;
    }
    if (!await ensureSignedIn(context) || !mounted) return;
    push(context, const CheckoutScreen());
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingController>();
    final items = shop.cartItems;
    final saved = shop.savedItems;
    final subtotal = shop.subtotal;
    final coupon = shop.coupon;
    final discount = coupon?.discountFor(subtotal) ?? 0;
    final shipping = shippingFee(DeliveryMethod.standard, subtotal, coupon);
    final total = subtotal - discount + shipping;
    final issues = shop.cartIssues;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(title: Text(items.isEmpty ? 'Cart' : 'Cart (${shop.cartCount})')),
      body: items.isEmpty && saved.isEmpty
          ? EmptyState(
              icon: LucideIcons.shoppingCart,
              title: 'Your cart is empty',
              message: 'Browse products and add your favourites to the cart.',
              actionLabel: 'Start shopping',
              onAction: () => context.read<ShellTab>().go(ShellTab.home),
            )
          // Builder: reads this Scaffold's MediaQuery, whose bottom padding includes the glass TotalBar (extendBody).
          : Builder(
              builder: (context) => ListView(
                padding: EdgeInsets.only(bottom: Gap.xl + MediaQuery.paddingOf(context).bottom),
                children: [
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(Gap.xl),
                      child: Text(
                        'No items in your cart. Move something from Saved for later.',
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
                      ),
                    ),
                  for (final w in issues)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
                      child: Row(
                        children: [
                          Icon(LucideIcons.triangleAlert, size: 16, color: context.colors.warning),
                          const SizedBox(width: Gap.sm),
                          Expanded(
                            child: Text(w, style: TextStyle(color: context.colors.warning, fontSize: 13)),
                          ),
                        ],
                      ),
                    ),
                  for (final i in items) _CartLine(item: i),
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: Gap.md),
                    PromoField(
                      controller: _promo,
                      error: _promoError,
                      coupon: coupon,
                      onApply: () => _apply(_promo.text),
                      onRemove: () => shop.removeCoupon(),
                      onBrowse: _showCoupons,
                    ),
                    const SizedBox(height: Gap.md),
                    Panel(
                      child: Column(
                        children: [
                          KV('Subtotal (${shop.cartCount} items)', money(subtotal)),
                          if (discount > 0)
                            KV('Discount (${coupon!.code})', '-${money(discount)}', valueColor: context.colors.success),
                          KV('Shipping (estimate)', shipping == 0 ? 'Free' : money(shipping)),
                          const Divider(height: Gap.xl),
                          KV('Total', money(total), bold: true),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Final shipping is calculated at checkout. Free standard delivery over ${money(freeShippingThreshold)}.',
                              style: context.text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (saved.isNotEmpty) ...[
                    SectionHeader('Saved for later', subtitle: '${saved.length} item${saved.length > 1 ? 's' : ''}'),
                    for (final i in saved) _CartLine(item: i, saved: true),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : TotalBar(total: total, label: 'Checkout', onPressed: () => _checkout(shop)),
    );
  }
}

class TotalBar extends StatelessWidget {
  final int total;
  final String label;
  final VoidCallback? onPressed;
  const TotalBar({super.key, required this.total, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) => Glass(
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.md),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total', style: context.text.bodySmall),
              Text(money(total), style: context.text.titleMedium?.copyWith(fontSize: 18)),
            ],
          ),
          const SizedBox(width: Gap.lg),
          Expanded(
            child: FilledButton(onPressed: onPressed, child: Text(label)),
          ),
        ],
      ),
    ),
  );
}

class _CartLine extends StatelessWidget {
  final CartItem item;
  final bool saved;
  const _CartLine({required this.item, this.saved = false});

  @override
  Widget build(BuildContext context) {
    final shop = context.read<ShoppingController>();
    final p = context.read<CatalogController>().byId(item.productId);
    if (p == null) return const SizedBox.shrink();

    void undoableRemove() {
      final copy = item;
      shop.remove(copy.key);
      toast(
        context,
        'Removed ${p.title}',
        actionLabel: 'Undo',
        onAction: () {
          shop.addToCart(p, variant: copy.variant, qty: copy.qty);
          if (copy.savedForLater) shop.toggleSaveForLater(copy.key);
        },
      );
    }

    return Dismissible(
      key: ValueKey('${saved ? 's' : 'c'}${item.key}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: context.scheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gap.xl),
        child: const Icon(LucideIcons.trash2, color: Colors.white),
      ),
      onDismissed: (_) => undoableRemove(),
      child: InkWell(
        onTap: () => push(context, ProductScreen(productId: p.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(p.thumbnail, width: 84, height: 84, radius: Gap.radiusSm),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    if (item.variant.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(item.variant, style: context.text.bodySmall),
                    ],
                    const SizedBox(height: 4),
                    PriceTag(price: item.unitPrice, mrp: item.variant.isEmpty ? p.mrp : null, size: 14),
                    if (!p.inStock) Text('Out of stock', style: TextStyle(fontSize: 12, color: context.scheme.error)),
                    const SizedBox(height: Gap.sm),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Gap.sm,
                      runSpacing: Gap.xs,
                      children: [
                        if (!saved)
                          QtyStepper(
                            value: item.qty,
                            max: p.stock.clamp(1, 20),
                            onChanged: (v) {
                              final err = shop.setQty(item.key, v);
                              if (err != null) toast(context, err);
                            },
                          ),
                        _LinkButton(
                          icon: saved ? LucideIcons.shoppingCart : LucideIcons.bookmark,
                          label: saved ? 'Move to cart' : 'Save for later',
                          onTap: () {
                            haptic(context);
                            if (saved && item.qty > p.stock) {
                              toast(context, p.stock == 0 ? 'Out of stock' : 'Only ${p.stock} in stock');
                              return;
                            }
                            shop.toggleSaveForLater(item.key);
                          },
                        ),
                        _LinkButton(icon: LucideIcons.trash2, label: 'Remove', onTap: undoableRemove),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _LinkButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Gap.radiusSm),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: context.colors.muted),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12.5, color: context.colors.muted, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    ),
  );
}

/// Reusable promo code panel.
class PromoField extends StatelessWidget {
  final TextEditingController controller;
  final String? error;
  final Coupon? coupon;
  final VoidCallback onApply, onRemove;
  final VoidCallback? onBrowse;

  const PromoField({
    super.key,
    required this.controller,
    required this.error,
    required this.coupon,
    required this.onApply,
    required this.onRemove,
    this.onBrowse,
  });

  @override
  Widget build(BuildContext context) {
    if (coupon != null) {
      return Panel(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
        child: Row(
          children: [
            Icon(LucideIcons.ticketPercent, color: context.colors.success),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${coupon!.code} applied', style: context.text.titleSmall),
                  Text(coupon!.description, style: context.text.bodySmall),
                ],
              ),
            ),
            IconButton(tooltip: 'Remove promo code', onPressed: onRemove, icon: const Icon(LucideIcons.x, size: 18)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onApply(),
                  decoration: InputDecoration(
                    hintText: 'Promo code',
                    prefixIcon: const Icon(LucideIcons.tag, size: 18),
                    errorText: error,
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(80, 48)),
                  onPressed: onApply,
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
          if (onBrowse != null)
            TextButton.icon(
              onPressed: onBrowse,
              icon: const Icon(LucideIcons.ticketPercent, size: 16),
              label: const Text('View available offers'),
            ),
        ],
      ),
    );
  }
}
