import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ShelfProductCard extends ConsumerWidget {
  const ShelfProductCard({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final paoText = shelfLifeLabel(controller, product);
    final active = product.active.trim();
    // K8.1: the action icons use the card's full width, so five buttons
    // fit on one row instead of the delete icon wrapping on its own.
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'product-${product.catalogId ?? product.id}',
                child: ProductThumb(
                  imageUrl: product.imageUrl,
                  shade: product.shade,
                  size: 86,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.brand,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Text(
                      product.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        SmallChip(label: categoryLabels[product.category]!),
                        SmallChip(label: routineTimeLabels[product.usage]!),
                        if (demoProductIds.contains(product.id))
                          const SmallChip(label: 'Demo'),
                        if (product.isRunningLow)
                          const SmallChip(label: 'Bitmek üzere'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      active.isEmpty ? paoText : '$active · $paoText',
                      style: Theme.of(context).textTheme.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 2,
            runSpacing: 0,
            children: [
              IconButton.filledTonal(
                tooltip: 'Ürün ayrıntısı',
                onPressed: () => showProductDetailSheet(
                  context,
                  ref,
                  controller.catalogFromProduct(product),
                ),
                icon: const Icon(Icons.psychology_outlined),
              ),
              IconButton(
                tooltip: 'Favori',
                onPressed: () => controller.toggleProductFavorite(product.id),
                icon: Icon(
                  product.isFavorite ? Icons.favorite : Icons.favorite_border,
                ),
              ),
              IconButton(
                tooltip: 'Bitmek üzere',
                onPressed: () => controller.toggleProductRunningLow(product.id),
                icon: Icon(
                  product.isRunningLow
                      ? Icons.inventory
                      : Icons.inventory_2_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Açılış ve PAO',
                onPressed: () => showProductShelfLifeSheet(context, product.id),
                icon: const Icon(Icons.timelapse),
              ),
              IconButton(
                tooltip: 'Sil',
                onPressed: () async {
                  final confirmed = await confirmDeletion(
                    context,
                    title: 'Ürün silinsin mi?',
                    body: productDeletionMessage(
                      product,
                      stepsLinkedToProduct(product.id, controller.routines),
                    ),
                  );
                  if (confirmed) controller.removeProduct(product.id);
                },
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
