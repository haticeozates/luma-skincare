import 'package:flutter/material.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class CheckInCard extends StatelessWidget {
  const CheckInCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Skin type is saved in the profile, not in the day's entry.
          Text('Cilt tipi', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            children: SkinType.values.map((item) {
              return ChoiceChip(
                label: Text(skinTypeLabels[item]!),
                selected:
                    controller.checkIn.skinTypeChosen &&
                    controller.checkIn.skinType == item,
                onSelected: (_) => controller.setSkinType(item),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('His', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SkinFeeling.values.map((item) {
              return ChoiceChip(
                label: Text(skinFeelingLabels[item]!),
                selected:
                    controller.checkIn.skinFeelingChosen &&
                    controller.checkIn.skinFeeling == item,
                onSelected: (_) => controller.setSkinFeeling(item),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('Sorun odağı', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SkinConcern.values.map((item) {
              return FilterChip(
                label: Text(concernLabels[item]!),
                selected: controller.checkIn.concerns.contains(item),
                onSelected: (_) => controller.toggleConcern(item),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            controller.checkIn.skinScore == 0
                ? 'Cilt skoru: Veri yok'
                : 'Cilt skoru: ${controller.checkIn.skinScore}/5',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [1, 2, 3, 4, 5].map((score) {
              return ChoiceChip(
                label: Text('$score'),
                selected: controller.checkIn.skinScore == score,
                // Tapping the selected score again clears it back to "no data".
                onSelected: (_) => controller.setSkinScore(
                  controller.checkIn.skinScore == score ? 0 : score,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 4),
          StepperRow(
            icon: Icons.water_drop_outlined,
            label: 'Su',
            value: controller.checkIn.waterGlasses == 0
                ? 'Veri yok'
                : '${controller.checkIn.waterGlasses}',
            onMinus: () =>
                controller.setWaterGlasses(controller.checkIn.waterGlasses - 1),
            onPlus: () =>
                controller.setWaterGlasses(controller.checkIn.waterGlasses + 1),
          ),
          StepperRow(
            icon: Icons.bedtime_outlined,
            label: 'Uyku',
            value: controller.checkIn.sleepHours == 0
                ? 'Veri yok'
                : '${controller.checkIn.sleepHours}s',
            onMinus: () =>
                controller.setSleepHours(controller.checkIn.sleepHours - 1),
            onPlus: () =>
                controller.setSleepHours(controller.checkIn.sleepHours + 1),
          ),
          const SizedBox(height: 8),
          TextFormField(
            // A new day gets a fresh field instead of yesterday's text.
            key: ValueKey('check-in-note-${controller.checkIn.date}'),
            initialValue: controller.checkIn.note,
            minLines: 2,
            maxLines: 3,
            onChanged: controller.setNote,
            decoration: const InputDecoration(hintText: 'Bugünkü notun...'),
          ),
        ],
      ),
    );
  }
}
