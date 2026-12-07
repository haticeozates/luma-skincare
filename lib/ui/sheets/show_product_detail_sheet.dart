import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void showProductDetailSheet(
  BuildContext context,
  WidgetRef ref,
  CatalogProduct product,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return SheetScaffold(
        title: 'Ürün ayrıntısı',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailImage(product: product),
            const SizedBox(height: 14),
            Text(product.brand, style: Theme.of(context).textTheme.bodyMedium),
            Text(
              product.name,
              style: Theme.of(context).textTheme.titleLarge,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                SmallChip(label: 'Kaynak: ${product.sourceName}'),
                if (!product.labelsFromSource)
                  const SmallChip(
                    label: 'Etiketler doğrulanmamış',
                    icon: Icons.help_outline,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _ProductDetailActionRow(product: product),
            const SizedBox(height: 12),
            // K7: each fact says whether it comes from the source or is an
            // unchecked hand-written label. Unknown is written as unknown.
            _FactLine(
              label: product.labelsFromSource
                  ? 'Kategori'
                  : 'Kategori (doğrulanmamış)',
              value: product.categoryKnown
                  ? categoryLabels[product.category]!
                  : 'Bilinmiyor',
            ),
            _FactLine(
              label: product.labelsFromSource
                  ? 'Aktif içerik'
                  : 'İçerik notu (doğrulanmamış)',
              value: product.hasKnownActive ? product.active : 'Bilinmiyor',
            ),
            // K8: community data and the user's own entry are named as such;
            // neither is presented as independently verified.
            if (product.labelsFromSource)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: InlineNotice(
                  icon: Icons.info_outline,
                  text: product.sourceName == 'Open Beauty Facts'
                      ? 'Kategori ve içerik Open Beauty Facts topluluk verisinden alındı; bağımsız olarak doğrulanmadı, eksik veya hatalı olabilir. Ambalajı esas al.'
                      : 'Kategori ve içerik notunu sen girdin; Luma bunları doğrulamaz.',
                ),
              ),
            // K8.1: the source names the product; the category and content
            // note are hand-written or edited, so they are not credited to it.
            if (!product.labelsFromSource)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: InlineNotice(
                  icon: Icons.help_outline,
                  text:
                      'Ürün adı ve markası ${product.sourceName} kaydından. Kategori ve içerik notu elle yazılmış veya dolapta düzenlenmiş olabilir, kaynağıyla karşılaştırılmadı; Luma bunlarla uyum veya güvenlik yorumu yapmaz. İçerik için ambalajı esas al.',
                ),
              ),
            if (product.hasTrustedActive) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => showAiIngredientScannerSheet(
                    context,
                    ref,
                    initialText: product.active,
                  ),
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('İçeriği Luma ile yorumla'),
                ),
              ),
            ],
            const Divider(height: 24),
            ProductInsightPanel(product: product),
          ],
        ),
      );
    },
  );
}

class _ProductDetailActionRow extends ConsumerWidget {
  const _ProductDetailActionRow({required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    // K8: a manual product has no catalogId; its detail uses the product's
    // own id, so match that too or "Dolaba ekle" would add a duplicate.
    final inShelf = controller.products.any(
      (item) => item.catalogId == product.id || item.id == product.id,
    );
    final inWishlist = controller.isWishlisted(product.id);

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: inWishlist
                ? null
                : () => controller.toggleWishlist(product),
            icon: Icon(inWishlist ? Icons.bookmark : Icons.bookmark_border),
            label: Text(inWishlist ? 'Listede' : 'İstek listesi'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: inShelf
                ? null
                : () => addCatalogProductToShelf(context, controller, product),
            icon: Icon(inShelf ? Icons.check : Icons.add),
            label: Text(inShelf ? 'Dolapta' : 'Dolaba ekle'),
          ),
        ),
      ],
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            TextSpan(text: value, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Product photo area (K7). Shows a placeholder; the photo is fetched from the source
/// only when the user taps "Görseli yükle".
class _DetailImage extends StatefulWidget {
  const _DetailImage({required this.product});

  final CatalogProduct product;

  @override
  State<_DetailImage> createState() => _DetailImageState();
}

class _DetailImageState extends State<_DetailImage> {
  bool _load = false;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final hasUrl =
        product.imageUrl != null && product.imageUrl!.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          key: const ValueKey('product-detail-hero-image'),
          borderRadius: BorderRadius.circular(8),
          child: Hero(
            tag: 'product-${product.id}',
            child: SizedBox(
              height: 220,
              width: double.infinity,
              child: ProductThumb(
                imageUrl: product.imageUrl,
                shade: product.shade,
                size: double.infinity,
                brand: product.brand,
                name: product.name,
                isImageVerified: product.hasVerifiedImage,
                allowRemoteImage: _load,
              ),
            ),
          ),
        ),
        if (hasUrl && !_load && !AppEdition.remoteProductImagesEnabled) ...[
          const SizedBox(height: 6),
          // Stacked, so large text sizes do not squeeze the button off screen.
          Text(
            'Görseller kendiliğinden yüklenmez. Yüklersen istek Open Beauty Facts sunucusuna gider.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _load = true),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Görseli yükle'),
            ),
          ),
        ],
      ],
    );
  }
}
