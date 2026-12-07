import 'package:luma_flutter/config/app_edition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ShelfPage extends ConsumerWidget {
  const ShelfPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return Scaffold(
      appBar: AppBar(
        // The page header below already carries the title; no repeated heading.
        title: const SizedBox.shrink(),
        backgroundColor: Colors.transparent,
      ),
      body: LumaScroll(
        children: [
          AppHeader(
            title: 'Dolabım',
            subtitle:
                '${controller.products.length} ürün, ${controller.favoriteProducts.length} favori, ${controller.runningLowProducts.length} bitmek üzere',
            action: IconButton.filledTonal(
              tooltip: 'Ürünü elle ekle',
              onPressed: () => showManualProductSheet(context, ref),
              icon: const Icon(Icons.add),
            ),
          ),
          DemoDataCard(controller: controller),
          CoverageCard(controller: controller),
          if (AppEdition.shoppingFeaturesEnabled)
            ShoppingReadinessCard(readiness: controller.shoppingReadiness),
          if (controller.products.isEmpty)
            EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Dolabın boş',
              body:
                  'Ürünler sekmesinde ara ve dolabına ekle ya da ürününü elle gir.',
              actionLabel: 'Ürünü elle ekle',
              actionIcon: Icons.add,
              onAction: () => showManualProductSheet(context, ref),
            )
          else
            ...controller.products.map(
              (product) => ShelfProductCard(product: product),
            ),
        ],
      ),
    );
  }
}
