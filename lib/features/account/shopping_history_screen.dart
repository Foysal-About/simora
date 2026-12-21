import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/orders_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../product/product_list_screen.dart';
import '../product/product_screen.dart';
import 'wishlist_screen.dart';

/// Returns a callback that pops to the shell and switches tab. Providers are
/// captured now, so it stays valid after this screen is gone (snackbar actions).
VoidCallback _tabJump(BuildContext context, int tab, {String? category}) {
  final nav = Navigator.of(context);
  final shell = context.read<ShellTab>();
  return () {
    nav.popUntil((r) => r.isFirst);
    shell.go(tab, category: category);
  };
}

void _goTab(BuildContext context, int tab, {String? category}) => _tabJump(context, tab, category: category)();

/// Orders that count as money actually spent (paid and kept).
bool _kept(Order o) => o.status == OrderStatus.delivered || o.status == OrderStatus.returnRequested;

class ShoppingHistoryScreen extends StatelessWidget {
  const ShoppingHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().current;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Shopping history')),
        body: EmptyState(
          icon: LucideIcons.history,
          title: 'Sign in to see your history',
          message: 'Your spending, favourite categories and past purchases appear here.',
          actionLabel: 'Sign in',
          onAction: () => ensureSignedIn(context),
        ),
      );
    }
    final orders = context.watch<OrdersController>().forUser(user.id);
    final catalog = context.watch<CatalogController>();
    final kept = orders.where(_kept).toList();
    final spent = kept.fold(0, (s, o) => s + o.total);
    final nonCancelled = orders.where((o) => o.status != OrderStatus.cancelled).toList();
    final items = nonCancelled.fold(0, (s, o) => s + o.itemCount);
    final savings = nonCancelled.fold(0, (s, o) => s + o.discount + o.pointsUsed);
    final reviews = orders.fold(0, (s, o) => s + o.items.where((i) => i.reviewed).length);

    // Distinct delivered products, newest first, still on sale.
    final seen = <String>{};
    final buyAgain = <Product>[
      for (final o in kept)
        for (final i in o.items)
          if (seen.add(i.productId))
            if (catalog.byId(i.productId) case final p? when p.active) p,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Shopping history')),
      body: orders.isEmpty
          ? EmptyState(
              icon: LucideIcons.shoppingBag,
              title: 'No purchases yet',
              message: 'Place your first order to start your shopping history.',
              actionLabel: 'Start shopping',
              onAction: () => _goTab(context, ShellTab.home),
            )
          : ListView(
              padding: const EdgeInsets.only(top: Gap.sm, bottom: Gap.xxl),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                  child: _StatGrid(stats: [
                    ('Total spent', money(spent), LucideIcons.wallet),
                    ('Orders placed', '${orders.length}', LucideIcons.receipt),
                    ('Items bought', '$items', LucideIcons.package),
                    ('Saved', money(savings), LucideIcons.ticketPercent),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 0),
                  child: Text(
                    'Member since ${dateShort(user.createdAt)} · $reviews review${reviews == 1 ? '' : 's'} written',
                    style: context.text.bodySmall,
                  ),
                ),
                const SectionHeader('Monthly spending', subtitle: 'Delivered orders, last 6 months'),
                _MonthlyChart(orders: kept),
                const SectionHeader('Top categories'),
                _TopCategories(orders: nonCancelled),
                if (buyAgain.isNotEmpty) ...[
                  SectionHeader(
                    'Buy again',
                    actionLabel: buyAgain.length > 5 ? 'See all' : null,
                    onAction: () => push(context, ProductListScreen(title: 'Buy again', products: buyAgain)),
                  ),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < buyAgain.length && i < 5; i++) ...[
                        if (i > 0) const Divider(indent: 76),
                        _BuyAgainRow(product: buyAgain[i]),
                      ],
                    ]),
                  ),
                ],
                const SizedBox(height: Gap.xl),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    ListTile(
                      leading: const Icon(LucideIcons.history, size: 20),
                      title: const Text('Recently viewed'),
                      trailing: Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted),
                      onTap: () => push(context, const RecentlyViewedScreen()),
                    ),
                    const Divider(indent: 52),
                    ListTile(
                      leading: const Icon(LucideIcons.package, size: 20),
                      title: const Text('All orders'),
                      trailing: Icon(LucideIcons.chevronRight, size: 16, color: context.colors.muted),
                      onTap: () => _goTab(context, ShellTab.orders),
                    ),
                  ]),
                ),
              ],
            ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  final List<(String, String, IconData)> stats;
  const _StatGrid({required this.stats});

  @override
  Widget build(BuildContext context) {
    Widget tile((String, String, IconData) s) => Container(
          padding: const EdgeInsets.all(Gap.md),
          decoration: BoxDecoration(
            border: Border.all(color: context.colors.border),
            borderRadius: BorderRadius.circular(Gap.radius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(s.$3, size: 16, color: context.colors.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(s.$1, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: Gap.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(s.$2, style: context.text.titleLarge?.copyWith(fontSize: 19)),
              ),
            ],
          ),
        );
    return Column(children: [
      for (var r = 0; r < stats.length; r += 2) ...[
        if (r > 0) const SizedBox(height: Gap.md),
        Row(children: [
          Expanded(child: tile(stats[r])),
          const SizedBox(width: Gap.md),
          Expanded(child: tile(stats[r + 1])),
        ]),
      ],
    ]);
  }
}

class _MonthlyChart extends StatelessWidget {
  final List<Order> orders;
  const _MonthlyChart({required this.orders});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = [for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i)];
    final totals = [
      for (final m in months)
        orders.where((o) => o.placedAt.year == m.year && o.placedAt.month == m.month).fold(0, (s, o) => s + o.total),
    ];
    final maxV = totals.fold(0, (a, b) => a > b ? a : b);
    const barArea = 120.0;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(maxV == 0 ? 'No delivered orders in this period' : 'Peak ${money(maxV)}', style: context.text.bodySmall),
          const SizedBox(height: Gap.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < months.length; i++)
                Expanded(
                  child: Tooltip(
                    message: '${DateFormat('MMMM').format(months[i])}: ${money(totals[i])}',
                    child: Column(
                      children: [
                        Container(
                          height: maxV == 0 ? 2 : (barArea * totals[i] / maxV).clamp(2, barArea).toDouble(),
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: i == months.length - 1 ? context.scheme.primary : context.scheme.primary.withValues(alpha: .35),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: Gap.xs),
                        Text(DateFormat('MMM').format(months[i]), style: context.text.bodySmall, maxLines: 1),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopCategories extends StatelessWidget {
  final List<Order> orders;
  const _TopCategories({required this.orders});

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogController>();
    final counts = <String, int>{};
    for (final o in orders) {
      for (final i in o.items) {
        final c = catalog.byId(i.productId)?.categoryId;
        if (c != null) counts[c] = (counts[c] ?? 0) + i.qty;
      }
    }
    final top = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (top.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        child: Text('No categories yet', style: context.text.bodySmall),
      );
    }
    final maxV = top.first.value;
    return Panel(
      child: Column(
        children: [
          for (final e in top.take(5)) ...[
            InkWell(
              onTap: () => _goTab(context, ShellTab.explore, category: e.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(categoryIcon(catalog.categoryById(e.key)?.icon ?? ''), size: 18),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(catalog.categoryById(e.key)?.name ?? e.key,
                                  style: context.text.bodyMedium, overflow: TextOverflow.ellipsis),
                            ),
                            Text('${e.value} item${e.value == 1 ? '' : 's'}', style: context.text.bodySmall),
                          ]),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: LinearProgressIndicator(
                              value: e.value / maxV,
                              minHeight: 6,
                              color: context.scheme.primary,
                              backgroundColor: context.colors.subtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BuyAgainRow extends StatelessWidget {
  final Product product;
  const _BuyAgainRow({required this.product});

  @override
  Widget build(BuildContext context) {
    final p = product;
    return InkWell(
      onTap: () => push(context, ProductScreen(productId: p.id)),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Row(
          children: [
            AppImage(p.thumbnail, width: 52, height: 52, radius: Gap.radiusSm),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                  const SizedBox(height: 2),
                  PriceTag(price: p.finalPrice, mrp: p.mrp, size: 14),
                ],
              ),
            ),
            const SizedBox(width: Gap.sm),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: Gap.md)),
              onPressed: !p.inStock
                  ? null
                  : () {
                      if (p.variants.isNotEmpty) {
                        push(context, ProductScreen(productId: p.id));
                        return;
                      }
                      haptic(context);
                      final err = context.read<ShoppingController>().addToCart(p);
                      toast(context, err ?? 'Added to cart',
                          actionLabel: err == null ? 'View cart' : null, onAction: _tabJump(context, ShellTab.cart));
                    },
              child: Text(!p.inStock ? 'Sold out' : (p.variants.isNotEmpty ? 'Options' : 'Add')),
            ),
          ],
        ),
      ),
    );
  }
}
