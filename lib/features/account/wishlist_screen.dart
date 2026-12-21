import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../product/product_screen.dart';

void _startShopping(BuildContext context) {
  final tab = context.read<ShellTab>();
  Navigator.of(context).popUntil((r) => r.isFirst);
  tab.go(ShellTab.home);
}

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingController>();
    final catalog = context.watch<CatalogController>();
    final items = [for (final id in shop.wishlist) ?catalog.byId(id)].where((p) => p.active).toList();
    return Scaffold(
      appBar: AppBar(title: Text(items.isEmpty ? 'Wishlist' : 'Wishlist (${items.length})')),
      body: items.isEmpty
          ? EmptyState(
              icon: LucideIcons.heart,
              title: 'Your wishlist is empty',
              message: 'Tap the heart on any product to save it for later.',
              actionLabel: 'Start shopping',
              onAction: () => _startShopping(context),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(indent: Gap.lg, endIndent: Gap.lg, height: Gap.xl),
              itemBuilder: (c, i) => _WishTile(items[i]),
            ),
    );
  }
}

class _WishTile extends StatelessWidget {
  final Product p;
  const _WishTile(this.p);

  void _moveToCart(BuildContext context) {
    if (p.variants.isNotEmpty) {
      push(context, ProductScreen(productId: p.id)); // needs a variant choice first
      return;
    }
    final shop = context.read<ShoppingController>();
    final err = shop.addToCart(p);
    if (err != null) {
      toast(context, err);
      return;
    }
    haptic(context, strong: true);
    shop.toggleWish(p.id);
    toast(context, 'Moved to cart');
  }

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => push(context, ProductScreen(productId: p.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(p.thumbnail, width: 88, height: 88, radius: Gap.radiusSm),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                    const SizedBox(height: 4),
                    PriceTag(price: p.finalPrice, mrp: p.mrp),
                    const SizedBox(height: 4),
                    Text(
                      p.inStock ? (p.stock <= 10 ? 'Only ${p.stock} left' : 'In stock') : 'Out of stock',
                      style: TextStyle(
                        fontSize: 12,
                        color: !p.inStock ? context.scheme.error : (p.stock <= 10 ? context.colors.warning : context.colors.success),
                      ),
                    ),
                    const SizedBox(height: Gap.sm),
                    Row(
                      children: [
                        Flexible(
                          child: FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
                            onPressed: p.inStock ? () => _moveToCart(context) : null,
                            child: Text(p.variants.isEmpty ? 'Move to cart' : 'Choose options', overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Remove',
                          onPressed: () {
                            haptic(context);
                            final shop = context.read<ShoppingController>()..toggleWish(p.id);
                            toast(context, 'Removed from wishlist', actionLabel: 'Undo', onAction: () => shop.toggleWish(p.id));
                          },
                          icon: Icon(LucideIcons.trash2, size: 18, color: context.colors.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class RecentlyViewedScreen extends StatelessWidget {
  const RecentlyViewedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingController>();
    final catalog = context.watch<CatalogController>();
    final items = [for (final id in shop.recentlyViewed) ?catalog.byId(id)].where((p) => p.active).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recently viewed'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () async {
                if (await confirm(context, title: 'Clear history?', message: 'This removes all recently viewed products.', confirmLabel: 'Clear', destructive: true)) {
                  shop.clearRecent();
                }
              },
              child: const Text('Clear'),
            ),
          const SizedBox(width: Gap.sm),
        ],
      ),
      body: items.isEmpty
          ? EmptyState(
              icon: LucideIcons.history,
              title: 'Nothing viewed yet',
              message: 'Products you open will show up here.',
              actionLabel: 'Start shopping',
              onAction: () => _startShopping(context),
            )
          : CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: Gap.md)),
                ProductSliverGrid(items),
                const SliverToBoxAdapter(child: SizedBox(height: Gap.xl)),
              ],
            ),
    );
  }
}
