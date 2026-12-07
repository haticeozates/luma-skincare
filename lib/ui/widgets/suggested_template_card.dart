import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class SuggestedTemplateCard extends ConsumerWidget {
  const SuggestedTemplateCard({super.key, required this.template});

  final RoutineTemplate template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaCard(
      color: const Color(0xFFF7FAF6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.auto_fix_high_outlined, color: Color(0xFF718A78)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Önerilen şablon',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  template.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  template.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => controller.copyRoutineTemplate(template),
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Rutinime kopyala'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
