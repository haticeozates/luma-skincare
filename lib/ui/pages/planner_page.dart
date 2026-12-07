import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class PlannerPage extends ConsumerWidget {
  const PlannerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Planım'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: LumaScroll(
        children: [
          AppHeader(
            title: 'Haftalık plan',
            subtitle:
                '${controller.routines.length} rutin aktif. Eksik rutinleri kütüphaneden şablon olarak ekleyebilir veya baştan yaratabilirsin.',
            action: IconButton.filledTonal(
              tooltip: 'Rutin oluştur',
              onPressed: () => showRoutineEditorSheet(context, ref),
              icon: const Icon(Icons.add),
            ),
          ),
          if (controller.routines.isEmpty)
            EmptyState(
              icon: Icons.checklist,
              title: 'Henüz rutin yok',
              body:
                  'Başlangıç için aşağıdaki şablonlardan birini ekleyerek işe koyul.',
              actionLabel: 'Rutin oluştur',
              actionIcon: Icons.add_task_outlined,
              onAction: () => showRoutineEditorSheet(context, ref),
            )
          else
            ...controller.routines.map(
              (routine) => PlannerRoutineCard(routine: routine),
            ),
          const SizedBox(height: 12),
          const SectionTitle(title: 'Hazır şablonlar'),
          RoutineTemplateGallery(controller: controller),
        ],
      ),
    );
  }
}
