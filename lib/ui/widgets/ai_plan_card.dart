import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class AiPlanCard extends ConsumerWidget {
  const AiPlanCard({super.key, required this.plan, required this.suggested});

  final AiAdvisorPlan plan;
  final List<CatalogProduct> suggested;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                plan.isFallback
                    ? Icons.offline_bolt_outlined
                    : Icons.auto_awesome,
                color: const Color(0xFF9D6470),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  plan.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(plan.context, style: Theme.of(context).textTheme.bodyMedium),
          PlanSection(
            title: 'Sabah protokolü',
            items: plan.morningProtocol,
            icon: Icons.wb_sunny_outlined,
          ),
          PlanSection(
            title: 'Akşam protokolü',
            items: plan.eveningProtocol,
            icon: Icons.nightlight_round,
          ),
          PlanSection(
            title: 'Bu akşam kaçın',
            items: plan.avoidTonight,
            icon: Icons.do_not_disturb_on_outlined,
          ),
          if (AppEdition.shoppingFeaturesEnabled &&
              plan.shoppingStrategy.isNotEmpty)
            InsightCard(
              icon: Icons.shopping_bag_outlined,
              title: 'Satın alma stratejisi',
              body: plan.shoppingStrategy,
            ),
          InsightCard(
            icon: Icons.flag_outlined,
            title: 'Haftalık görev',
            body: plan.weeklyMission,
          ),
          if (AppEdition.shoppingFeaturesEnabled && suggested.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Önerilen ürünler',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...suggested.map(
              (product) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ProductThumb(
                  imageUrl: product.imageUrl,
                  shade: product.shade,
                  size: 52,
                ),
                title: Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${product.brand} · ${categoryLabels[product.category]}',
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    if (AppEdition.shoppingFeaturesEnabled &&
                        product.primaryStoreLink != null)
                      IconButton.filledTonal(
                        tooltip: 'Satın al',
                        onPressed: () =>
                            openStoreLink(context, product.primaryStoreLink!),
                        icon: const Icon(Icons.shopping_bag_outlined),
                      ),
                    IconButton.filledTonal(
                      tooltip: 'Dolaba ekle',
                      onPressed: () =>
                          addCatalogProductToShelf(context, controller, product),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
