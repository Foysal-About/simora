import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/theme.dart';
import '../../state/catalog_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../compare/compare_pill.dart';
import 'filter_sheets.dart';
import 'search_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  ProductFilter _filter = const ProductFilter();
  SortBy _sort = SortBy.popular;
  final _scroll = ScrollController();
  late final ShellTab _tab;

  @override
  void initState() {
    super.initState();
    _tab = context.read<ShellTab>()..addListener(_consumeCategory);
    _consumeCategory();
  }

  @override
  void dispose() {
    _tab.removeListener(_consumeCategory);
    _scroll.dispose();
    super.dispose();
  }

  /// Applies a category handed over from Home (ShellTab.go(explore, category: id)).
  void _consumeCategory() {
    final c = _tab.exploreCategory;
    if (c == null) return;
    _tab.exploreCategory = null;
    _setFilter(ProductFilter(categoryIds: {c}));
  }

  void _setFilter(ProductFilter f) {
    setState(() => _filter = f);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _selectCategory(String? id) {
    haptic(context);
    _setFilter(_filter.copyWith(categoryIds: id == null ? {} : {id}, brands: {}));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final results = catalog.search(filter: _filter, sort: _sort);
    final cats = _filter.categoryIds;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: Gap.lg,
        title: SearchFieldButton(onTap: () => push(context, const SearchScreen())),
      ),
      body: CompareOverlay(
        child: RefreshIndicator(
        onRefresh: () => Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) setState(() {});
        }),
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 6),
                  children: [
                    _chip('All', cats.isEmpty, () => _selectCategory(null)),
                    for (final c in catalog.categories)
                      _chip(c.name, cats.length == 1 && cats.contains(c.id), () => _selectCategory(c.id), icon: categoryIcon(c.icon)),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SortFilterBar(
                count: results.length,
                sort: _sort,
                filter: _filter,
                onSort: (s) => setState(() => _sort = s),
                onFilter: _setFilter,
              ),
            ),
            if (results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: LucideIcons.searchX,
                  title: 'No products found',
                  message: 'Try removing some filters to see more products.',
                  actionLabel: 'Clear filters',
                  onAction: () => _setFilter(const ProductFilter()),
                ),
              )
            else
              ProductSliverGrid(results),
            // Extra room for the floating compare pill.
            SliverToBoxAdapter(child: SizedBox(height: Gap.xl + 56 + MediaQuery.paddingOf(context).bottom)),
          ],
        ),
      ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: Gap.sm),
        child: ChoiceChip(
          showCheckmark: false,
          avatar: icon == null ? null : Icon(icon, size: 15, color: selected ? context.scheme.onPrimary : context.scheme.onSurface),
          label: Text(label),
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: selected ? context.scheme.onPrimary : context.scheme.onSurface,
          ),
          selected: selected,
          onSelected: (_) => onTap(),
        ),
      );
}
