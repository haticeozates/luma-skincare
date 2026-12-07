import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProductAlternativesPanel extends ConsumerWidget {
  const ProductAlternativesPanel({super.key, required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final alternatives = controller.alternativesFor(product);
    if (alternatives.isEmpty) {
      return InlineNotice(
        icon: Icons.compare_arrows_outlined,
        text:
            'Bu ürün için net alternatif bulamadım. Arama veya kategori filtresiyle benzer ürünleri inceleyebilirsin.',
      );
    }

    return LumaCard(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFFF4FAF6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.compare_arrows_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Akıllı alternatifler',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Aynı kategori veya benzer cilt odağına göre, dolabında olmayan seçenekler.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          ...alternatives.map((item) {
            final insight = controller.productInsight(item);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ProductThumb(
                imageUrl: item.imageUrl,
                shade: item.shade,
                size: 48,
              ),
              title: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${item.brand} · ${categoryLabels[item.category]} · ${insight.lumaScoreLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton.filledTonal(
                tooltip: 'Detay',
                onPressed: () => showProductDetailSheet(context, ref, item),
                icon: const Icon(Icons.open_in_new),
              ),
            );
          }),
        ],
      ),
    );
  }
}
