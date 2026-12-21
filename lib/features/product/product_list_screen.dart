import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/catalog_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/product_card.dart';
import '../compare/compare_pill.dart';
import '../explore/filter_sheets.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, required this.title, required this.products});
  final String title;
  final List<Product> products;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  SortBy _sort = SortBy.relevance;

  @override
  Widget build(BuildContext context) {
    final list = sortProducts(widget.products, _sort);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: CompareOverlay(
        child: list.isEmpty
          ? EmptyState(
              icon: LucideIcons.packageSearch,
              title: 'Nothing here yet',
              message: 'Check back soon for new products.',
              actionLabel: 'Go back',
              onAction: () => Navigator.pop(context),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SortFilterBar(count: list.length, sort: _sort, onSort: (s) => setState(() => _sort = s)),
                ),
                ProductSliverGrid(list),
                // Room for the floating compare pill.
                SliverToBoxAdapter(child: SizedBox(height: Gap.xl + 56 + MediaQuery.paddingOf(context).bottom)),
              ],
            ),
      ),
    );
  }
}
