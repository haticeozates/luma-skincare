import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class WeeklyFocusCard extends StatelessWidget {
  const WeeklyFocusCard({super.key, required this.plan});

  final WeeklyFocusPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: Colors.white,
                foregroundColor: Color(0xFF8A5A64),
                child: Icon(Icons.flag_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(plan.summary, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatPill(
                  icon: Icons.bolt_outlined,
                  label: plan.focusLabel,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatPill(
                  icon: Icons.checklist_outlined,
                  label: plan.targetCompletionRate <= 0
                      ? 'Hedef yok'
                      : 'Hedef %${(plan.targetCompletionRate * 100).round()}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(plan.targetLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 10),
          ...plan.actions.map(
            (action) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF9D6470),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(action)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          InlineNotice(
            icon: Icons.event_note_outlined,
            text: plan.checkpointLabel,
          ),
        ],
      ),
    );
  }
}
