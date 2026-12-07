import 'package:flutter/material.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class StoreLinksPanel extends StatelessWidget {
  const StoreLinksPanel({super.key, required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context) {
    final links = product.availableStoreLinks;
    return LumaCard(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFFFFF8EA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shopping_bag_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Nereden alınır?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            links.isEmpty
                ? purchaseLinkFallbackCopy(product)
                : affiliateDisclosureCopy,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          if (links.isEmpty)
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.link_off_outlined),
              label: const Text('Satın alma bağlantısı yok'),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: links.map((link) {
                return FilledButton.tonalIcon(
                  onPressed: () => openStoreLink(context, link),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(link.merchantName),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
