import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class CatalogProductCard extends ConsumerWidget {
  const CatalogProductCard({super.key, required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final inShelf = controller.products.any(
      (item) => item.catalogId == product.id,
    );
    return LumaCard(
      padding: const EdgeInsets.all(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showProductDetailSheet(context, ref, product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              key: const ValueKey('catalog-product-image'),
              height: 142,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Hero(
                        tag: 'product-${product.id}',
                        child: ProductThumb(
                          imageUrl: product.imageUrl,
                          shade: product.shade,
                          size: double.infinity,
                          brand: product.brand,
                          name: product.name,
                          isImageVerified: product.hasVerifiedImage,
                        ),
                      ),
                    ),
                    if (AppEdition.remoteProductImagesEnabled)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        right: 8,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: ProductImageQualityBadge(
                            product: product,
                            compact: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    product.brand,
                    style: Theme.of(context).textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text(
              product.name,
              style: Theme.of(context).textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                SmallChip(
                  label: !product.categoryKnown
                      ? 'Kategori: Bilinmiyor'
                      : product.labelsFromSource
                      ? categoryLabels[product.category]!
                      : '${categoryLabels[product.category]!} · doğrulanmamış',
                ),
                SmallChip(
                  label: product.sourceName,
                  icon: Icons.source_outlined,
                ),
              ],
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _CatalogIconAction(
                  tooltip: 'İstek listesi',
                  onPressed: () => controller.toggleWishlist(product),
                  icon: controller.isWishlisted(product.id)
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                ),
                _CatalogIconAction(
                  tooltip: inShelf ? 'Dolapta' : 'Dolaba ekle',
                  filled: true,
                  onPressed: inShelf
                      ? null
                      : () => addCatalogProductToShelf(
                          context,
                          controller,
                          product,
                        ),
                  icon: inShelf ? Icons.check : Icons.add,
                ),
                _CatalogIconAction(
                  tooltip: 'Ürün detayları',
                  filled: true,
                  onPressed: () =>
                      showProductDetailSheet(context, ref, product),
                  icon: Icons.open_in_new,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogIconAction extends StatelessWidget {
  const _CatalogIconAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.filled = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = Icon(icon, size: 21);
    return SizedBox.square(
      dimension: 44,
      child: filled
          ? IconButton.filledTonal(
              tooltip: tooltip,
              onPressed: onPressed,
              icon: child,
              style: IconButton.styleFrom(
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            )
          : IconButton(
              tooltip: tooltip,
              onPressed: onPressed,
              icon: child,
              style: IconButton.styleFrom(
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
    );
  }
}
