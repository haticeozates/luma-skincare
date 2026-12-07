import 'package:flutter/material.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class WeeklyInsightCard extends StatelessWidget {
  const WeeklyInsightCard({super.key, required this.insight});

  final WeeklyInsight insight;

  @override
  Widget build(BuildContext context) {
    final percent = (insight.completionRate * 100).round();
    return LumaCard(
      color: const Color(0xFFFFF8EA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ScoreBubble(
                label: insight.routineHasData ? '$percent%' : '–',
                caption: 'hafta',
                semanticLabel: insight.routineHasData
                    ? 'Haftalık tamamlanma yüzde $percent'
                    : 'Haftalık tamamlanma hesaplanmadı',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      insight.hasData ? 'Bu haftanın Luma yorumu' : 'Haftalık yorum',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      insight.summary,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SmallChip(
                label: insight.routineHasData || insight.streakDays > 0
                    ? '${insight.streakDays} gün seri'
                    : 'Rutin: veri yok',
                icon: Icons.local_fire_department_outlined,
              ),
              if (insight.routineHasData)
                SmallChip(
                  label:
                      '${insight.completedSteps}/${insight.plannedSteps} adım · ${insight.recordedRoutineDays} gün',
                  icon: Icons.checklist_outlined,
                ),
              SmallChip(
                label: insight.observationDays > 0
                    ? 'Cilt günlüğü: ${insight.observationDays} gün'
                    : 'Cilt günlüğü: veri yok',
                icon: Icons.edit_note_outlined,
              ),
              if (insight.bestDayLabel != 'Veri yok')
                SmallChip(
                  label: 'En iyi gün ${insight.bestDayLabel}',
                  icon: Icons.calendar_month_outlined,
                ),
              if (insight.mostCommonConcern != null)
                SmallChip(
                  label:
                      'En sık işaretlediğin: ${concernLabels[insight.mostCommonConcern]!}',
                  icon: Icons.track_changes_outlined,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            insight.suggestedFocus,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 10),
          // K7: say which days the numbers cover and where they come from.
          Text(
            weeklyCoverageText(insight),
            key: const ValueKey('weekly-coverage'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            selfReportedDataNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
