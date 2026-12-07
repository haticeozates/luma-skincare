import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class RoutineTemplateGallery extends StatelessWidget {
  const RoutineTemplateGallery({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 244,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: controller.templates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final template = controller.templates[index];
          return SizedBox(
            width: 242,
            child: LumaCard(
              color: template.isPremium && AppEdition.premiumPreviewEnabled
                  ? const Color(0xFFFFF8EA)
                  : Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ToneDot(tone: template.tone),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          template.title,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // K7: no paid tier exists in V1; every template is free.
                      if (template.isPremium &&
                          AppEdition.premiumPreviewEnabled)
                        const SmallChip(label: 'Plus'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    template.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SmallChip(label: routineTimeLabels[template.time]!),
                      SmallChip(label: routineGoalLabels[template.goal]!),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => controller.copyRoutineTemplate(template),
                      icon: const Icon(Icons.copy_all_outlined, size: 18),
                      label: const Text('Kopyala'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
