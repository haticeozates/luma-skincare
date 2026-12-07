import 'package:flutter/material.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressHero extends StatelessWidget {
  const ProgressHero({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    final percent = (controller.completionRate * 100).round();
    return LumaCard(
      color: const Color(0xFFFFF4F5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // K7: with no step planned today there is no rate to show.
              ScoreBubble(
                label: controller.todayStepCount == 0 ? '–' : '$percent%',
                caption: 'tamam',
                semanticLabel: controller.todayStepCount == 0
                    ? 'Bugün için planlı adım yok'
                    : 'Bugünkü rutin yüzde $percent tamamlandı',
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bugünün bakım akışı',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      controller.todayStepCount == 0
                          ? 'Bugün planlı adım yok'
                          : '${controller.todayCompletedCount}/${controller.todayStepCount} adım tamamlandı',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: controller.completionRate,
              minHeight: 9,
              backgroundColor: Colors.white,
              color: const Color(0xFFB9828D),
            ),
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: StatPill(
                    icon: Icons.water_drop_outlined,
                    label: controller.checkIn.waterGlasses == 0
                        ? 'Su\nVeri yok'
                        : '${controller.checkIn.waterGlasses} bardak',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatPill(
                    icon: Icons.bedtime_outlined,
                    label: controller.checkIn.sleepHours == 0
                        ? 'Uyku\nVeri yok'
                        : '${controller.checkIn.sleepHours} saat',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatPill(
                    icon: Icons.local_fire_department_outlined,
                    label: '${controller.weeklyInsight.streakDays} seri',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
