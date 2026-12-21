import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../state/loyalty.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import '../product/flash_countdown.dart';
import '../product/product_list_screen.dart';
import '../rewards/rewards_screen.dart';

/// Flash sale, promo codes and loyalty perks in one place.
class OffersScreen extends StatelessWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final applied = context.select<ShoppingController, String?>((s) => s.coupon?.code);
    final flash = catalog.flashSale;
    final coupons = catalog.activeCoupons;

    return Scaffold(
      appBar: AppBar(title: const Text('Offers & coupons')),
      body: ListView(
        padding: EdgeInsets.only(top: Gap.sm, bottom: Gap.xl + MediaQuery.paddingOf(context).bottom),
        children: [
          if (flash.isNotEmpty)
            Panel(
              color: context.colors.sale.withValues(alpha: .07),
              onTap: () => push(context, ProductListScreen(title: 'Flash Sale', products: flash)),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: context.colors.sale, borderRadius: BorderRadius.circular(Gap.radius)),
                    child: const Icon(LucideIcons.zap, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Flash Sale · ${flash.length} deals', style: context.text.titleSmall),
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Ends in ', style: context.text.bodySmall),
                            FlashCountdown(
                              boxed: false,
                              style: TextStyle(
                                color: context.colors.sale,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.chevronRight, size: 18, color: context.colors.muted),
                ],
              ),
            ),
          SectionHeader('Promo codes', subtitle: '${coupons.length} available · one code per order'),
          if (coupons.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: Text('No promo codes right now. Check back soon.', style: context.text.bodyMedium?.copyWith(color: context.colors.muted)),
            ),
          for (final c in coupons) ...[
            _CouponTicket(coupon: c, applied: applied == c.code),
            const SizedBox(height: Gap.md),
          ],
          const SectionHeader('Simora Rewards'),
          Panel(
            onTap: () => push(context, const RewardsScreen()),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.gift, size: 20, color: context.colors.warning),
                    const SizedBox(width: Gap.sm),
                    Expanded(child: Text('Earn points on every order', style: context.text.titleSmall)),
                    Icon(LucideIcons.chevronRight, size: 18, color: context.colors.muted),
                  ],
                ),
                const SizedBox(height: Gap.sm),
                Text(
                  '1 point per ৳100 when your order is delivered. Redeem at checkout: 1 point = ৳1 off.',
                  style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
                ),
                const SizedBox(height: Gap.md),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final t in Tier.values)
                      Pill('${t.label} · ${t.multiplier}x points', color: context.scheme.onSurface),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CouponTicket extends StatelessWidget {
  final Coupon coupon;
  final bool applied;
  const _CouponTicket({required this.coupon, required this.applied});

  void _apply(BuildContext context) {
    final err = context.read<ShoppingController>().applyCoupon(coupon.code);
    if (err != null) {
      toast(context, err);
      return;
    }
    haptic(context, strong: true);
    toast(context, '${coupon.code} applied to your cart', actionLabel: 'View cart', onAction: () {
      final tab = context.read<ShellTab>();
      Navigator.of(context).popUntil((r) => r.isFirst);
      tab.go(ShellTab.cart);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = coupon;
    final headline = switch (c.type) {
      CouponType.percent => '${c.value}% OFF',
      CouponType.flat => '${money(c.value)} OFF',
      CouponType.freeShipping => 'FREE DELIVERY',
    };
    final terms = [
      if (c.minSpend > 0) 'Min. spend ${money(c.minSpend)}',
      if (c.maxDiscount > 0) 'Max ${money(c.maxDiscount)}',
      c.expiresAt == null ? 'No expiry' : 'Valid till ${dateShort(c.expiresAt!)}',
    ].join(' · ');
    return Panel(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Ticket stub
            Container(
              width: 96,
              color: context.colors.sale.withValues(alpha: .08),
              padding: const EdgeInsets.all(Gap.sm),
              alignment: Alignment.center,
              child: Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.sale, fontWeight: FontWeight.w800, fontSize: 15, height: 1.2),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.code, style: context.text.titleSmall?.copyWith(letterSpacing: 1)),
                    const SizedBox(height: 2),
                    Text(c.description, style: context.text.bodyMedium),
                    const SizedBox(height: 4),
                    Text(terms, style: context.text.bodySmall),
                    const SizedBox(height: Gap.xs),
                    Wrap(
                      spacing: Gap.sm,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 36)),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: c.code));
                            haptic(context);
                            toast(context, 'Copied ${c.code}');
                          },
                          icon: const Icon(LucideIcons.copy, size: 15),
                          label: const Text('Copy'),
                        ),
                        applied
                            ? Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                child: Pill('Applied', color: context.colors.success, icon: LucideIcons.check),
                              )
                            : TextButton.icon(
                                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 36)),
                                onPressed: () => _apply(context),
                                icon: const Icon(LucideIcons.shoppingCart, size: 15),
                                label: const Text('Apply to cart'),
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
