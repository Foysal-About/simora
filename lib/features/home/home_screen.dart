import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/auth_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/notifications_controller.dart';
import '../../state/orders_controller.dart';
import '../../state/shopping_controller.dart';
import '../../widgets/auth_gate.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeleton.dart';
import '../account/wishlist_screen.dart';
import '../explore/filter_sheets.dart';
import '../explore/search_screen.dart';
import '../notifications/notifications_screen.dart';
import '../offers/offers_screen.dart';
import '../product/flash_countdown.dart';
import '../product/product_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) setState(() => _loading = false);
  }

  void _openList(String title, List<Product> products) => push(context, ProductListScreen(title: title, products: products));

  Future<void> _openNotifications() async {
    if (await ensureSignedIn(context) && mounted) push(context, const NotificationsScreen());
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final userId = context.select<AuthController, String?>((a) => a.current?.id);
    final unread = context.select<NotificationsController, int>((n) => n.unreadCount(userId));
    // Select a joined key: the list is mutated in place, so selecting it directly never rebuilds.
    context.select<ShoppingController, String>((s) => s.recentlyViewed.join(','));
    final recentIds = context.read<ShoppingController>().recentlyViewed;
    final recent = [for (final id in recentIds) ?catalog.byId(id)].where((p) => p.active).toList();
    final shop = context.watch<ShoppingController>();
    final myOrders = context.watch<OrdersController>().forUser(userId); // newest first

    return Scaffold(
      appBar: AppBar(
        titleSpacing: Gap.lg,
        title: Text('Simora', style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.6, fontSize: 24)),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 9 ? '9+' : '$unread'),
              child: const Icon(LucideIcons.bell),
            ),
          ),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, Gap.md),
                child: SearchFieldButton(onTap: () => push(context, const SearchScreen())),
              ),
            ),
            if (_loading || !catalog.loaded) ..._skeleton() else ..._content(catalog, recent, shop, myOrders),
          ],
        ),
      ),
    );
  }

  List<Widget> _skeleton() => [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Skeleton(height: 160, radius: Gap.radiusLg),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 110,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Gap.lg),
              itemCount: 6,
              separatorBuilder: (_, _) => const SizedBox(width: Gap.lg),
              itemBuilder: (_, _) => const Skeleton(width: 56, height: 56, radius: 28),
            ),
          ),
        ),
        const ProductGridSkeleton(),
      ];

  List<Widget> _content(CatalogController catalog, List<Product> recent, ShoppingController shop, List<Order> myOrders) {
    final tab = context.read<ShellTab>();
    final flash = catalog.flashSale;
    final purchased = [for (final o in myOrders) for (final i in o.items) i.productId];
    final recommended = catalog.recommend(
      [...shop.recentlyViewed, ...shop.wishlist, ...purchased],
      exclude: {for (final i in shop.cartItems) i.productId},
    );
    final buyAgain = <Product>[];
    for (final o in myOrders.where((o) => o.status == OrderStatus.delivered)) {
      for (final i in o.items) {
        final p = catalog.byId(i.productId);
        if (p != null && p.active && !buyAgain.contains(p)) buyAgain.add(p);
      }
    }
    final coupons = catalog.activeCoupons.length;
    return [
      SliverToBoxAdapter(child: _Banners(onOpenList: _openList)),
      SliverToBoxAdapter(
        child: SectionHeader('Categories', actionLabel: 'See all', onAction: () => tab.go(ShellTab.explore)),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 96 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            itemCount: catalog.categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
            itemBuilder: (c, i) {
              final cat = catalog.categories[i];
              return SizedBox(
                width: 76,
                child: InkWell(
                  borderRadius: BorderRadius.circular(Gap.radius),
                  onTap: () {
                    haptic(context);
                    tab.go(ShellTab.explore, category: cat.id);
                  },
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(color: context.colors.subtle, shape: BoxShape.circle),
                        child: Icon(categoryIcon(cat.icon), size: 24),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: context.scheme.onSurface, height: 1.2),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Panel(
          margin: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 0),
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          onTap: () => push(context, const OffersScreen()),
          child: Row(
            children: [
              Icon(LucideIcons.ticketPercent, size: 20, color: context.colors.sale),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'Offers & coupons', style: context.text.titleSmall),
                    TextSpan(text: '  ·  $coupons active', style: context.text.bodySmall),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: context.colors.muted),
            ],
          ),
        ),
      ),
      if (flash.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader(
            'Flash Sale',
            actionLabel: 'See all',
            onAction: () => _openList('Flash Sale', flash),
            trailing: const FlashCountdown(),
          ),
        ),
        SliverToBoxAdapter(child: ProductRail(flash)),
      ],
      ..._rail('Buy again', 'From your delivered orders', buyAgain),
      ..._rail('Recommended for you', 'Based on what you browse and buy', recommended),
      ..._rail('Featured', 'Hand-picked for you', catalog.featured),
      ..._rail('Trending now', 'Best sellers this week', catalog.trending.take(12).toList()),
      ..._rail('New arrivals', null, catalog.newArrivals.take(12).toList()),
      if (recent.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader('Recently viewed', actionLabel: 'See all', onAction: () => push(context, const RecentlyViewedScreen())),
        ),
        SliverToBoxAdapter(child: ProductRail(recent.take(10).toList(), itemWidth: 130)),
      ],
      SliverToBoxAdapter(
        child: SectionHeader('Top rated', actionLabel: 'See all', onAction: () => _openList('Top rated', catalog.topRated)),
      ),
      ProductSliverGrid(catalog.topRated.take(20).toList()),
      SliverToBoxAdapter(child: SizedBox(height: Gap.xl + MediaQuery.paddingOf(context).bottom)),
    ];
  }

  List<Widget> _rail(String title, String? subtitle, List<Product> products) => products.isEmpty
      ? const []
      : [
          SliverToBoxAdapter(
            child: SectionHeader(title, subtitle: subtitle, actionLabel: 'See all', onAction: () => _openList(title, products)),
          ),
          SliverToBoxAdapter(child: ProductRail(products)),
        ];
}

class _BannerData {
  final String eyebrow, title, cta, image;
  final Color tint;
  final VoidCallback onTap;
  const _BannerData(this.eyebrow, this.title, this.cta, this.image, this.tint, this.onTap);
}

/// Auto-advancing promo carousel. Every banner leads somewhere real.
class _Banners extends StatefulWidget {
  final void Function(String title, List<Product> products) onOpenList;
  const _Banners({required this.onOpenList});

  @override
  State<_Banners> createState() => _BannersState();
}

class _BannersState extends State<_Banners> {
  final _ctrl = PageController();
  Timer? _timer;
  int _page = 0;
  static const _count = 3;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_ctrl.hasClients) {
        _ctrl.animateToPage((_page + 1) % _count, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  String _imageFor(List<Product> list) => list.isEmpty ? '' : list.first.thumbnail;

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogController>();
    final tab = context.read<ShellTab>();
    final flash = catalog.flashSale;
    final phones = catalog.byCategory('mobiles')..sort((a, b) => b.sold.compareTo(a.sold));
    final beauty = catalog.byCategory('beauty')..sort((a, b) => b.rating.compareTo(a.rating));
    final c = context.colors;
    final banners = [
      _BannerData('FLASH SALE', 'Up to 30% off top picks', 'Shop deals', _imageFor(flash), c.sale,
          () => widget.onOpenList('Flash Sale', flash)),
      _BannerData('MOBILES & TABLETS', 'Latest phones, better prices', 'Explore', _imageFor(phones), c.info,
          () => tab.go(ShellTab.explore, category: 'mobiles')),
      _BannerData('BEAUTY & CARE', 'Glow up with top-rated beauty', 'Discover', _imageFor(beauty), c.success,
          () => tab.go(ShellTab.explore, category: 'beauty')),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return Column(
      children: [
        SizedBox(
          height: 160 * scale,
          child: PageView.builder(
            controller: _ctrl,
            itemCount: banners.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: _BannerCard(banners[i]),
            ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < banners.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page ? context.scheme.onSurface : context.colors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  final _BannerData b;
  const _BannerCard(this.b);

  @override
  Widget build(BuildContext context) => Material(
        color: b.tint.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(Gap.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: b.onTap,
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.lg + 4, Gap.lg, Gap.sm, Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(b.eyebrow, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: b.tint, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .8)),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium?.copyWith(fontSize: 18, height: 1.25)),
                      ),
                      const SizedBox(height: Gap.md),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: context.scheme.primary, borderRadius: BorderRadius.circular(100)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(b.cta, style: TextStyle(color: context.scheme.onPrimary, fontSize: 12, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.arrowRight, size: 14, color: context.scheme.onPrimary),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, Gap.md, Gap.md, Gap.md),
                  child: AppImage(b.image, fit: BoxFit.contain, radius: Gap.radius),
                ),
              ),
            ],
          ),
        ),
      );
}
