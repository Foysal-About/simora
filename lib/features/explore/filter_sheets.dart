import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../widgets/common.dart';

/// Sorts an arbitrary product list; relevance keeps the given order.
List<Product> sortProducts(List<Product> list, SortBy sort) {
  final out = [...list];
  switch (sort) {
    case SortBy.relevance:
      break;
    case SortBy.popular:
      out.sort((a, b) => b.sold.compareTo(a.sold));
    case SortBy.newest:
      out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    case SortBy.priceLow:
      out.sort((a, b) => a.finalPrice.compareTo(b.finalPrice));
    case SortBy.priceHigh:
      out.sort((a, b) => b.finalPrice.compareTo(a.finalPrice));
    case SortBy.rating:
      out.sort((a, b) => b.rating.compareTo(a.rating));
  }
  return out;
}

Future<SortBy?> showSortSheet(BuildContext context, SortBy current) => showAppSheet<SortBy>(
      context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
              child: Text('Sort by', style: c.text.titleMedium),
            ),
            for (final s in SortBy.values)
              ListTile(
                title: Text(s.label),
                trailing: s == current ? Icon(LucideIcons.check, size: 18, color: c.scheme.primary) : null,
                onTap: () => Navigator.pop(c, s),
              ),
            const SizedBox(height: Gap.sm),
          ],
        ),
      ),
    );

Future<ProductFilter?> showFilterSheet(BuildContext context, ProductFilter current) =>
    showAppSheet<ProductFilter>(context, builder: (_) => _FilterSheet(current));

class _FilterSheet extends StatefulWidget {
  final ProductFilter initial;
  const _FilterSheet(this.initial);

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<String> _cats = {...widget.initial.categoryIds};
  late Set<String> _brands = {...widget.initial.brands};
  late double _rating = widget.initial.minRating;
  late bool _inStock = widget.initial.inStockOnly;
  late bool _onSale = widget.initial.onSaleOnly;
  late final _min = TextEditingController(text: widget.initial.minPrice?.toString() ?? '');
  late final _max = TextEditingController(text: widget.initial.maxPrice?.toString() ?? '');
  bool _allBrands = false;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
        _cats = {};
        _brands = {};
        _rating = 0;
        _inStock = false;
        _onSale = false;
        _min.clear();
        _max.clear();
      });

  void _apply() {
    var min = int.tryParse(_min.text.trim());
    var max = int.tryParse(_max.text.trim());
    if (min != null && max != null && min > max) (min, max) = (max, min);
    Navigator.pop(
      context,
      ProductFilter(
        categoryIds: _cats,
        brands: _brands,
        minPrice: min,
        maxPrice: max,
        minRating: _rating,
        inStockOnly: _inStock,
        onSaleOnly: _onSale,
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.sm),
        child: Text(t, style: context.text.titleSmall),
      );

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<CatalogController>();
    final brands = catalog.brandsFor(_cats);
    _brands.removeWhere((b) => !brands.contains(b));
    final shownBrands = _allBrands || brands.length <= 16 ? brands : brands.take(16).toList();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            child: Row(
              children: [
                Expanded(child: Text('Filters', style: context.text.titleMedium)),
                TextButton(onPressed: _reset, child: const Text('Reset')),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
              children: [
                _label('Category'),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final c in catalog.categories)
                      FilterChip(
                        label: Text(c.name),
                        selected: _cats.contains(c.id),
                        onSelected: (v) => setState(() => v ? _cats.add(c.id) : _cats.remove(c.id)),
                      ),
                  ],
                ),
                _label('Brand'),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final b in shownBrands)
                      FilterChip(
                        label: Text(b),
                        selected: _brands.contains(b),
                        onSelected: (v) => setState(() => v ? _brands.add(b) : _brands.remove(b)),
                      ),
                  ],
                ),
                if (shownBrands.length < brands.length)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _allBrands = true),
                      child: Text('Show all ${brands.length} brands'),
                    ),
                  ),
                _label('Price range (৳)'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _min,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(hintText: 'Min'),
                      ),
                    ),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: Gap.sm), child: Text('–')),
                    Expanded(
                      child: TextField(
                        controller: _max,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(hintText: 'Max'),
                      ),
                    ),
                  ],
                ),
                _label('Rating'),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final r in const [0.0, 3.0, 4.0, 4.5])
                      ChoiceChip(
                        label: Text(r == 0 ? 'Any' : '${r == r.roundToDouble() ? r.toInt() : r}★ & up'),
                        selected: _rating == r,
                        onSelected: (_) => setState(() => _rating = r),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.md),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('In stock only'),
                  value: _inStock,
                  onChanged: (v) => setState(() => _inStock = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('On sale'),
                  value: _onSale,
                  onChanged: (v) => setState(() => _onSale = v),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
              child: SizedBox(width: double.infinity, child: FilledButton(onPressed: _apply, child: const Text('Show results'))),
            ),
          ),
        ],
      ),
    );
  }
}

/// "N products · Sort · Filter" toolbar shared by Explore and Search.
class SortFilterBar extends StatelessWidget {
  final int count;
  final SortBy sort;
  final ProductFilter? filter; // null hides the filter button
  final ValueChanged<SortBy> onSort;
  final ValueChanged<ProductFilter>? onFilter;

  const SortFilterBar({super.key, required this.count, required this.sort, required this.onSort, this.filter, this.onFilter});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.sm, Gap.sm),
        child: Row(
          children: [
            Expanded(child: Text('$count product${count == 1 ? '' : 's'}', style: context.text.bodySmall)),
            TextButton.icon(
              onPressed: () async {
                final s = await showSortSheet(context, sort);
                if (s != null) onSort(s);
              },
              icon: const Icon(LucideIcons.arrowUpDown, size: 16),
              label: Text(sort == SortBy.relevance ? 'Sort' : sort.label, overflow: TextOverflow.ellipsis),
            ),
            if (filter != null)
              TextButton.icon(
                onPressed: () async {
                  final f = await showFilterSheet(context, filter!);
                  if (f != null) onFilter?.call(f);
                },
                icon: Badge(
                  isLabelVisible: filter!.activeCount > 0,
                  label: Text('${filter!.activeCount}'),
                  child: const Icon(LucideIcons.slidersHorizontal, size: 16),
                ),
                label: const Text('Filter'),
              ),
          ],
        ),
      );
}

/// Tappable fake search field that opens the search screen.
class SearchFieldButton extends StatelessWidget {
  final VoidCallback onTap;
  final String hint;
  const SearchFieldButton({super.key, required this.onTap, this.hint = 'Search products, brands…'});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Search',
        child: Material(
          color: context.colors.subtle,
          borderRadius: BorderRadius.circular(Gap.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(Gap.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(LucideIcons.search, size: 18, color: context.colors.muted),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    child: Text(hint, style: TextStyle(color: context.colors.muted, fontSize: 14), overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
