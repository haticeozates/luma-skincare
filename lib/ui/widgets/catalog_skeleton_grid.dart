import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:luma_flutter/ui/ui.dart';

class CatalogSkeletonGrid extends StatelessWidget {
  const CatalogSkeletonGrid({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: const ValueKey('catalog-skeleton-grid'),
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 640 ? 3 : 2;
        final spacing = 12.0;
        final itemWidth =
            (constraints.maxWidth - ((crossAxisCount - 1) * spacing)) /
            crossAxisCount;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: List.generate(
            itemCount,
            (_) => SizedBox(
              width: itemWidth,
              height: 286,
              child: const _CatalogSkeletonCard(),
            ),
          ),
        );
      },
    );
  }
}

class _CatalogSkeletonCard extends StatelessWidget {
  const _CatalogSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      key: const ValueKey('catalog-skeleton-card'),
      padding: const EdgeInsets.all(10),
      child: Shimmer.fromColors(
        baseColor: const Color(0xFFF0E5E1),
        highlightColor: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 138,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 12),
            _SkeletonLine(width: 70, height: 12),
            const SizedBox(height: 8),
            _SkeletonLine(width: double.infinity, height: 18),
            const SizedBox(height: 8),
            _SkeletonLine(width: 96, height: 14),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [_SkeletonDot(), _SkeletonDot(), _SkeletonDot()],
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _SkeletonDot extends StatelessWidget {
  const _SkeletonDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }
}
