import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class PlannerRoutineCard extends ConsumerWidget {
  const PlannerRoutineCard({super.key, required this.routine});

  final Routine routine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ToneDot(tone: routine.tone),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  routine.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Düzenle',
                onPressed: () =>
                    showRoutineEditorSheet(context, ref, routine: routine),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Sil',
                onPressed: () async {
                  final confirmed = await confirmDeletion(
                    context,
                    title: 'Rutin silinsin mi?',
                    body:
                        '"${routine.title}" planından kaldırılır. Geçmiş günlerde işaretlediğin adımlar silinmez.',
                  );
                  if (confirmed) controller.deleteRoutine(routine.id);
                },
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              SmallChip(label: routineTimeLabels[routine.time]!),
              ...routine.scheduleDays.map(
                (day) => SmallChip(label: weekdayLabels[day]!),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: routine.steps.asMap().entries.map((entry) {
              final index = entry.key;
              final step = entry.value;
              final product = controller.productById(step.productId);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: rose.withValues(alpha: .45),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  step.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  product == null
                      ? 'Ürün bağlanmadı'
                      : '${product.brand} · ${product.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Wrap(
                  spacing: 0,
                  children: [
                    IconButton(
                      tooltip: 'Yukarı taşı',
                      onPressed: index == 0
                          ? null
                          : () => controller.reorderRoutineStep(
                              routine.id,
                              index,
                              index - 1,
                            ),
                      icon: const Icon(Icons.keyboard_arrow_up),
                    ),
                    IconButton(
                      tooltip: 'Aşağı taşı',
                      onPressed: index == routine.steps.length - 1
                          ? null
                          : () => controller.reorderRoutineStep(
                              routine.id,
                              index,
                              index + 2,
                            ),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
