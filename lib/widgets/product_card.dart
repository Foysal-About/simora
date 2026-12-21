import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../features/product/product_screen.dart';
import '../state/shopping_controller.dart';
import 'common.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final double? width;

  const ProductCard(this.product, {super.key, this.width});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final wished = context.select<ShoppingController, bool>((s) => s.isWished(p.id));
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(Gap.radius),
        onTap: () => push(context, ProductScreen(productId: p.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  Positioned.fill(child: AppImage(p.thumbnail, radius: Gap.radius)),
                  if (p.discountPercent > 0)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Pill('-${p.discountPercent}%', color: context.colors.sale, solid: true),
                    ),
                  if (!p.inStock)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .35),
                          borderRadius: BorderRadius.circular(Gap.radius),
                        ),
                        alignment: Alignment.center,
                        child: const Pill('Out of stock', color: Colors.black87, solid: true),
                      ),
                    ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: wished ? 'Remove from wishlist' : 'Add to wishlist',
                      style: IconButton.styleFrom(backgroundColor: context.scheme.surface.withValues(alpha: .9)),
                      onPressed: () {
                        haptic(context);
                        context.read<ShoppingController>().toggleWish(p.id);
                      },
                      icon: Icon(
                        wished ? Icons.favorite_rounded : LucideIcons.heart,
                        size: 18,
                        color: wished ? context.colors.sale : context.scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Gap.sm),
            Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(height: 1.3)),
            const SizedBox(height: 4),
            PriceTag(price: p.finalPrice, mrp: p.mrp),
            const SizedBox(height: 4),
            Row(
              children: [
                RatingInline(rating: p.rating),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('${_compact(p.sold)} sold', style: context.text.bodySmall, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _compact(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';
}

/// Responsive 2–4 column product grid as a sliver.
class ProductSliverGrid extends StatelessWidget {
  final List<Product> products;
  const ProductSliverGrid(this.products, {super.key});

  static int columnsFor(double width) => width >= 900 ? 4 : (width >= 600 ? 3 : 2);

  @override
  Widget build(BuildContext context) {
    final cols = columnsFor(MediaQuery.sizeOf(context).width);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: Gap.md,
          mainAxisSpacing: Gap.lg,
          mainAxisExtent: _extent(context, cols),
        ),
        delegate: SliverChildBuilderDelegate((c, i) => ProductCard(products[i]), childCount: products.length),
      ),
    );
  }

  /// Card height = square image + text block, scaled with system text size.
  static double _extent(BuildContext context, int cols) {
    final w = (MediaQuery.sizeOf(context).width - Gap.lg * 2 - Gap.md * (cols - 1)) / cols;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return w + 106 * scale;
  }
}

/// Horizontal scrolling product rail.
class ProductRail extends StatelessWidget {
  final List<Product> products;
  final double itemWidth;
  const ProductRail(this.products, {super.key, this.itemWidth = 150});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: itemWidth + 106 * scale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: Gap.md),
        itemBuilder: (c, i) => ProductCard(products[i], width: itemWidth),
      ),
    );
  }
}
