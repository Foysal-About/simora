import 'package:cached_network_image/cached_network_image.dart';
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
import '../../widgets/product_card.dart';
import '../checkout/checkout_screen.dart';
import '../compare/compare_screen.dart';
import 'flash_countdown.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.productId});
  final String productId;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final _pager = PageController();
  final _reviewsKey = GlobalKey();
  int _page = 0;
  int _qty = 1;
  bool _descOpen = false;
  final Map<String, String> _sel = {}; // variant group -> option label

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final shop = context.read<ShoppingController>();
      if (shop.catalog.byId(widget.productId) != null) shop.markViewed(widget.productId);
    });
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  String _variant(Product p) => [
    for (final g in p.variants)
      if (g.options.isNotEmpty) _sel[g.name] ?? g.options.first.label,
  ].join(' · ');

  void _goCart() {
    final nav = Navigator.of(context);
    final tab = context.read<ShellTab>();
    nav.popUntil((r) => r.isFirst);
    tab.go(ShellTab.cart);
  }

  void _addToCart(Product p) {
    final err = context.read<ShoppingController>().addToCart(p, variant: _variant(p), qty: _qty);
    if (err != null) {
      toast(context, err);
      return;
    }
    haptic(context, strong: true);
    toast(context, 'Added to cart', actionLabel: 'View cart', onAction: _goCart);
  }

  void _toggleCompare(Product p) {
    final shop = context.read<ShoppingController>();
    final adding = !shop.isCompared(p.id);
    final err = shop.toggleCompare(p.id);
    if (err != null) {
      toast(context, err, actionLabel: 'View', onAction: () => push(context, const CompareScreen()));
      return;
    }
    haptic(context);
    toast(
      context,
      adding ? 'Added to compare (${shop.compare.length}/${ShoppingController.maxCompare})' : 'Removed from compare',
      actionLabel: shop.compare.isEmpty ? null : 'View',
      onAction: () => push(context, const CompareScreen()),
    );
  }

  Future<void> _buyNow(Product p) async {
    if (_qty > p.stock) {
      toast(context, 'Only ${p.stock} in stock');
      return;
    }
    if (!await ensureSignedIn(context) || !mounted) return;
    final v = _variant(p);
    final unit = context.read<CatalogController>().unitPrice(p, v);
    push(
      context,
      CheckoutScreen(
        buyNow: [CartItem(productId: p.id, variant: v, unitPrice: unit, qty: _qty)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final p = catalog.byId(widget.productId);
    if (p == null || !p.active) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: LucideIcons.packageX,
          title: 'Product unavailable',
          message: 'This product was removed or is no longer sold.',
          actionLabel: 'Go back',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    final shop = context.watch<ShoppingController>();
    final wished = shop.isWished(p.id);
    final images = p.images.isEmpty ? [p.thumbnail] : p.images;
    final unit = catalog.unitPrice(p, _variant(p));
    final variantDelta = unit - p.finalPrice;
    final related = catalog.related(p);
    final relatedIds = {for (final r in related) r.id};
    final alsoLike = catalog.recommend([p.id, ...shop.recentlyViewed], exclude: {p.id, ...relatedIds}, limit: 10);
    final compared = shop.isCompared(p.id);
    final maxQty = p.stock.clamp(1, 20);
    if (_qty > maxQty) _qty = maxQty;

    return Scaffold(
      extendBody: true, // content scrolls under the glass action bar
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: wished ? 'Remove from wishlist' : 'Add to wishlist',
            onPressed: () {
              haptic(context);
              shop.toggleWish(p.id);
              toast(context, wished ? 'Removed from wishlist' : 'Saved to wishlist');
            },
            icon: Icon(wished ? Icons.favorite_rounded : LucideIcons.heart, color: wished ? context.colors.sale : null),
          ),
          IconButton(
            tooltip: 'Cart',
            onPressed: _goCart,
            icon: Badge(
              isLabelVisible: shop.cartCount > 0,
              label: Text('${shop.cartCount}'),
              child: const Icon(LucideIcons.shoppingCart),
            ),
          ),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.only(bottom: Gap.xl + MediaQuery.paddingOf(context).bottom),
          children: [
            _gallery(images),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.brand.toUpperCase(),
                    style: context.text.bodySmall?.copyWith(letterSpacing: .6, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(p.title, style: context.text.titleLarge),
                  const SizedBox(height: Gap.sm),
                  InkWell(
                    onTap: () {
                      final c = _reviewsKey.currentContext;
                      if (c != null) {
                        Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                        }
                    },
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        StarRow(rating: p.rating, size: 15),
                        Text(
                          p.rating.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        Text(
                          '· ${p.reviewCount} reviews · ${p.sold} sold',
                          style: context.text.bodySmall?.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  PriceTag(price: unit, mrp: p.mrp + variantDelta, size: 24, showPercent: true),
                  if (p.flashPercent > 0) ...[
                    const SizedBox(height: Gap.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: context.colors.sale.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(Gap.radiusSm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.zap, size: 14, color: context.colors.sale),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Flash sale −${p.flashPercent}% · ends in ',
                              style: TextStyle(color: context.colors.sale, fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          FlashCountdown(
                            boxed: false,
                            style: TextStyle(
                              color: context.colors.sale,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: Gap.sm),
                  _stockLabel(p),
                  const SizedBox(height: Gap.md),
                  OutlinedButton.icon(
                    onPressed: () => _toggleCompare(p),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      foregroundColor: compared ? context.colors.success : null,
                      side: BorderSide(color: compared ? context.colors.success : context.colors.border),
                    ),
                    icon: Icon(compared ? LucideIcons.check : LucideIcons.gitCompareArrows, size: 16),
                    label: Text(compared ? 'Added to compare' : 'Compare', style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
            for (final g in p.variants)
              if (g.options.isNotEmpty) _variantGroup(g),
            if (p.inStock)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
                child: Row(
                  children: [
                    Text('Quantity', style: context.text.titleSmall),
                    const Spacer(),
                    QtyStepper(value: _qty, max: maxQty, onChanged: (v) => setState(() => _qty = v)),
                  ],
                ),
              ),
            _section('Description'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.topCenter,
                    child: Text(
                      p.description,
                      maxLines: _descOpen ? null : 4,
                      overflow: _descOpen ? TextOverflow.visible : TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(height: 1.55),
                    ),
                  ),
                  if (p.description.length > 200)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                      onPressed: () => setState(() => _descOpen = !_descOpen),
                      child: Text(_descOpen ? 'Show less' : 'Read more'),
                    ),
                ],
              ),
            ),
            if (p.specs.isNotEmpty) ...[
              _section('Specifications'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
                child: Column(children: [for (final e in p.specs.entries) KV(e.key, e.value)]),
              ),
            ],
            _section('Delivery options'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Column(
                children: [
                  for (final m in DeliveryMethod.values)
                    ListTile(
                      dense: true,
                      leading: Icon(switch (m) {
                        DeliveryMethod.standard => LucideIcons.truck,
                        DeliveryMethod.express => LucideIcons.zap,
                        DeliveryMethod.pickup => LucideIcons.store,
                      }, size: 20),
                      title: Text(m.label, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(m.eta, style: context.text.bodySmall),
                      trailing: Text(m.fee == 0 ? 'Free' : money(m.fee), style: context.text.bodyMedium),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Gap.md),
            const SimulatedNote('Demo store: delivery is simulated. No real shipment or payment will take place.'),
            _reviews(p),
            if (related.isNotEmpty) ...[const SectionHeader('Similar products'), ProductRail(related)],
            if (alsoLike.isNotEmpty) ...[const SectionHeader('You may also like'), ProductRail(alsoLike)],
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(p),
    );
  }

  Widget _gallery(List<String> images) => Column(
    children: [
      AspectRatio(
        aspectRatio: 1.1,
        child: Stack(
          children: [
            PageView.builder(
              controller: _pager,
              itemCount: images.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => Navigator.of(context).push(
                  PageRouteBuilder(
                    opaque: false,
                    pageBuilder: (_, _, _) => _ImageViewer(images: images, initial: i),
                    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
                  ),
                ),
                child: AppImage(images[i], fit: BoxFit.contain),
              ),
            ),
            if (images.length > 1)
              Positioned(
                bottom: Gap.md,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < images.length; i++)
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
              ),
          ],
        ),
      ),
      if (images.length > 1)
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
            itemCount: images.length,
            separatorBuilder: (_, _) => const SizedBox(width: Gap.sm),
            itemBuilder: (c, i) => GestureDetector(
              onTap: () => _pager.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Gap.radiusSm),
                  border: Border.all(
                    color: i == _page ? context.scheme.onSurface : context.colors.border,
                    width: i == _page ? 1.5 : 1,
                  ),
                ),
                padding: const EdgeInsets.all(2),
                child: AppImage(images[i], width: 50, height: 50, radius: 6),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _stockLabel(Product p) {
    final (text, color) = !p.inStock
        ? ('Out of stock', context.scheme.error)
        : p.stock <= 10
        ? ('Only ${p.stock} left in stock', context.colors.warning)
        : ('In stock', context.colors.success);
    return Row(
      children: [
        Icon(p.inStock ? LucideIcons.packageCheck : LucideIcons.packageX, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _variantGroup(VariantGroup g) {
    final selected = _sel[g.name] ?? g.options.first.label;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${g.name}: ', style: context.text.titleSmall),
                TextSpan(
                  text: selected,
                  style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final o in g.options)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(o.delta > 0 ? '${o.label}  +${money(o.delta)}' : o.label),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: o.label == selected ? context.scheme.onPrimary : context.scheme.onSurface,
                  ),
                  selected: o.label == selected,
                  onSelected: (_) {
                    haptic(context);
                    setState(() => _sel[g.name] = o.label);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(String title, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.md),
    child: Text(title, style: context.text.titleMedium),
  );

  Widget _reviews(Product p) {
    final counts = List.filled(6, 0);
    for (final r in p.reviews) {
      counts[r.rating.clamp(1, 5)]++;
    }
    final total = p.reviews.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section('Ratings & reviews', key: _reviewsKey),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
          child: Row(
            children: [
              Column(
                children: [
                  Text(
                    p.rating.toStringAsFixed(1),
                    style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  StarRow(rating: p.rating, size: 14),
                  const SizedBox(height: 4),
                  Text('$total review${total == 1 ? '' : 's'}', style: context.text.bodySmall),
                ],
              ),
              const SizedBox(width: Gap.xl),
              Expanded(
                child: Column(
                  children: [
                    for (var s = 5; s >= 1; s--)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            SizedBox(width: 12, child: Text('$s', style: context.text.bodySmall)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: total == 0 ? 0 : counts[s] / total,
                                  minHeight: 6,
                                  backgroundColor: context.colors.subtle,
                                  color: context.colors.star,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 20,
                              child: Text('${counts[s]}', style: context.text.bodySmall, textAlign: TextAlign.right),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.md),
        if (total == 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Text('No reviews yet. Buy it and be the first to review!', style: context.text.bodySmall),
          )
        else ...[
          for (final r in p.reviews.take(3)) _ReviewTile(r),
          if (total > 3)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: OutlinedButton(
                onPressed: () => showAppSheet(
                  context,
                  builder: (c) => SizedBox(
                    height: MediaQuery.sizeOf(c).height * .75,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
                          child: Text('All reviews ($total)', style: c.text.titleMedium),
                        ),
                        Expanded(child: ListView(children: [for (final r in p.reviews) _ReviewTile(r)])),
                      ],
                    ),
                  ),
                ),
                child: Text('See all $total reviews'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _bottomBar(Product p) => Glass(
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.md),
        child: !p.inStock
            ? const FilledButton(onPressed: null, child: Text('Out of stock'))
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _addToCart(p),
                      icon: const Icon(LucideIcons.shoppingCart, size: 18),
                      label: const FittedBox(child: Text('Add to cart')),
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _buyNow(p),
                      child: const FittedBox(child: Text('Buy now')),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

class _ReviewTile extends StatelessWidget {
  final Review r;
  const _ReviewTile(this.r);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: context.colors.subtle,
          child: Text(
            r.name.isEmpty ? '?' : r.name[0].toUpperCase(),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.scheme.onSurface),
          ),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(r.name, style: context.text.titleSmall, overflow: TextOverflow.ellipsis),
                  ),
                  Text(dateShort(r.date), style: context.text.bodySmall),
                ],
              ),
              const SizedBox(height: 2),
              StarRow(rating: r.rating.toDouble(), size: 13),
              const SizedBox(height: 4),
              Text(r.comment, style: context.text.bodyMedium),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Full-screen, swipeable, pinch-to-zoom image viewer.
class _ImageViewer extends StatefulWidget {
  final List<String> images;
  final int initial;
  const _ImageViewer({required this.images, required this.initial});

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final _ctrl = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        PageView.builder(
          controller: _ctrl,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: CachedNetworkImage(
                imageUrl: widget.images[i],
                fit: BoxFit.contain,
                errorWidget: (_, _, _) => const Icon(LucideIcons.imageOff, color: Colors.white54),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Gap.sm),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, color: Colors.white),
                ),
                const Spacer(),
                if (widget.images.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: Gap.md),
                    child: Text('${_i + 1} / ${widget.images.length}', style: const TextStyle(color: Colors.white)),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
