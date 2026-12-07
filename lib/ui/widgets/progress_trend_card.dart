import 'package:flutter/material.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressTrendCard extends StatelessWidget {
  const ProgressTrendCard({super.key, required this.insight});

  final ProgressTrendInsight insight;

  @override
  Widget build(BuildContext context) {
    final isPositive = insight.scoreDelta > 0;
    final isNegative = insight.scoreDelta < 0;
    return LumaCard(
      color: isNegative
          ? const Color(0xFFFFF0F4)
          : isPositive
          ? const Color(0xFFF4FAF6)
          : const Color(0xFFFFF8EA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(insight.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          SmallChip(
            label: insight.confidenceLabel,
            icon: Icons.insights_outlined,
          ),
          const SizedBox(height: 10),
          Text(insight.summary, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 10),
          InlineNotice(
            icon: Icons.flag_outlined,
            text: insight.recommendedAction,
          ),
          const SizedBox(height: 8),
          Text(
            selfReportedDataNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
