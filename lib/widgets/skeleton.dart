import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'product_card.dart';

/// Pulsing placeholder block.
class Skeleton extends StatefulWidget {
  final double? width, height;
  final double radius;
  const Skeleton({super.key, this.width, this.height, this.radius = Gap.radiusSm});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .45, end: 1.0).animate(_c),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: context.colors.subtle, borderRadius: BorderRadius.circular(widget.radius)),
        ),
      );
}

class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1, child: Skeleton(radius: Gap.radius)),
          SizedBox(height: Gap.sm),
          Skeleton(height: 12),
          SizedBox(height: 6),
          Skeleton(height: 12, width: 90),
          SizedBox(height: 8),
          Skeleton(height: 14, width: 60),
        ],
      );
}

/// Sliver grid of card skeletons, matching ProductSliverGrid layout.
class ProductGridSkeleton extends StatelessWidget {
  final int count;
  const ProductGridSkeleton({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    final cols = ProductSliverGrid.columnsFor(MediaQuery.sizeOf(context).width);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: Gap.md,
          mainAxisSpacing: Gap.lg,
          childAspectRatio: .62,
        ),
        delegate: SliverChildBuilderDelegate((_, _) => const ProductCardSkeleton(), childCount: count),
      ),
    );
  }
}
