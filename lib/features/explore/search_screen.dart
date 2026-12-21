import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/catalog_controller.dart';
import '../../state/settings_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../compare/compare_pill.dart';
import 'filter_sheets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  String _query = '';
  SortBy _sort = SortBy.relevance;
  ProductFilter _filter = const ProductFilter();

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _run(String q, {bool save = true}) {
    _ctrl.text = q;
    _ctrl.selection = TextSelection.collapsed(offset: q.length);
    setState(() => _query = q);
    if (save) context.read<SettingsController>().addSearch(q);
    _focus.unfocus();
  }

  /// Most-sold brands, a quick proxy for "popular".
  List<String> _popularBrands(CatalogController c) {
    final sold = <String, int>{};
    for (final p in c.products) {
      sold[p.brand] = (sold[p.brand] ?? 0) + p.sold;
    }
    final list = sold.keys.toList()..sort((a, b) => sold[b]!.compareTo(sold[a]!));
    return list.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          focusNode: _focus,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v),
          onSubmitted: (v) => _run(v),
          decoration: InputDecoration(
            hintText: 'Search products, brands…',
            prefixIcon: const Icon(LucideIcons.search, size: 18),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () {
                      _ctrl.clear();
                      setState(() => _query = '');
                      _focus.requestFocus();
                    },
                  ),
          ),
        ),
        actions: const [SizedBox(width: Gap.lg)],
      ),
      body: CompareOverlay(child: _query.trim().isEmpty ? _suggestions(catalog) : _results(catalog)),
    );
  }

  Widget _suggestions(CatalogController catalog) {
    final settings = context.watch<SettingsController>();
    final recent = settings.recentSearches;
    Widget chips(List<String> items, {IconData? icon}) => Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final s in items)
              ActionChip(
                avatar: icon == null ? null : Icon(icon, size: 14),
                label: Text(s),
                onPressed: () => _run(s),
              ),
          ],
        );
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (recent.isNotEmpty) ...[
          Row(
            children: [
              Expanded(child: Text('Recent searches', style: context.text.titleSmall)),
              TextButton(onPressed: settings.clearSearches, child: const Text('Clear')),
            ],
          ),
          chips(recent, icon: LucideIcons.history),
          const SizedBox(height: Gap.xl),
        ],
        Text('Popular brands', style: context.text.titleSmall),
        const SizedBox(height: Gap.md),
        chips(_popularBrands(catalog), icon: LucideIcons.trendingUp),
        const SizedBox(height: Gap.xl),
        Text('Categories', style: context.text.titleSmall),
        const SizedBox(height: Gap.md),
        chips([for (final c in catalog.categories) c.name]),
      ],
    );
  }

  Widget _results(CatalogController catalog) {
    final results = catalog.search(query: _query, filter: _filter, sort: _sort);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: SortFilterBar(
            count: results.length,
            sort: _sort,
            filter: _filter,
            onSort: (s) => setState(() => _sort = s),
            onFilter: (f) => setState(() => _filter = f),
          ),
        ),
        if (results.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: LucideIcons.searchX,
              title: 'No results for "${_query.trim()}"',
              message: _filter.activeCount > 0 ? 'Try clearing filters or a different keyword.' : 'Check the spelling or try a more general term.',
              actionLabel: _filter.activeCount > 0 ? 'Clear filters' : null,
              onAction: () => setState(() => _filter = const ProductFilter()),
            ),
          )
        else
          ProductSliverGrid(results),
        SliverToBoxAdapter(child: SizedBox(height: Gap.xl + 56 + MediaQuery.paddingOf(context).bottom)), // room for compare pill
      ],
    );
  }
}
