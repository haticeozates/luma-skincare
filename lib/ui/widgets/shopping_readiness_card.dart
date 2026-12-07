import 'package:flutter/material.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ShoppingReadinessCard extends StatelessWidget {
  const ShoppingReadinessCard({super.key, required this.readiness});

  final ShoppingReadiness readiness;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: readiness.isReadyToBuy
          ? const Color(0xFFFFF8EA)
          : const Color(0xFFF4FAF6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                readiness.isReadyToBuy
                    ? Icons.shopping_bag_outlined
                    : Icons.savings_outlined,
                color: const Color(0xFF9D6470),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  readiness.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(readiness.summary, style: Theme.of(context).textTheme.bodyLarge),
          if (readiness.priorityCategories.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Önce tamamla',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: readiness.priorityCategories
                  .map(
                    (category) => SmallChip(
                      label: categoryLabels[category]!,
                      icon: Icons.priority_high,
                    ),
                  )
                  .toList(),
            ),
          ],
          if (readiness.skipCategories.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Şimdilik bekleyebilir',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: readiness.skipCategories
                  .map(
                    (category) => SmallChip(label: categoryLabels[category]!),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
