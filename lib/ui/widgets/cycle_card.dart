import 'package:flutter/material.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class CycleCard extends StatelessWidget {
  const CycleCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.cycleTrackingEnabled) {
      return _MoodOnlyCard(controller: controller);
    }
    final cycle = controller.cycleStatus;
    final hasStart = controller.periodProfile.lastStartDate.isNotEmpty;
    return LumaCard(
      color: const Color(0xFFF7FAF6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ScoreBubble(
                label: hasStart ? '${cycle.dayOfCycle}' : '–',
                caption: 'gün',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cycle.phaseLabel,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (hasStart)
                      Text(
                        'Tahmini sonraki regl: ${shortDate(controller.nextPeriodDate)} · ${controller.daysToNextPeriod} gün',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(cycle.summary, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(cycle.skinNote, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: PeriodFlow.values.map((item) {
              return ChoiceChip(
                label: Text(periodFlowLabels[item]!),
                selected:
                    controller.checkIn.periodFlowChosen &&
                    controller.checkIn.periodFlow == item,
                onSelected: (_) => controller.setPeriodFlow(item),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: MoodFeeling.values.map((item) {
              return ChoiceChip(
                label: Text(moodLabels[item]!),
                selected:
                    controller.checkIn.moodChosen &&
                    controller.checkIn.mood == item,
                onSelected: (_) => controller.setMood(item),
              );
            }).toList(),
          ),
          const Divider(height: 24),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Başlangıcı bir gün geri al',
                onPressed: () => controller.moveLastPeriodStart(-1),
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      hasStart
                          ? 'Son başlangıç: ${shortDate(parseDateKey(controller.periodProfile.lastStartDate))}'
                          : 'Son başlangıç: Veri yok',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${controller.periodProfile.cycleLength} günlük ortalama döngü',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Başlangıcı bir gün ileri al',
                onPressed: () => controller.moveLastPeriodStart(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: controller.setLastPeriodToday,
                    icon: const Icon(Icons.water_drop_outlined),
                    label: const Text(
                      'Bugün başladı',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Döngüyü bir gün kısalt',
                onPressed: () => controller.adjustCycleLength(-1),
                icon: const Icon(Icons.exposure_minus_1),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Döngüyü bir gün uzat',
                onPressed: () => controller.adjustCycleLength(1),
                icon: const Icon(Icons.plus_one),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoodOnlyCard extends StatelessWidget {
  const _MoodOnlyCard({required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      color: const Color(0xFFF7FAF6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bugün nasıl hissediyorsun?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: MoodFeeling.values.map((item) {
              return ChoiceChip(
                label: Text(moodLabels[item]!),
                selected:
                    controller.checkIn.moodChosen &&
                    controller.checkIn.mood == item,
                onSelected: (_) => controller.setMood(item),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            'Döngü takibi kapalı. İstersen Profil bölümünden açabilirsin; açmazsan döngü bilgisi hiç kullanılmaz.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
