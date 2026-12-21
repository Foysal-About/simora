import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/common.dart';
import '../product/product_screen.dart';

/// Side-by-side product comparison (up to 3). Each attribute is a row with its
/// label above the values, so three columns fit a 360dp phone without scrolling sideways.
class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  void _browse(BuildContext context) {
    final tab = context.read<ShellTab>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    tab.go(ShellTab.explore);
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingController>();
    final catalog = context.watch<CatalogController>();
    final products = [for (final id in shop.compare) ?catalog.byId(id)];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare'),
        actions: [
          if (products.isNotEmpty)
            TextButton(
              onPressed: () async {
                if (await confirm(context, title: 'Clear comparison?', confirmLabel: 'Clear', destructive: true)) {
                  shop.clearCompare();
                }
              },
              child: const Text('Clear'),
            ),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: products.length < 2
          ? EmptyState(
              icon: LucideIcons.gitCompareArrows,
              title: products.isEmpty ? 'Nothing to compare yet' : 'Add one more product',
              message: products.isEmpty
                  ? 'Tap "Compare" on any product page to add it here. You can compare up to ${ShoppingController.maxCompare} products.'
                  : '"${products.first.title}" is ready. Add another product from its page to see them side by side.',
              actionLabel: 'Browse products',
              onAction: () => _browse(context),
            )
          : _Table(products: products, catalog: catalog),
    );
  }
}

class _Table extends StatelessWidget {
  final List<Product> products;
  final CatalogController catalog;
  const _Table({required this.products, required this.catalog});

  /// Indexes holding the best value; empty when all values are equal.
  static Set<int> _best(List<num> v, {required bool lowest}) {
    if (v.toSet().length < 2) return {};
    final target = lowest ? v.reduce((a, b) => a < b ? a : b) : v.reduce((a, b) => a > b ? a : b);
    return {for (var i = 0; i < v.length; i++) if (v[i] == target) i};
  }

  @override
  Widget build(BuildContext context) {
    final ps = products;
    String variantValues(Product p, String group) =>
        p.variants.where((g) => g.name == group).map((g) => g.options.map((o) => o.label).join(', ')).firstOrNull ?? '—';
    final variantGroups = {for (final p in ps) for (final g in p.variants) g.name};
    final specKeys = {for (final p in ps) ...p.specs.keys}..remove('Brand');

    final rows = <(String, List<String>, Set<int>)>[
      ('Price', [for (final p in ps) money(p.finalPrice)], _best([for (final p in ps) p.finalPrice], lowest: true)),
      ('Discount', [for (final p in ps) p.discountPercent > 0 ? '${p.discountPercent}% off' : '—'], _best([for (final p in ps) p.discountPercent], lowest: false)),
      ('Rating', [for (final p in ps) '★ ${p.rating.toStringAsFixed(1)} (${p.reviewCount})'], _best([for (final p in ps) p.rating], lowest: false)),
      ('Brand', [for (final p in ps) p.brand], {}),
      ('Category', [for (final p in ps) catalog.categoryById(p.categoryId)?.name ?? '—'], {}),
      ('Availability', [for (final p in ps) p.inStock ? (p.stock < 10 ? 'Only ${p.stock} left' : 'In stock') : 'Out of stock'], {}),
      ('Sold', [for (final p in ps) '${p.sold}'], _best([for (final p in ps) p.sold], lowest: false)),
      for (final g in variantGroups) (g, [for (final p in ps) variantValues(p, g)], <int>{}),
      for (final k in specKeys) (k, [for (final p in ps) p.specs[k] ?? '—'], <int>{}),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl + MediaQuery.paddingOf(context).bottom),
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < ps.length; i++) ...[
                if (i > 0) const SizedBox(width: Gap.md),
                Expanded(child: _Header(ps[i])),
              ],
            ],
          ),
        ),
        const SizedBox(height: Gap.lg),
        const SimulatedNote('Best values are highlighted. Prices include any active flash sale.', margin: EdgeInsets.zero),
        const SizedBox(height: Gap.sm),
        for (final (label, values, best) in rows) _Row(label: label, values: values, best: best),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final Product p;
  const _Header(this.p);

  void _add(BuildContext context) {
    if (p.variants.isNotEmpty) {
      push(context, ProductScreen(productId: p.id)); // choose options first
      return;
    }
    final err = context.read<ShoppingController>().addToCart(p);
    if (err != null) {
      toast(context, err);
      return;
    }
    haptic(context, strong: true);
    toast(context, 'Added to cart', actionLabel: 'View cart', onAction: () {
      final tab = context.read<ShellTab>();
      Navigator.of(context).popUntil((r) => r.isFirst);
      tab.go(ShellTab.cart);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(Gap.radius),
                onTap: () => push(context, ProductScreen(productId: p.id)),
                child: AspectRatio(aspectRatio: 1, child: AppImage(p.thumbnail, radius: Gap.radius)),
              ),
              Positioned(
                right: 2,
                top: 2,
                child: IconButton(
                  tooltip: 'Remove from compare',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(backgroundColor: context.scheme.surface.withValues(alpha: .9)),
                  onPressed: () {
                    haptic(context);
                    context.read<ShoppingController>().toggleCompare(p.id);
                  },
                  icon: const Icon(LucideIcons.x, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          Text(p.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.3)),
          const Spacer(),
          const SizedBox(height: Gap.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: p.inStock ? () => _add(context) : null,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 6)),
              child: FittedBox(
                child: Text(!p.inStock ? 'Sold out' : (p.variants.isNotEmpty ? 'Choose options' : 'Add to cart'), style: const TextStyle(fontSize: 13)),
              ),
            ),
          ),
        ],
      );
}

class _Row extends StatelessWidget {
  final String label;
  final List<String> values;
  final Set<int> best;
  const _Row({required this.label, required this.values, required this.best});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: Gap.md),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.border))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: context.text.bodySmall?.copyWith(fontSize: 11, letterSpacing: .6, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < values.length; i++) ...[
                  if (i > 0) const SizedBox(width: Gap.md),
                  Expanded(
                    child: best.contains(i)
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2, right: 4),
                                child: Icon(LucideIcons.circleCheck, size: 14, color: context.colors.success),
                              ),
                              Expanded(
                                child: Text(values[i], style: context.text.bodyMedium?.copyWith(color: context.colors.success, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          )
                        : Text(values[i], style: context.text.bodyMedium),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
}
